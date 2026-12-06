#!/usr/bin/env bash
# ปิด channel แบบปกติ (cooperative close): ทั้งสองฝ่ายตกลงยอดสุดท้ายร่วมกันแล้วลงชื่อธุรกรรมปิด
# ใช้: ./06-close-channel.sh [from=alice] [to=bob]
source "$(dirname "$0")/lib.sh"
FROM=${1:-alice}; TO=${2:-bob}
valid_node "$FROM"; valid_node "$TO"
is_running "$TO" || die "$TO offline — cooperative close ต้องให้ทั้งสองฝ่ายออนไลน์ (ลอง ./11-force-close.sh)"

CP=$(chan_point "$FROM" "$TO")
[[ -n "$CP" ]] || die "ไม่มี channel ระหว่าง $FROM กับ $TO"
"$ROOT_DIR/scripts/05-channel-balances.sh"

step "$FROM ขอปิด channel $CP แบบ cooperative"
out=$(lnc "$FROM" closechannel --chan_point "$CP")
txid=$(echo "$out" | jget 'd["closing_txid"]')
ok "closing txid: $txid"
wait_mempool "$txid"

step "ธุรกรรมปิด channel (แบ่งเงินตามยอดล่าสุด ไม่มี timelock)"
btc getrawtransaction "$txid" true | python3 -c '
import json,sys
tx=json.load(sys.stdin)
for o in tx["vout"]:
    print(f"""      output #{o["n"]}: {o["value"]:.8f} BTC -> {o["scriptPubKey"].get("address","?")}""")'

step "ขุด 6 บล็อกเพื่อยืนยัน"
mine 6
"$ROOT_DIR/scripts/02-balances.sh"
