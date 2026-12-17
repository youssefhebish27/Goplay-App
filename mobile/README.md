# GoPlay · Mobile app

One **Flutter** app with two sides:

- **Parent side:** account, children, daily limits, schedules, Lock now, live screen time, notifications, Reward Shop, settings.
- **Child side:** the child's own phone after pairing (home with their hero, time left, quiet times, rewards) and **Child Mode** on the parent's phone.

The phone lock itself is a native **Kotlin** module, [`packages/goplay_lock`](packages/goplay_lock), that keeps working without the app open and without internet.

## Run it

```bash
flutter pub get
flutter run --dart-define=API_URL=http://<your-laptop-ip>:5000/api/v1
```

Build an APK for real phones (against the live server):

```bash
# one APK for every phone (≈ 55 MB)
flutter build apk --release --target-platform android-arm,android-arm64 \
  --dart-define=API_URL=https://goplay-api-oheh.onrender.com/api/v1

# smaller APKs, one per CPU type (≈ 27 MB each)
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 \
  --dart-define=API_URL=https://goplay-api-oheh.onrender.com/api/v1
```

Check the code before a commit:

```bash
dart format -l 120 lib
flutter analyze
flutter test
```

**Android:** minimum Android 8.0 (API 26). The child's phone must allow **Accessibility**, **Usage access** and **Display over other apps**; the app walks the child through it.

## Folder structure

```text
mobile/
├── lib/
│   ├── main.dart             # App start, theme, language and right-to-left support
│   ├── api.dart              # Every call to the backend (one place)
│   ├── server.dart           # Which server to use (API_URL, or find one on the local Wi-Fi)
│   ├── live.dart             # Live updates from the server (Server-Sent Events)
│   ├── store.dart            # Small saved values (token, flags)
│   ├── guard.dart            # Talks to the lock module (permissions, protection)
│   ├── google_auth.dart      # "Continue with Google"
│   ├── setup.dart            # The heroes, age groups, interests
│   ├── lang.dart             # tr('English', 'عربي') and the current language
│   ├── theme.dart            # Colours and text styles
│   ├── widgets.dart          # Shared widgets (buttons, PIN pad, hero face …)
│   ├── fun.dart              # Small animations (pop-in, bob, confetti)
│   └── screens/              # One file per screen or flow (see below)
├── packages/goplay_lock/     # The Kotlin lock module (Flutter plugin)
├── android/                  # Android project + app-level Kotlin (policy sync, usage report)
├── assets/                   # Logo, heroes, icons, splash, fonts
└── test/                     # Layout and logic tests
```

### Screens

| Area | Files |
|---|---|
| Start | `splash_screen`, `start_screens` (language, intro, welcome), `terms_screen` |
| Account | `create_account_screen`, `login_screens`, `pin_screens`, `forgot_pin_screen`, `delete_account_screen` |
| First setup | `add_child_screen`, `rules_screen`, `reward_screen`, `connect_screen`, `setup_exit` |
| Parent | `parent_tabs`, `home_screen`, `child_detail_screen` (screen time), `limits_screen`, `settings_screens` |
| Child | `child_screens` (pairing), `protect_screen` (permissions), `hero_screen` (pick a hero), `child_hub_screen` (home), `my_hero_screen`, `lock_screen`, `child_mode_screens` |

## The lock module (`packages/goplay_lock`)

| File | Job |
|---|---|
| `GuardService.kt` | Foreground service: counts the time used, decides when to lock |
| `GuardAccessibilityService.kt` | Sees which app is open and brings the lock back on top |
| `Wall.kt` | The full-screen lock |
| `Policy.kt` | The rules from the server and the decision: open, or locked and why (works offline) |
| `Prefs.kt` | Saved state on the phone: the policy, minutes used per day and per app |
| `Helpers.kt` | Shares the latest decision with Flutter and the lock screen |
| `Permissions.kt` | Which permissions are on |
| `Warnings.kt` | Warns the child 5 minutes and 1 minute before the phone locks |
| `AdminReceiver.kt` | Device admin, so GoPlay can't be uninstalled without the parent |
| `GoplayLockPlugin.kt` | The bridge between Dart and Kotlin |

App-level Kotlin in `android/app/src/main/kotlin/…`: `PolicySync.kt` (gets the policy, sends usage and protection), `UsageReport.kt` (apps used today), `ParentNotify.kt` (notifications on the parent's phone, such as "protection is off"), `GoPlayApp.kt` (starts the policy sync with the app).

## Notes

- The app id is `com.goplay.goplay_test`. It is kept on purpose: the Google sign-in client is tied to it.
- The whole interface is in English and Arabic (right-to-left). Every text is written as `tr('English', 'عربي')`, and the language changes in one frame, with nothing lost on the screen (`lib/lang.dart`).
