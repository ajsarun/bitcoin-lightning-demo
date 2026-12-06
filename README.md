# Lightning Network Demo (Bitcoin regtest + LND บน Docker)

เครือข่าย Bitcoin จำลอง (regtest) พร้อม Lightning node 3 ตัว คือ **Alice**, **Bob** และ **Carol**
(ในโค้ดใช้ชื่อ `carol`) สำหรับทดลองเปิด channel, ซื้อขาย, ปิด channel, ลองโกงด้วย state เก่า และดูว่าระบบลงโทษผู้โกงอย่างไร

```
                    ┌──────────────────────────┐
                    │  bitcoind (regtest)      │   blockchain จำลอง ขุดบล็อกได้ทันที
                    │  RPC 18443, ZMQ 28332/3  │
                    └──────┬─────────┬─────────┘
                           │         │         │
                    ┌──────┴──┐ ┌────┴────┐ ┌──┴──────┐
                    │  alice  │ │   bob   │ │  carol  │   LND v0.18.5 (แต่ละคนมี wallet ของตัวเอง)
                    └────┬────┘ └──┬───┬──┘ └────┬────┘
                         └─channel─┘   └─channel─┘
                          (03-open)     (09-carol-join)
```

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/ajsarun/bitcoin-lightning-demo)

## รันบน GitHub Codespaces (ไม่ต้องติดตั้งอะไรเลย)

