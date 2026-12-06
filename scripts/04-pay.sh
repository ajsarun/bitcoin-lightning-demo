#!/usr/bin/env bash
# ซื้อขายผ่าน Lightning: ผู้ขายออก invoice, ผู้ซื้อจ่าย
# ใช้: ./04-pay.sh <amount_sat> [buyer=alice] [seller=bob] [memo]
#   ./04-pay.sh 50000                    -> Alice ซื้อของจาก Bob 50,000 sat
#   ./04-pay.sh 20000 bob alice "กาแฟ"     -> Bob ซื้อกาแฟจาก Alice 20,000 sat
source "$(dirname "$0")/lib.sh"
[[ $# -ge 1 ]] || die "ใช้: $0 <amount_sat> [buyer=alice] [seller=bob] [memo]"
AMT=$1; BUYER=${2:-alice}; SELLER=${3:-bob}; MEMO=${4:-"สินค้าจาก $SELLER"}
valid_node "$BUYER"; valid_node "$SELLER"

step "$SELLER (ผู้ขาย) ออก invoice $AMT sat  memo=\"$MEMO\""
inv=$(lnc "$SELLER" addinvoice --amt "$AMT" --memo "$MEMO")
payreq=$(echo "$inv" | jget 'd["payment_request"]')
rhash=$(echo "$inv" | jget 'd["r_hash"]')
info "payment_request: ${payreq:0:60}…"
info "payment_hash   : $rhash"

step "$BUYER (ผู้ซื้อ) ถอดรหัส invoice ก่อนจ่าย"
lnc "$BUYER" decodepayreq "$payreq" | jget '{k: d[k] for k in ("destination","num_satoshis","description","expiry")}'

step "$BUYER จ่าย invoice"
lnc "$BUYER" payinvoice --force "$payreq"

step "ตรวจสอบสถานะ invoice ที่ฝั่ง $SELLER"
state=$(lnc "$SELLER" lookupinvoice "$rhash" | jget 'd["state"]')
[[ "$state" == "SETTLED" ]] && ok "invoice: $state — $SELLER ได้รับเงินแล้ว" || warn "invoice: $state"

"$ROOT_DIR/scripts/05-channel-balances.sh"
