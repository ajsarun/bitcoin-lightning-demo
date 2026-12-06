#!/usr/bin/env bash
# แสดงยอดเงินของแต่ละคน: on-chain (wallet) + off-chain (ใน channel)
source "$(dirname "$0")/lib.sh"

step "ยอดเงินของแต่ละคน (หน่วย: satoshi, 1 BTC = 100,000,000 sat)"
printf "    ${C_BOLD}%-7s %14s %12s %12s %12s %14s${C_RESET}\n" "node" "on-chain" "unconfirmed" "in-channel" "limbo" "total"
for n in "${NODES[@]}"; do
  if ! is_running "$n"; then printf "    %-7s %s\n" "$n" "${C_YELLOW}(offline)${C_RESET}"; continue; fi
  w=$(lnc "$n" walletbalance)
  c=$(lnc "$n" channelbalance)
  conf=$(echo "$w" | jget 'int(d["confirmed_balance"])')
  unconf=$(echo "$w" | jget 'int(d["unconfirmed_balance"])')
  chan=$(echo "$c" | jget 'int(d["local_balance"]["sat"])')
  limbo=$(lnc "$n" pendingchannels | jget 'int(d["total_limbo_balance"])')
  printf "    %-7s %14s %12s %12s %12s %14s\n" "$n" "$conf" "$unconf" "$chan" "$limbo" "$((conf + unconf + chan + limbo))"
done
echo
info "${C_DIM}on-chain = เงินในกระเป๋าบน blockchain | in-channel = ส่วนของเราใน channel ที่เปิดอยู่${C_RESET}"
info "${C_DIM}limbo = เงินจาก channel ที่ปิดแบบ force close และยังติด timelock (รอ sweep กลับเข้ากระเป๋า)${C_RESET}"
