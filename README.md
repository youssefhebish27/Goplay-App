# goplay-backend

The GoPlay server (Node.js, Express 5, PostgreSQL on Neon, Prisma 7), plus the Android test apps that talk to it.

## Run it

```
npm install
npm run dev        # the server, restarts when a file changes
npm run demo       # the server + checks the database + prints the laptop address for the phones
```

- API docs (Swagger): http://localhost:5000 (opens `/docs`)
- `.env` needs `DATABASE_URL` and `JWT_SECRET`. For the password reset email, also `SMTP_USER` and `SMTP_PASS` (a Gmail app password). For Google log in, also `GOOGLE_CLIENT_ID` (the app's OAuth client id from Google Cloud; comma-separated if more than one).
- Test account: `npm run db:seed` (see `prisma/seed.js`, test values only).
- Demo day steps: [DEMO.md](DEMO.md)

## Folders

| Folder | What it is |
|---|---|
| `src/modules/auth` | Create account, log in (email or Google), new token, forgot / reset password (with the email) |
| `src/modules/parents` | The logged-in parent's own account: profile, notification settings, Parent PIN, first setup step, delete account |
| `src/modules/children` | The parent's children: add, list, edit, delete |
| `src/modules/categories` | The interests a child can pick |
| `src/modules/rewards` | The parent's Reward Shop |
| `src/modules/notifications` | The parent's notifications |
| `src/modules/push-tokens` | The parent phone's push token |
| `src/modules/android-integration` | **The APIs the phones call** for pairing and locking: `pairing` (6-digit code / QR), `devices` (the child's phone), `rules` (daily limits), `screen-time` (lock now / unlock, the phone's policy) |
| `src/lib` | Prisma client, email sender, phone discovery (UDP 5001) |
| `src/middleware` | Login check (`auth`), validation, rate limits, errors |
| `prisma` | Database schema, migrations, seed |
| `scripts/demo.js` | `npm run demo` |
| `goplay-modules` | **The Android apps** (Flutter), not server code: `goplay-lock` (the lock plugin + its test app), `goplay-pairing-child` (the child's phone), `goplay-pairing-parent` (the parent's phone). They call the APIs in `src/modules/android-integration`. See [goplay-modules/README.md](goplay-modules/README.md). |

## Rules every endpoint follows

- Parent endpoints need `Authorization: Bearer <token>` from log in. The parent always comes from the token, never from the body: a parent only sees and changes their own data.
- The child's phone uses its own device token (from `POST /child/connect`).
- Answers are `{ "data": … }`; errors are `{ "error": { "code", "message" } }`.

## Who built what

- Backend A (Youssef Hebish): auth, Parent PIN and setup, children rules, pairing, devices, screen time and lock, the Android apps.
- Backend B (Mennatullah Elsayed): parents and children modules, categories, rewards, notifications, push tokens.
