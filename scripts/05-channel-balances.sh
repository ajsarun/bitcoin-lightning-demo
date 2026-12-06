#!/usr/bin/env bash
# แสดงยอดเงินของแต่ละฝ่ายในทุก channel
source "$(dirname "$0")/lib.sh"

# pubkey -> ชื่อ สำหรับแสดงผล
names="{}"
for n in $(running_nodes); do
  names=$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); d[sys.argv[2]]=sys.argv[3]; print(json.dumps(d))' "$names" "$(pubkey "$n")" "$n")
done

step "ยอดเงินใน channel (หน่วย: sat)"
any=0
for n in $(running_nodes); do
  chans=$(lnc "$n" listchannels)
  [[ "$(echo "$chans" | jget 'len(d["channels"])')" != 0 ]] || continue
  any=1
  echo "    ${C_BOLD}มุมมองของ $n${C_RESET}"
  echo "$chans" | python3 -c '
import json,sys
names=json.loads(sys.argv[1]); me=sys.argv[2]
print("      %-7s %-9s %10s %12s %12s %10s %8s" % ("peer","status","capacity","local("+me+")","remote","commit_fee","updates"))
for c in json.load(sys.stdin)["channels"]:
    peer=names.get(c["remote_pubkey"], c["remote_pubkey"][:10])
    print("      %-7s %-9s %10s %12s %12s %10s %8s" % (peer, "active" if c["active"] else "inactive",
          c["capacity"], c["local_balance"], c["remote_balance"], c["commit_fee"], c.get("num_updates","0")))
' "$names" "$n"
done
(( any )) || info "ยังไม่มี channel ที่เปิดอยู่"
echo
info "${C_DIM}capacity = local + remote + commit_fee + anchor 2×330 sat | updates = จำนวนครั้งที่ state ถูกอัปเดต${C_RESET}"

for n in $(running_nodes); do
  p=$(lnc "$n" pendingchannels | jget 'len(d["pending_open_channels"])+len(d["pending_force_closing_channels"])+len(d["waiting_close_channels"])')
  (( p > 0 )) && warn "$n มี $p channel ที่กำลังเปิด/ปิด (ดู ./scripts/lncli.sh $n pendingchannels)"
done
exit 0
