#!/usr/bin/env bash
# สร้างเครือข่าย: bitcoind (regtest) + LND 3 ตัว แล้วแจกเงินให้ Alice, Bob, Carol คนละ 1 BTC
source "$(dirname "$0")/lib.sh"
AMOUNT_BTC=${1:-1}

step "เปิด container: bitcoind, alice, bob, carol"
dc up -d
mkdir -p "$STATE_DIR"

step "รอ bitcoind พร้อม"
for i in $(seq 1 60); do btc getblockchaininfo >/dev/null 2>&1 && break; sleep 1; done
btc getblockchaininfo >/dev/null || die "bitcoind ไม่ตอบสนอง"
ensure_miner_wallet
ok "bitcoind พร้อม (regtest)"

if (( $(btc getblockcount | tr -d '\r') < 101 )); then
  step "ขุด 101 บล็อกให้กระเป๋า miner (coinbase ต้องรอ 100 บล็อกถึงใช้ได้)"
  addr=$(miner getnewaddress | tr -d '\r')
  btc generatetoaddress 101 "$addr" >/dev/null
  ok "miner มีเงิน $(miner getbalance | tr -d '\r') BTC"
fi

step "รอ LND ทั้ง 3 node พร้อม"
for n in "${NODES[@]}"; do wait_lnd_ready "$n"; ok "$n  pubkey=$(pubkey "$n")"; done
wait_synced

step "แจกเงินคนละ $AMOUNT_BTC BTC (on-chain)"
for n in "${NODES[@]}"; do
  addr=$(lnc "$n" newaddress p2wkh | jget 'd["address"]')
  txid=$(miner sendtoaddress "$addr" "$AMOUNT_BTC" | tr -d '\r')
  info "$n <- $AMOUNT_BTC BTC  ($addr)  tx ${txid:0:16}…"
done

step "ขุด 6 บล็อกเพื่อยืนยันธุรกรรม"
mine 6

"$ROOT_DIR/scripts/02-balances.sh"
