# Full reset of the GoPlay test app's permissions on the connected phone, so you can allow them again from zero.
# The app's own "Reset permissions" button can only turn off accessibility and device admin;
# Android lets only Settings (or adb, like here) take back the others.
# Usage (tablet connected by USB):   powershell -File tools\reset-permissions.ps1
param([string]$Package = "com.goplay.goplay_lock_example")

$env:ADB_LIBUSB = "0"
$adb = "D:\dev\android-sdk\platform-tools\adb.exe"
$svc = "$Package/com.goplay.lock.GuardAccessibilityService"

# 1. Accessibility: remove only our service, keep any others the phone has on
$on = (& $adb shell settings get secure enabled_accessibility_services).Trim()
$keep = ($on -split ':' | Where-Object { $_ -and $_ -ne 'null' -and $_ -ne $svc }) -join ':'
if ($keep) { & $adb shell settings put secure enabled_accessibility_services $keep }
else { & $adb shell settings delete secure enabled_accessibility_services | Out-Null }

# 2. Usage access + display over other apps
& $adb shell appops set $Package GET_USAGE_STATS default
& $adb shell appops set $Package SYSTEM_ALERT_WINDOW default

# 3. Battery: put the app back under battery optimization
& $adb shell dumpsys deviceidle whitelist -$Package | Out-Null

# 4. Stop the app (device admin and saved data are cleared by the in-app button)
& $adb shell am force-stop $Package

Write-Host "Done. Open GoPlay: accessibility, usage, overlay and battery should show Allow again."
Write-Host "Notifications are on by default; turn them off in Settings > Apps > GoPlay if you want to test that row."
