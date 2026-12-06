#!/usr/bin/env bash
# ขุดบล็อกเพิ่ม: ./mine.sh [n=1]
source "$(dirname "$0")/lib.sh"
mine "${1:-1}"
