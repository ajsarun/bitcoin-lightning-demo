#!/usr/bin/env bash
# ลบเครือข่ายทั้งหมดแล้วเริ่มใหม่จากศูนย์ (ใช้ ./01-setup.sh ต่อ)
source "$(dirname "$0")/lib.sh"
step "ลบ container และข้อมูลทั้งหมด"
dc down -v --remove-orphans
rm -rf "$STATE_DIR"
ok "เรียบร้อย"
