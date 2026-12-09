# GoPlay modules

Three Flutter / Android projects, tested on a Samsung Galaxy Tab A (SM-T585, Android 8.1) and a Redmi 9C (Android 10).

| Folder | App name | What it is |
|---|---|---|
| `goplay-lock/` | GoPlay_Lock_Module | The lock plugin (`goplay_lock`, Kotlin) + its example app. Locks the child's phone: Lock now > schedule (Bedtime) > daily limit. |
| `goplay-pairing-child/` | GoPlay_Pairing_Module_Child | Child phone: Welcome → I'm a Child → scan QR / type 6 digits → Hi Adam → 🛡️ Protect this phone. Uses `goplay-lock` as it is, plus `PolicySync.kt` (GET /child/policy every 5 s) so the parent can lock it. |
| `goplay-pairing-parent/` | GoPlay_Pairing_Module_Parent | Parent phone: Welcome → I'm a Parent → Connect Adam (QR) → connected → screen time → Lock now → Locked by you → Unlock now. Back = reset (unpair). |

The server is this repo (`src/`): pairing, devices, lock and policy APIs.

## Build

```
flutter pub get
flutter build apk --release --target-platform android-arm,android-arm64
```

- **No laptop address is needed.** The apps find the server by themselves (`lib/server.dart`): first the address that worked last time, then one "GOPLAY?" broadcast that the server answers (UDP port 5001, `src/lib/discovery.js`), then every address on the phone's Wi-Fi or hotspot, on port 5000. If nothing answers, the app asks for the laptop's address (`npm run demo` prints it).
- `--dart-define=API_URL=http://<laptop-ip>:5000/api/v1` still works, as the first address to try.
- The child app's test mode (a fake server inside the app; codes 482910 / 111111 / 222222): `--dart-define=API_URL=test`.
- The parent app logs in with the test account from `prisma/seed.js` (test values only). Run `npm run db:seed` once.
- VS Code shows thousands of Dart errors until `flutter pub get` has run once in each project (`goplay-lock`, `goplay-lock/example`, `goplay-pairing-child`, `goplay-pairing-parent`).

For the demo day steps, see [DEMO.md](../DEMO.md).

## Use the lock plugin from another app

```yaml
goplay_lock:
  git:
    url: https://github.com/youssefhebish27/goplay-backend.git
    path: goplay-modules/goplay-lock
    ref: main
```
