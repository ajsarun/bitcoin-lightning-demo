#!/usr/bin/env bash
# ฟังก์ชันที่ทุก script ใช้ร่วมกัน: เรียก bitcoin-cli / lncli, ขุดบล็อก, รอ node พร้อม
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
STATE_DIR="$ROOT_DIR/state"
NODES=(alice bob carol)

# ---------- docker ----------
# ใช้ $DOCKER ถ้าตั้งไว้; บน WSL ที่ยังไม่เปิด WSL integration จะลองใช้ docker.exe ของ Docker Desktop
if [[ -z "${DOCKER:-}" ]]; then
  if docker info >/dev/null 2>&1; then
    DOCKER=docker
  elif [[ -x "/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe" ]]; then
    DOCKER="/mnt/c/Program Files/Docker/Docker/resources/bin/docker.exe"
  else
    DOCKER=docker
  fi
fi
dc() { "$DOCKER" compose "$@"; }

# ---------- output ----------
C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'; C_BLUE=$'\e[34m'; C_MAGENTA=$'\e[35m'
step() { echo; echo "${C_BOLD}${C_BLUE}==> $*${C_RESET}"; }
info() { echo "    $*"; }
ok()   { echo "    ${C_GREEN}✔ $*${C_RESET}"; }
warn() { echo "    ${C_YELLOW}! $*${C_RESET}"; }
die()  { echo "${C_RED}✘ $*${C_RESET}" >&2; exit 1; }

# ---------- JSON (ใช้ python3 แทน jq) ----------
# ตัวอย่าง: echo "$json" | jget 'd["synced_to_chain"]'
jget() { python3 -c 'import json,sys; d=json.load(sys.stdin); r=eval(sys.argv[1]); print(json.dumps(r, ensure_ascii=False) if isinstance(r,(dict,list)) else ("" if r is None else r))' "$1"; }

sat2btc() { python3 -c 'import sys; print(f"{int(sys.argv[1])/1e8:.8f}")' "$1"; }

# ---------- bitcoind ----------
btc()   { dc exec -T bitcoind bitcoin-cli -regtest -rpcuser=demo -rpcpassword=demo "$@" </dev/null; }
miner() { btc -rpcwallet=miner "$@"; }

ensure_miner_wallet() {
  if ! btc listwallets | grep -q '"miner"'; then
    btc loadwallet miner >/dev/null 2>&1 || btc createwallet miner >/dev/null
  fi
}

# ---------- lnd ----------
lnc() { local node=$1; shift; dc exec -T "$node" lncli --network=regtest "$@" </dev/null; }

is_running() { dc ps --status running --services 2>/dev/null | tr -d '\r' | grep -qx "$1"; }
running_nodes() { local n; for n in "${NODES[@]}"; do is_running "$n" && echo "$n"; done; return 0; }

declare -A _PUBKEY_CACHE=()
pubkey() {
  [[ -n "${_PUBKEY_CACHE[$1]:-}" ]] || _PUBKEY_CACHE[$1]=$(lnc "$1" getinfo | jget 'd["identity_pubkey"]')
  echo "${_PUBKEY_CACHE[$1]}"
}

wait_lnd_ready() {
  local node=$1 i
  for i in $(seq 1 90); do
    if lnc "$node" getinfo >/dev/null 2>&1; then return 0; fi
    sleep 1
  done
  die "$node ไม่พร้อมภายใน 90 วินาที (ดู log: docker compose logs $node)"
}

# รอให้ lnd ทุกตัวที่รันอยู่ sync ถึงบล็อกล่าสุด
wait_synced() {
  local height node i info
  height=$(btc getblockcount | tr -d '\r')
  for node in $(running_nodes); do
    for i in $(seq 1 60); do
      info=$(lnc "$node" getinfo 2>/dev/null || echo '{}')
      if [[ "$(echo "$info" | jget 'd.get("synced_to_chain")')" == "True" &&
            "$(echo "$info" | jget 'd.get("block_height")')" == "$height" ]]; then
        break
      fi
      [[ $i == 60 ]] && die "$node sync ไม่ถึงบล็อก $height"
      sleep 1
    done
  done
}

mine() {
  local n=${1:-1} addr
  ensure_miner_wallet
  addr=$(miner getnewaddress | tr -d '\r')
  btc generatetoaddress "$n" "$addr" >/dev/null
  info "${C_DIM}⛏  ขุดเพิ่ม $n บล็อก (ความสูงปัจจุบัน $(btc getblockcount | tr -d '\r'))${C_RESET}"
  wait_synced
}

# รอจนธุรกรรมเข้า mempool
wait_mempool() {
  local txid=$1 i
  for i in $(seq 1 30); do
    btc getmempoolentry "$txid" >/dev/null 2>&1 && return 0
    sleep 1
  done
  die "ธุรกรรม $txid ไม่เข้า mempool"
}

# channel point ของ channel ระหว่าง $1 กับ $2 (ตัวล่าสุด) ว่างถ้าไม่มี
chan_point() {
  local from=$1 to=$2 pk
  pk=$(pubkey "$to")
  lnc "$from" listchannels | jget "next((c['channel_point'] for c in reversed(d['channels']) if c['remote_pubkey']=='$pk'), '')"
}

wait_channel_active() {
  local from=$1 to=$2 pk i
  pk=$(pubkey "$to")
  for i in $(seq 1 60); do
    if [[ "$(lnc "$from" listchannels --active_only | jget "any(c['remote_pubkey']=='$pk' for c in d['channels'])")" == "True" ]]; then
      return 0
    fi
    sleep 1
  done
  die "channel $from <-> $to ไม่ active"
}

connect_peer() {
  local from=$1 to=$2 pk
  pk=$(pubkey "$to")
  lnc "$from" connect "$pk@$to:9735" >/dev/null 2>&1 || true   # ต่ออยู่แล้วก็ไม่เป็นไร
}

# ชื่อ node จาก pubkey (ใช้ตอนแสดงผล)
alias_of() {
  local pk=$1 node
  for node in $(running_nodes); do
    [[ "$(pubkey "$node")" == "$pk" ]] && { echo "$node"; return; }
  done
  echo "${pk:0:12}…"
}

valid_node() { [[ " ${NODES[*]} " == *" $1 "* ]] || die "ไม่รู้จัก node '$1' (ใช้ได้: ${NODES[*]})"; }
