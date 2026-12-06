#!/usr/bin/env bash
# เรียก lncli ของ node ใดก็ได้: ./lncli.sh alice getinfo
source "$(dirname "$0")/lib.sh"
[[ $# -ge 2 ]] || die "ใช้: $0 <alice|bob|carol> <คำสั่ง lncli...>"
lnc "$@"
