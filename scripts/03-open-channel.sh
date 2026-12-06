#!/usr/bin/env bash
# เปิด payment channel จาก Alice ไป Bob
# ใช้: ./03-open-channel.sh [capacity_sat=10000000] [from=alice] [to=bob]
source "$(dirname "$0")/lib.sh"
CAP=${1:-10000000}; FROM=${2:-alice}; TO=${3:-bob}
valid_node "$FROM"; valid_node "$TO"

step "$FROM เชื่อมต่อ (peer) กับ $TO"
connect_peer "$FROM" "$TO"
ok "peers ของ $FROM: $(lnc "$FROM" listpeers | jget 'len(d["peers"])') ราย"

step "$FROM เปิด channel ขนาด $CAP sat ($(sat2btc "$CAP") BTC) ไปหา $TO"
info "funding transaction = ธุรกรรม on-chain ที่ล็อคเงินไว้ใน multisig 2-of-2 ระหว่าง $FROM กับ $TO"
out=$(lnc "$FROM" openchannel --node_key "$(pubkey "$TO")" --local_amt "$CAP")
txid=$(echo "$out" | jget 'd["funding_txid"]')
ok "funding txid: $txid"
wait_mempool "$txid"

step "ขุด 6 บล็อกให้ channel ถูกยืนยันและประกาศสู่เครือข่าย"
mine 6
wait_channel_active "$FROM" "$TO"
ok "channel $FROM <-> $TO active แล้ว  (channel point: $(chan_point "$FROM" "$TO"))"

"$ROOT_DIR/scripts/05-channel-balances.sh"
