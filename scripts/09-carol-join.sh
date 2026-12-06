#!/usr/bin/env bash
# Carol เข้าร่วมเครือข่าย
# หมายเหตุ: Lightning channel เป็นของ 2 ฝ่ายเท่านั้น (multisig 2-of-2) Carol จึงเพิ่มตัวเองเข้าไปใน channel
# Alice–Bob โดยตรงไม่ได้ แต่ "เข้าร่วม" ได้ด้วยการเปิด channel กับ Bob แล้วใช้ channel Alice–Bob ที่มีอยู่
# เป็นส่วนหนึ่งของเส้นทาง:  Carol —— Bob —— Alice
# ใช้: ./09-carol-join.sh [capacity_sat=5000000] [peer=bob]
source "$(dirname "$0")/lib.sh"
CAP=${1:-5000000}; PEER=${2:-bob}

"$ROOT_DIR/scripts/03-open-channel.sh" "$CAP" carol "$PEER"

step "รอให้ Carol ได้รับข้อมูลเครือข่าย (gossip) — ต้องรู้จัก channel Alice–Bob ถึงจะ route ผ่านได้"
for i in $(seq 1 60); do
  edges=$(lnc carol describegraph | jget 'len(d["edges"])')
  (( edges >= 2 )) && break
  sleep 1
done
lnc carol describegraph | python3 -c '
import json,sys
d=json.load(sys.stdin)
names={n["pub_key"]:n["alias"] for n in d["nodes"]}
print(f"""      Carol รู้จัก {len(d["nodes"])} node, {len(d["edges"])} channel:""")
for e in d["edges"]:
    print(f"""        {names.get(e["node1_pub"],"?"):>6} <—> {names.get(e["node2_pub"],"?"):<6} capacity {e["capacity"]} sat""")'
ok "Carol เข้าร่วมเครือข่ายแล้ว และจ่ายเงินถึง Alice ผ่าน Bob ได้ -> ./10-carol-pay.sh"
