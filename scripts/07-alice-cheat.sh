#!/usr/bin/env bash
# Alice พยายามโกง: ปิด channel ด้วย state เก่า (ตอนที่เธอยังมีเงินมากกว่า) ขณะที่ Bob ออฟไลน์
#
# ขั้นตอน
#   1. Alice แอบเก็บสำเนาฐานข้อมูล channel (channel.db) = state ปัจจุบัน
#   2. Alice ซื้อของจาก Bob  -> state ใหม่, state เก่าถูก "revoke" (Alice ส่ง revocation secret ให้ Bob แล้ว)
#   3. Bob ออฟไลน์
#   4. Alice กู้ channel.db เก่ากลับมา แล้ว force close -> broadcast commitment tx ที่ถูก revoke แล้ว
# ใช้: ./07-alice-cheat.sh [amount_sat=2000000]
source "$(dirname "$0")/lib.sh"
AMT=${1:-2000000}
DB_DIR=/root/.lnd/data/graph/regtest
SNAP="$STATE_DIR/alice-channel-old.tar"
mkdir -p "$STATE_DIR"

is_running bob || die "Bob ต้องออนไลน์ก่อนเริ่ม (docker compose start bob)"
CP=$(chan_point alice bob)
[[ -n "$CP" ]] || die "ไม่มี channel Alice <-> Bob — รัน ./03-open-channel.sh ก่อน"
container() { dc ps -a -q "$1" | tr -d '\r'; }

step "1) Alice หยุด node ชั่วคราวเพื่อแอบสำเนา channel.db (state ปัจจุบัน)"
dc stop alice >/dev/null
"$DOCKER" cp "$(container alice):$DB_DIR/channel.db" - > "$SNAP"
dc start alice >/dev/null
wait_lnd_ready alice
connect_peer alice bob
wait_channel_active alice bob
old_bal=$(lnc alice listchannels | jget "next(c['local_balance'] for c in d['channels'] if c['channel_point']=='$CP')")
ok "บันทึก state เก่าไว้ที่ state/alice-channel-old.tar  (ใน state นี้ Alice มี $old_bal sat)"

step "2) Alice ซื้อของจาก Bob $AMT sat -> สร้าง state ใหม่ และ revoke state เก่า"
"$ROOT_DIR/scripts/04-pay.sh" "$AMT" alice bob "ของที่ Alice ซื้อก่อนคิดโกง"
new_bal=$(lnc alice listchannels | jget "next(c['local_balance'] for c in d['channels'] if c['channel_point']=='$CP')")
info "state ล่าสุด: Alice มี $new_bal sat   |   state เก่าที่แอบเก็บไว้: Alice มี $old_bal sat"

step "3) Bob ออฟไลน์ (ปิด node ของ Bob)"
dc stop bob >/dev/null
ok "Bob offline แล้ว"

step "4) Alice กู้ channel.db เก่ากลับมา"
dc stop alice >/dev/null
"$DOCKER" cp - "$(container alice):$DB_DIR/" < "$SNAP"
dc start alice >/dev/null
wait_lnd_ready alice
wait_synced
bal=$(lnc alice listchannels | jget "next(c['local_balance'] for c in d['channels'] if c['channel_point']=='$CP')")
warn "ตอนนี้ node ของ Alice 'เชื่อ' ว่าตัวเองมี $bal sat ใน channel (state เก่า)"

step "5) Alice force close ด้วย commitment tx เก่าที่ถูก revoke แล้ว 😈"
out=$(lnc alice closechannel --force --chan_point "$CP")
txid=$(echo "$out" | jget 'd["closing_txid"]')
echo "$CP"   > "$STATE_DIR/cheat-chanpoint"
echo "$txid" > "$STATE_DIR/cheat-txid"
wait_mempool "$txid"
ok "breach tx (commitment เก่า): $txid"
btc getrawtransaction "$txid" true | python3 -c '
import json,sys
tx=json.load(sys.stdin)
for o in tx["vout"]:
    print(f"""      output #{o["n"]}: {o["value"]:.8f} BTC""")'
mine 1

step "สถานะฝั่ง Alice"
lnc alice pendingchannels | python3 -c '
import json,sys
for c in json.load(sys.stdin)["pending_force_closing_channels"]:
    print(f"""      limbo_balance={c["limbo_balance"]} sat, maturity_height={c["maturity_height"]}, blocks_til_maturity={c["blocks_til_maturity"]}""")'
echo
warn "เงินส่วนของ Alice ถูกล็อคด้วย CSV timelock — ต้องรอครบจำนวนบล็อกด้านบนถึงจะถอนได้"
warn "ถ้า Bob กลับมาออนไลน์ก่อนครบเวลา Bob ใช้ revocation key ยึดเงินทั้งหมดได้ -> ./08-bob-justice.sh"
