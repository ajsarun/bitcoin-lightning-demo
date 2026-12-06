#!/usr/bin/env bash
# Bob โต้แย้ง: กลับมาออนไลน์ เห็น commitment tx ที่ถูก revoke บน blockchain
# แล้วใช้ revocation secret ที่ Alice เคยให้ไว้ สร้าง "justice transaction" ยึดเงินทั้งหมดใน channel
source "$(dirname "$0")/lib.sh"
[[ -f "$STATE_DIR/cheat-txid" ]] || die "ไม่พบข้อมูลการโกง — รัน ./07-alice-cheat.sh ก่อน"
BREACH=$(cat "$STATE_DIR/cheat-txid")

step "Bob กลับมาออนไลน์"
dc start bob >/dev/null
wait_lnd_ready bob
wait_synced
ok "Bob sync blockchain แล้ว — LND ตรวจพบว่า funding output ถูกใช้โดย commitment tx ที่ถูก revoke"

# output ของ breach tx ที่มีค่ามากกว่า anchor (330 sat)
unspent_outputs() {
  btc getrawtransaction "$BREACH" true | python3 -c '
import json,sys
for o in json.load(sys.stdin)["vout"]:
    if round(o["value"]*1e8) > 330: print(o["n"])' | while read -r n; do
    [[ -n "$(btc gettxout "$BREACH" "$n" | tr -d '\r\n')" ]] && echo "$n"
  done; return 0
}

step "รอ Bob broadcast justice transaction"
JUSTICE=""
for i in $(seq 1 40); do
  for tx in $(btc getrawmempool | jget '" ".join(d)'); do
    if btc getrawtransaction "$tx" true | jget "any(v.get('txid')=='$BREACH' for v in d['vin'])" | grep -q True; then
      JUSTICE=$tx
      ok "justice tx: $tx"
      btc getrawtransaction "$tx" true | python3 -c '
import json,sys
tx=json.load(sys.stdin)
print(f"""      inputs : {len(tx["vin"])} (output ของ breach tx ที่ถูกยึด)""")
for o in tx["vout"]: print(f"""      output : {o["value"]:.8f} BTC -> {o["scriptPubKey"].get("address","?")}""")'
    fi
  done
  mine 1
  [[ -z "$(unspent_outputs)" ]] && break
  sleep 2
done
[[ -z "$(unspent_outputs)" ]] || die "Bob ยังยึดเงินไม่ครบ — ดู log: docker compose logs bob | grep -i breach"

step "ขุดอีก 6 บล็อกเพื่อยืนยัน justice tx"
mine 6

step "บันทึก channel ที่ปิดแล้วฝั่ง Bob"
lnc bob closedchannels | python3 -c '
import json,sys
for c in json.load(sys.stdin)["channels"]:
    print(f"""      {c["channel_point"][:20]}…  close_type={c["close_type"]}  settled_balance={c["settled_balance"]}""")'
"$ROOT_DIR/scripts/02-balances.sh"
warn "ช่อง limbo ของ Alice เป็นตัวเลขลวง: node ของ Alice (ที่ใช้ฐานข้อมูลเก่า) ยังคิดว่าจะได้เงินคืนเมื่อครบ timelock"
warn "แต่ output นั้นถูก Bob ใช้ไปแล้วใน justice tx — ยอดที่เป็นจริงของ Alice คือ on-chain เท่านั้น"
ok "Alice โกงไม่สำเร็จ: Bob ได้เงินทั้งหมดใน channel (หักค่าธรรมเนียม) ส่วน Alice เสียเงินในส่วนของตัวเองทั้งหมด"
rm -f "$STATE_DIR/cheat-txid" "$STATE_DIR/cheat-chanpoint"
