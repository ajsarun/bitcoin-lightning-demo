#!/usr/bin/env bash
# (สถานการณ์เพิ่มเติม) ปิด channel ฝ่ายเดียวแบบสุจริต (unilateral / force close ด้วย state ล่าสุด)
# ใช้เมื่ออีกฝ่ายหายไปไม่ตอบ: ผู้ปิดต้องรอ CSV timelock ส่วนอีกฝ่ายได้เงินคืนแทบทันที
# ใช้: ./11-force-close.sh [from=alice] [to=bob]
source "$(dirname "$0")/lib.sh"
FROM=${1:-alice}; TO=${2:-bob}
CP=$(chan_point "$FROM" "$TO")
[[ -n "$CP" ]] || die "ไม่มี channel ระหว่าง $FROM กับ $TO"
"$ROOT_DIR/scripts/05-channel-balances.sh"

step "$FROM force close channel $CP ด้วย state ล่าสุด"
txid=$(lnc "$FROM" closechannel --force --chan_point "$CP" | jget 'd["closing_txid"]')
wait_mempool "$txid"
ok "commitment tx: $txid"
mine 1

pending() { lnc "$FROM" pendingchannels | jget 'd["pending_force_closing_channels"]'; }
left=$(pending | jget 'd[0]["blocks_til_maturity"] if d else 0')
info "เงินของ $FROM ถูกล็อคอีก $left บล็อก (to_self_delay) — เวลานี้เปิดให้ $TO ตรวจสอบว่าเป็น state ล่าสุดจริง"
"$ROOT_DIR/scripts/02-balances.sh"

if (( left > 0 )); then
  step "ขุด $left บล็อกให้ครบ timelock"
  mine "$left"
fi
step "รอ $FROM sweep เงินที่ปลดล็อคแล้ว"
for i in $(seq 1 30); do
  [[ "$(pending | jget 'len(d)')" == 0 ]] && break
  mine 1; sleep 1
done
mine 3
"$ROOT_DIR/scripts/02-balances.sh"
