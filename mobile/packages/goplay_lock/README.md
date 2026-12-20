# goplay_lock

The Kotlin module that locks the child's phone. It is a local Flutter plugin, used only by the GoPlay app, and it works on Android 8.0 (API 26) and newer.

- It counts the time used and decides when to lock: the daily limit, a schedule such as Bedtime, or **Lock now**.
- It covers the whole phone with the lock screen. Calls, emergency calls and GoPlay stay open.
- It works without internet, with the last rules the phone received, and it starts again after a restart.
- It tells the app when a permission is switched off, and warns the child before the phone locks.

The files and their jobs are listed in [mobile/README.md](../../README.md#the-lock-module-packagesgoplay_lock).

## Permissions on the child's phone

Accessibility, usage access, display over other apps, battery without limits, notifications and device admin. The app asks for them one by one.

On Android 13 and newer, an app installed from an APK file must first be allowed in **App info > ⋮ > Allow restricted settings**.

## Tests

The lock decision (`PolicyEngine` in `Policy.kt`) has no Android code inside, so it is tested on a laptop:

```bash
cd mobile/android
./gradlew :goplay_lock:testDebugUnitTest
```
