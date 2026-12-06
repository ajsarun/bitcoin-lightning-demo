#!/usr/bin/env bash
# เรียก bitcoin-cli ของ bitcoind: ./bitcoin-cli.sh getblockchaininfo
source "$(dirname "$0")/lib.sh"
btc "$@"
