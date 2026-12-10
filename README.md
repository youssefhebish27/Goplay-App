# GoPlay Test

Third test app: the parent first-setup journey in English (Arabic paused). Every launch starts again from the splash, logged out.
Splash → Language → Onboarding → Welcome → Create account → PIN → 1 Add child → 2 Screen time → 3 Reward Shop (screen only) → 4 Connect → Connected → Home.

Child phone (same app): Welcome → I'm a Child → scan the QR or type the code → Hi → protection permissions (C-02) → All set → child screen.
A connected child phone opens straight on its own screen (or on C-02 if a permission is off). Reset unlinks the phone and goes back to Welcome.

Log in: Welcome → Log In → where the parent stopped (PIN / Add child / Rules / Connect / Home). "Continue with Google" is a button only for now.
Forgot password: Log In → Forgot Password? → Check your email → the email button opens the app on "Create a new password" → Password changed → Log In.
The email is sent by the backend through Gmail: put SMTP_USER and SMTP_PASS (a Gmail App Password) in goplay-backend/.env. Without them the link is printed in the server log.
Child Mode: Connect → This phone → Start Child Mode → the child's hub. The lock icon (or Android back) asks for the Parent PIN → Home. After that, the "Child Mode 🚀" button on the child's card on Home opens it again.

Phones and tablets, portrait and landscape. The status bar is hidden while the app is open.
Reward Shop: pick rewards, edit them, add your own (emoji + name + 10–5,000 points). Nothing is sent to the server yet.

## Run

```
flutter build apk --release --target-platform android-arm,android-arm64 --dart-define=API_URL=http://<laptop-ip>:5000/api/v1
```

Fake child connect (from the laptop, with the code shown on P-11):

```
curl -X POST http://localhost:5000/api/v1/child/connect -H "Content-Type: application/json" -d '{"code":"<code>","model":"Fake child phone","androidVersion":"14"}'
```

## Test accounts (local test data only)

Arabic run:
```
tablet.test.1796568910@goplay.local 01596568910
```
English run:
```
email=tablet.test.en.1796569474@goplay.local
phone=01010260970
password=Testv0otj69
pin=2580
```
Youssef run (English, 4 steps):
```
name=Youssef Hebish
email=youssef.test.1796570732@goplay.local
phone=01110189810
password=Testyssurs9
pin=2580
child=Ali
```

Tablet run (portrait, 4 steps, custom reward):
```
name=Youssef Hebish
email=youssef.test.1796573983@goplay.local
phone=01000687720
password=Resetf8qqn07
pin=2580
child=Ali
```
