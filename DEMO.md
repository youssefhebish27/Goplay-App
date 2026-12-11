# GoPlay demo day

One page: what to do, in order, from opening the laptop to locking the child's phone.

## The apps

The APKs are in `D:\GoPlay\apks`. Install them the night before.

| APK | Install on | What it shows |
|---|---|---|
| `GoPlay-Pairing-Parent.apk` | The parent's phone | Connect Adam (QR) → screen time → Lock now / Unlock now |
| `GoPlay-Pairing-Child.apk` | The child's phone or tablet | Scan the QR → Hi Adam → Protect this phone → gets locked |
| `GoPlay-Lock.apk` | The child's tablet | The lock module alone: Protect this phone (6 permissions) → Lock now. Needs no server and no internet. |
| `GoPlay-Test.apk` | Any phone (optional) | The full parent journey: sign up, log in, forgot password, setup, Child Mode |

**No laptop address is built into the apps.** They find the server on the hotspot by themselves.

## At the university

1. **Turn on the hotspot** on the phone that shares the internet. Its mobile data must be on, because the database is online.
2. **Connect the laptop, the parent's phone and the child's phone** to that hotspot.
3. **Start the server.** On the laptop, open a terminal in `goplay-backend` and run:
   ```
   npm run demo
   ```
   Check that it says `Database : connected`, and note the `Laptop` address.
4. **Open the docs:** http://localhost:5000/docs
5. **Parent's phone:** open GoPlay Pairing Parent → I'm a Parent → Connect Adam. A QR shows.
6. **Child's phone:** open GoPlay Pairing Child → I'm a Child → scan the QR → Hi Adam → 🛡️ Protect this phone (turn on the permissions).
7. **Parent's phone:** "Adam's phone is connected!" → Continue → Adam's screen time → **Lock now**. The child's phone locks within a few seconds. Then **Unlock now**.

## If something goes wrong

| You see | Do this |
|---|---|
| `Port 5000 is already in use` | Another terminal already runs the server. Use that one, or close it with Ctrl + C and run `npm run demo` again. |
| `Database : NOT connected` | The laptop has no internet. Check that the hotspot phone's mobile data is on. |
| An app says **Can't find the GoPlay server** | Check that the phone is on the same hotspot. Or type the `Laptop` address from `npm run demo` and press **Use this address**. |
| Windows asks to allow Node.js on the network | Press **Allow** (Public networks too). |
| The child's phone was paired at home | Open the child app once on the hotspot, so it learns the new address. Or reset it and pair again (pairing live looks better anyway). |
| The child's phone does not lock | Open the child app → Protect this phone, and turn on every permission. |

## Test account

The parent app logs in by itself with the test account from `prisma/seed.js`. If the database was emptied, run `npm run db:seed` once.
