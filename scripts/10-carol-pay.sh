#!/usr/bin/env bash
# Carol ใช้จ่ายเงิน (ค่าเริ่มต้น: จ่ายให้ Alice ผ่าน Bob = multi-hop payment ด้วย HTLC)
# ใช้: ./10-carol-pay.sh [amount_sat=100000] [to=alice] [memo]
source "$(dirname "$0")/lib.sh"
AMT=${1:-100000}; TO=${2:-alice}; MEMO=${3:-"Carol จ่ายค่าสินค้าให้ $TO"}
valid_node "$TO"

step "$TO ออก invoice $AMT sat"
inv=$(lnc "$TO" addinvoice --amt "$AMT" --memo "$MEMO")
payreq=$(echo "$inv" | jget 'd["payment_request"]')
rhash=$(echo "$inv" | jget 'd["r_hash"]')
info "payment_hash: $rhash  (ทุก hop ล็อคเงินด้วย hash เดียวกันนี้ -> HTLC)"

if [[ "$TO" != bob ]] && is_running bob && [[ -n "$(chan_point bob "$TO")" ]]; then
  step "ตรวจสภาพคล่อง: Bob ต้องมีเงินฝั่งตัวเองใน channel Bob->$TO พอส่งต่อ"
  to_pk=$(pubkey "$TO")
  liq=$(lnc bob listchannels | jget "next('%s %s' % (c['local_balance'], c['local_constraints']['chan_reserve_sat']) for c in d['channels'] if c['remote_pubkey']=='$to_pk')")
  read -r loc reserve <<<"$liq"
  info "Bob มี $loc sat, ต้องกันไว้เป็น channel reserve $reserve sat -> ส่งต่อได้สูงสุดราว $((loc - reserve)) sat"
  if (( loc - reserve < AMT )); then
    warn "ไม่พอ! ให้ $TO จ่ายเงินให้ Bob ก่อน เช่น: ./scripts/04-pay.sh 500000 $TO bob"
    exit 1
  fi
fi

step "Carol หาเส้นทาง (pathfinding)"
if routes=$(lnc carol queryroutes --dest "$(pubkey "$TO")" --amt "$AMT" 2>&1); then
  echo "$routes" | python3 -c '
import json,sys
r=json.load(sys.stdin)["routes"][0]
print(f"""      จำนวน hop: {len(r["hops"])}, ค่าธรรมเนียมรวม: {r["total_fees_msat"]} msat, รวมจ่าย: {r["total_amt_msat"]} msat""")
for i,h in enumerate(r["hops"],1):
    print(f"""      hop {i}: chan {h["chan_id"]}  ส่งต่อ {h["amt_to_forward_msat"]} msat  fee {h["fee_msat"]} msat""")'
else
  warn "หาเส้นทางไม่เจอ: $routes"
  warn "สาเหตุที่พบบ่อย: Bob มีเงินฝั่งตัวเองใน channel Bob->$TO ไม่พอ (ลอง ./04-pay.sh 500000 alice bob ก่อน)"
  exit 1
fi

step "Carol จ่าย invoice"
# mission control จำเส้นทางที่เคยล้มเหลวไว้ ~1 ชม. ล้างทิ้งเพื่อให้ทดลองซ้ำได้ทันที
lnc carol resetmc >/dev/null
lnc carol payinvoice --force "$payreq"

state=$(lnc "$TO" lookupinvoice "$rhash" | jget 'd["state"]')
[[ "$state" == "SETTLED" ]] && ok "$TO ได้รับเงิน: invoice $state" || warn "invoice: $state"

if [[ "$TO" != bob ]] && is_running bob; then
  step "Bob ในฐานะตัวกลาง (routing node) ได้ค่าธรรมเนียม"
  lnc bob fwdinghistory --start_time 0 | python3 -c '
import json,sys
for f in json.load(sys.stdin)["forwarding_events"][-5:]:
    print(f"""      รับ {f["amt_in_msat"]} msat -> ส่งต่อ {f["amt_out_msat"]} msat  ได้ค่าธรรมเนียม {f["fee_msat"]} msat""")'
fi

"$ROOT_DIR/scripts/05-channel-balances.sh"