1. กดปุ่ม **Open in GitHub Codespaces** ด้านบน (หรือ **Code → Codespaces → Create codespace on main**)
2. รอให้ codespace สร้างเสร็จ (ครั้งแรกประมาณ 2–3 นาที — ระบบจะติดตั้ง Docker และดึง image ของ bitcoind/LND ให้อัตโนมัติ)
3. เปิด Terminal แล้วรัน `./scripts/01-setup.sh` ได้ทันที จากนั้นทำตาม [ลำดับการสาธิต](#ลำดับการสาธิตที่แนะนำ)

ตั้งค่าอยู่ใน [`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json): ใช้ Ubuntu 24.04 + Docker-in-Docker
และ Python 3 เครื่องขนาด 2 core / 4 GB ก็พอ — อย่าลืม **Stop codespace** เมื่อเลิกใช้เพื่อไม่ให้เสียโควต้า

## สิ่งที่ต้องมี (กรณีรันบนเครื่องตัวเอง)

- Docker + Docker Compose v2 (`docker compose ...`)
- `bash` และ `python3` (3.8 ขึ้นไป, ใช้แทน `jq` ในการอ่าน JSON)
- พอร์ตว่าง: `18443` (bitcoind RPC), `10001`–`10003` (gRPC ของ alice/bob/carol)

> **WSL2:** ถ้ายังไม่ได้เปิด *Docker Desktop → Settings → Resources → WSL integration* script จะใช้
> `docker.exe` ของ Docker Desktop ให้อัตโนมัติ หรือกำหนดเองได้ด้วย `DOCKER=/path/to/docker ./scripts/...`

image ที่ใช้: `bitcoin/bitcoin:28.1` และ `lightninglabs/lnd:v0.18.5-beta`
(เปลี่ยนได้ด้วยตัวแปร `BITCOIN_VERSION`, `LND_VERSION`)

## เริ่มต้นอย่างเร็ว

```bash
./scripts/01-setup.sh
```

```bash
./scripts/03-open-channel.sh
```

```bash
./scripts/04-pay.sh 500000
```

```bash
./scripts/05-channel-balances.sh
```

ทุก script รันจากโฟลเดอร์ไหนก็ได้ และพิมพ์คำอธิบายเป็นขั้นตอนว่ากำลังทำอะไร

---

## ลำดับการสาธิตที่แนะนำ

### ตอนที่ 1 — ใช้งานปกติ

| # | คำสั่ง | สิ่งที่เกิดขึ้น |
|---|---|---|
| 1 | `./scripts/01-setup.sh` | สร้างเครือข่าย, แจกคนละ 1 BTC |
| 2 | `./scripts/02-balances.sh` | ทุกคนมี 100,000,000 sat on-chain |
| 3 | `./scripts/03-open-channel.sh` | Alice เปิด channel 0.1 BTC ไปหา Bob |
| 4 | `./scripts/04-pay.sh 500000` | Alice ซื้อของจาก Bob 500,000 sat (ไม่มีธุรกรรม on-chain เลย) |
| 5 | `./scripts/04-pay.sh 20000 bob alice "กาแฟ"` | Bob ซื้อกาแฟจาก Alice (จ่ายย้อนทางได้) |
| 6 | `./scripts/05-channel-balances.sh` | ดูยอดของแต่ละฝ่ายใน channel |
| 7 | `./scripts/09-carol-join.sh` | Carol เปิด channel กับ Bob → Carol — Bob — Alice |
| 8 | `./scripts/10-carol-pay.sh 20000` | Carol จ่าย Alice **ผ่าน Bob**, Bob ได้ค่าธรรมเนียม |
| 9 | `./scripts/06-close-channel.sh` | ปิด channel Alice–Bob แบบปกติ เงินกลับเข้ากระเป๋า on-chain |

### ตอนที่ 2 — Alice โกง, Bob ลงโทษ

| # | คำสั่ง | สิ่งที่เกิดขึ้น |
|---|---|---|
| 1 | `./scripts/03-open-channel.sh` | เปิด channel Alice–Bob ใหม่ (ถ้าปิดไปแล้วในตอนที่ 1) |
| 2 | `./scripts/04-pay.sh 500000` | ให้มีการซื้อขายสักครั้ง |
| 3 | `./scripts/07-alice-cheat.sh 2000000` | Alice เก็บ state เก่า → ซื้อของ 2,000,000 sat → Bob ออฟไลน์ → Alice ปิด channel ด้วย state เก่า |
| 4 | `./scripts/02-balances.sh` | เงินของ Alice อยู่ในช่อง `limbo` (ติด timelock) |
| 5 | `./scripts/08-bob-justice.sh` | Bob กลับมา เห็นการโกง ยึดเงิน **ทั้งหมด** ใน channel |

ต้องการเริ่มใหม่ทั้งหมด: `./scripts/reset.sh` แล้ว `./scripts/01-setup.sh`

---

## รายละเอียดแต่ละ script

### `01-setup.sh [btc_per_user=1]` — สร้างเครือข่ายและแจกเงิน
1. `docker compose up -d` เปิด bitcoind และ LND 3 ตัว
2. สร้างกระเป๋า `miner` ใน bitcoind แล้วขุด 101 บล็อก (เงินรางวัลจากการขุด (coinbase) ต้องรอ 100 บล็อกถึงจะใช้ได้)
3. รอ LND ทุกตัวพร้อม (`--noseedbackup` ทำให้สร้างกระเป๋าเองโดยไม่ต้องตั้งรหัส)
4. ขอ address จาก LND แต่ละตัว (`lncli newaddress`) แล้วโอนให้คนละ 1 BTC จากกระเป๋า miner
5. ขุด 6 บล็อกเพื่อยืนยันธุรกรรม แล้วแสดงยอดเงิน

### `02-balances.sh` — ตรวจสอบยอดเงินของแต่ละคน
| คอลัมน์ | ความหมาย |
|---|---|
| `on-chain` | เงินในกระเป๋า Bitcoin ปกติที่ยืนยันแล้ว (`walletbalance`) |
| `unconfirmed` | เงินที่ยังรอยืนยันบน blockchain |
| `in-channel` | ส่วนของเราใน channel ที่เปิดอยู่ (`channelbalance`) |
| `limbo` | เงินจาก channel ที่ถูก force close และยังติด timelock |
| `total` | ผลรวม — ใช้ดูว่าใครได้/เสียเงินไปเท่าไร |

### `03-open-channel.sh [capacity_sat=10000000] [from=alice] [to=bob]` — เปิด channel
1. Alice เชื่อมต่อ Bob แบบ peer (`lncli connect`)
2. `lncli openchannel` สร้าง **funding transaction** ล็อคเงินของ Alice ไว้ใน multisig 2-of-2 (ต้องมีลายเซ็นทั้งสองฝ่ายถึงจะใช้ได้)
3. ขุด 6 บล็อก → channel `active` และถูกประกาศให้ node อื่นรู้จัก (gossip)

เงินทั้งหมดในตอนแรกเป็นของผู้เปิด (Alice) ฝั่ง Bob มี 0 — จึงต้องให้ Alice จ่ายก่อน Bob ถึงจะจ่ายกลับได้
ขนาดสูงสุดของ channel ปกติคือ 16,777,215 sat

### `04-pay.sh <amount_sat> [buyer=alice] [seller=bob] [memo]` — ซื้อขาย
1. ผู้ขายสร้าง **invoice** (`addinvoice`) ซึ่งมี `payment_hash` = hash ของความลับ (preimage) ที่ผู้ขายถือไว้
2. ผู้ซื้อถอดรหัส invoice ดูยอดและรายละเอียด (`decodepayreq`)
3. ผู้ซื้อจ่าย (`payinvoice`) → ทั้งสองฝ่ายลงชื่อ commitment transaction ชุดใหม่ และ **revoke ชุดเก่า**
4. ผู้ขายยืนยันว่า invoice เป็น `SETTLED` — preimage ที่ผู้ซื้อได้คืนมาคือใบเสร็จ

```bash
./scripts/04-pay.sh 50000                       # Alice ซื้อจาก Bob 50,000 sat
./scripts/04-pay.sh 20000 bob alice "กาแฟ"       # Bob ซื้อจาก Alice
```

### `05-channel-balances.sh` — ยอดเงินใน channel
แสดงทุก channel จากมุมมองของแต่ละ node: `local` (ของเรา), `remote` (ของอีกฝ่าย), `commit_fee`
(ค่าธรรมเนียมที่กันไว้สำหรับกรณีต้องปิด channel บน chain ซึ่งผู้เปิด channel เป็นคนจ่าย) และ `updates` (จำนวน state)

`capacity = local + remote + commit_fee + 660` (anchor output 2 อันละ 330 sat)

### `06-close-channel.sh [from=alice] [to=bob]` — ปิด channel แบบปกติ (cooperative close)
ทั้งสองฝ่ายตกลงยอดสุดท้ายร่วมกันแล้วลงชื่อ closing transaction ที่จ่ายเงินให้แต่ละคนตรง ๆ **ไม่มี timelock**
ขุด 6 บล็อกแล้วเงินกลับเข้ากระเป๋า on-chain ทันที (ต้องออนไลน์ทั้งสองฝ่าย)

### `07-alice-cheat.sh [amount_sat=2000000]` — Alice พยายามโกงด้วย state เก่า
1. Alice หยุด node แล้วแอบสำเนา `channel.db` (state ที่เธอยังมีเงินมาก) ไว้ที่ `state/alice-channel-old.tar`
2. Alice ซื้อของจาก Bob → state ใหม่ ซึ่ง Alice ต้องส่ง **revocation secret** ของ state เก่าให้ Bob
3. **Bob ออฟไลน์** (`docker compose stop bob`)
4. Alice กู้ `channel.db` เก่ากลับมา — node ของเธอ "เชื่อ" ว่ายังมีเงินเท่าเดิม
5. `lncli closechannel --force` → broadcast commitment transaction เก่าที่ถูก revoke แล้ว (**breach transaction**)

ผลคือเงินส่วนของ Alice ถูกล็อคด้วย **CSV timelock** (`to_self_delay`, ในตัวอย่างประมาณ 1,200 บล็อก)
ส่วนเงินของ Bob ใน state เก่าจ่ายให้ Bob ตรง ๆ

> **ทำไมต้องให้ Bob ออฟไลน์?** ถ้า Bob ออนไลน์ ตอนที่ node ทั้งสองเชื่อมต่อกันจะแลกข้อความ `channel_reestablish`
> และ LND ของ Alice จะรู้ทันทีว่าตัวเองใช้ state เก่า (data-loss protection) แล้วไม่ยอม force close
> ในโลกจริงผู้โกงจึงต้องรอจังหวะที่อีกฝ่ายออฟไลน์

### `08-bob-justice.sh` — Bob โต้แย้ง (justice transaction)
1. Bob กลับมาออนไลน์และ sync blockchain
2. LND ของ Bob เห็นว่า funding output ถูกใช้โดย commitment tx ที่ **เคยถูก revoke แล้ว**
3. Bob ใช้ revocation secret ที่ Alice เคยให้ไว้ สร้าง revocation key แล้วเบิกเงินส่วนของ Alice
   ได้ทันทีโดยไม่ต้องรอ timelock — รวมกับส่วนของตัวเองใน **justice transaction** เดียว
4. ขุดบล็อกจน justice tx ยืนยัน แล้วแสดง `close_type=BREACH_CLOSE` และยอดเงิน

ผลลัพธ์: **Bob ได้เงินทั้ง channel** (หักค่าธรรมเนียม) ส่วน Alice เสียเงินในส่วนของตัวเองทั้งหมด
นี่คือเหตุผลที่การโกงใน Lightning ไม่คุ้ม

> หลังจากนี้ `02-balances.sh` ยังแสดงเงินของ Alice ในช่อง `limbo` อยู่ — เป็น **ตัวเลขลวง** เพราะ node ของ Alice
> ทำงานบนฐานข้อมูลเก่าและยังคิดว่าจะได้เงินคืนเมื่อครบ timelock ทั้งที่ output นั้นถูก Bob ใช้ไปแล้ว
> ยอดจริงของ Alice คือ `on-chain` เท่านั้น (ตัวเลขนี้จะหายไปเองเมื่อขุดจนเลย maturity height)

### `09-carol-join.sh [capacity_sat=5000000] [peer=bob]` — Carol เข้าร่วม
**ข้อควรเข้าใจ:** Lightning channel เป็นของ 2 ฝ่ายเท่านั้น (multisig 2-of-2) — Carol เพิ่มตัวเองเข้าไปใน channel
Alice–Bob โดยตรงไม่ได้ แต่ "เข้าร่วม" ได้โดย **เปิด channel กับ Bob** แล้วใช้ channel Alice–Bob ที่เปิดอยู่
เป็นส่วนหนึ่งของเส้นทาง script จะรอจน Carol ได้รับ gossip และรู้จัก channel ทั้งสองเส้น

### `10-carol-pay.sh [amount_sat=100000] [to=alice] [memo]` — Carol ใช้จ่าย
1. ผู้รับ (ค่าเริ่มต้น Alice) ออก invoice
2. ตรวจว่า Bob มีเงินฝั่งตัวเองใน channel Bob→Alice พอ (ต้องเหลือ **channel reserve** 1% ของ capacity)
3. Carol หาเส้นทาง (`queryroutes`) และแสดงแต่ละ hop และค่าธรรมเนียม
4. Carol จ่าย: ใช้ **HTLC** ล็อคเงินด้วย `payment_hash` เดียวกันทุก hop — Bob ส่งต่อได้โดยไม่มีสิทธิ์ขโมยเงิน
5. แสดง `fwdinghistory` ของ Bob ว่าได้ค่าธรรมเนียมเท่าไร (ค่าเริ่มต้น 1 sat + 1 ppm)

```bash
./scripts/10-carol-pay.sh 20000            # Carol -> Bob -> Alice
./scripts/10-carol-pay.sh 5000 bob         # Carol -> Bob ตรง ๆ
```

### `11-force-close.sh [from=alice] [to=bob]` — (เพิ่มเติม) ปิดฝ่ายเดียวแบบสุจริต
ใช้ state ล่าสุดปิด channel เองเมื่ออีกฝ่ายไม่ตอบ — ผู้ปิดต้องรอ timelock (script ขุดบล็อกให้ครบ)
ส่วนอีกฝ่ายได้เงินหลังผ่านไป 1 บล็อก เทียบกับ `07` จะเห็นว่าโครงสร้างธุรกรรมเหมือนกัน
ต่างกันแค่ state นั้นถูก revoke แล้วหรือยัง

### script ช่วยเหลือ
| script | ใช้ทำอะไร |
|---|---|
| `mine.sh [n=1]` | ขุดบล็อกเพิ่ม |
| `lncli.sh <node> <คำสั่ง>` | เรียก `lncli` ตรง ๆ เช่น `./scripts/lncli.sh bob listchannels` |
| `bitcoin-cli.sh <คำสั่ง>` | เรียก `bitcoin-cli` เช่น `./scripts/bitcoin-cli.sh getblockcount` |
| `reset.sh` | ลบทุกอย่างเพื่อเริ่มใหม่ |
| `lib.sh` | ฟังก์ชันที่ใช้ร่วมกัน (ไม่ต้องรันเอง) |

---

## สถานการณ์อื่นที่น่าสาธิต

1. **Bob กลับมาช้าเกินไป** — รัน `07-alice-cheat.sh` แล้ว `./scripts/mine.sh 1250` (เกิน timelock)
   ก่อนรัน `08-bob-justice.sh` → Alice ถอนเงินออกไปได้ก่อนและโกงสำเร็จ
   แสดงให้เห็นว่าต้องออนไลน์เป็นระยะหรือใช้ watchtower
2. **Watchtower** — เปิด `--watchtower.active` ที่ Carol และ `--wtclient.active` ที่ Bob
   (`lncli wtclient add <pubkey>@carol:9911`) แล้วให้ Bob ออฟไลน์ตลอด: Carol จะ broadcast justice tx แทน Bob
3. **Channel reserve และ liquidity** — เปิด channel ใหม่แล้วรัน `10-carol-pay.sh` ทันที จะล้มเหลวเพราะ Bob
   ไม่มีเงินฝั่งตัวเอง; แก้ด้วยการเปิด channel แบบ `--push_amt` หรือ circular rebalance
   (`--allow-circular-route` เปิดไว้แล้ว)
4. **Hold invoice (escrow)** — `lncli addholdinvoice` → ผู้ซื้อจ่ายแล้วเงินค้างเป็น HTLC จนผู้ขาย
   `settleinvoice` (ส่งของแล้ว) หรือ `cancelinvoice` (คืนเงิน) และถ้าค้างจนเลยเวลาหมดอายุ (CLTV) channel จะถูก force close พร้อม HTLC บน chain
5. **Keysend** — จ่ายโดยไม่ต้องมี invoice: `./scripts/lncli.sh carol sendpayment --dest <pubkey> --amt 1000 --keysend`
6. **Multi-path payment (MPP)** — ให้ Carol มี 2 channel แล้วจ่ายยอดที่มากกว่า channel ใดช่องหนึ่งจะรับได้
7. **นโยบายค่าธรรมเนียม** — `./scripts/lncli.sh bob updatechanpolicy --base_fee_msat 5000 --fee_rate_ppm 1000 --time_lock_delta 40`
   แล้วให้ Carol จ่ายอีกครั้งเพื่อดูค่าธรรมเนียมที่เปลี่ยน
8. **Private channel / route hint** — เปิด channel ด้วย `--private` แล้วออก invoice ด้วย `--private`

---

## การแก้ปัญหา

| อาการ | วิธีแก้ |
|---|---|
| `docker could not be found in this WSL 2 distro` | เปิด WSL integration ใน Docker Desktop (script จะลองใช้ `docker.exe` ให้อยู่แล้ว) |
| `FAILURE_REASON_NO_ROUTE` | ผู้ส่งต่อมีเงินฝั่งตัวเองไม่พอ (ดู channel reserve) — ให้ผู้รับจ่ายให้ Bob ก่อน |
| node ไม่ขึ้น | `docker compose logs alice` |
| ดูว่า Bob ตรวจเจอการโกง | `docker compose logs bob \| grep -i breach` |
| อยากเริ่มใหม่ | `./scripts/reset.sh` แล้ว `./scripts/01-setup.sh` |

> ⚠️ ใช้เพื่อการศึกษาเท่านั้น: รหัสผ่าน RPC ตายตัว, กระเป๋าไม่มี seed backup และทำงานบน regtest
