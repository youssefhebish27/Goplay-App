<div align="center">

<img src="mobile/assets/logo.png" alt="GoPlay logo" width="180" />

# GoPlay

### A smart parental-control system for children's phones

**Pause the Screen. Start the Adventure.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](mobile)
[![Kotlin](https://img.shields.io/badge/Kotlin-lock%20module-7F52FF?logo=kotlin&logoColor=white)](mobile/packages/goplay_lock)
[![Node.js](https://img.shields.io/badge/Node.js-24-339933?logo=nodedotjs&logoColor=white)](backend)
[![Express](https://img.shields.io/badge/Express-5-000000?logo=express&logoColor=white)](backend)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Neon-4169E1?logo=postgresql&logoColor=white)](docs/database.md)
[![Prisma](https://img.shields.io/badge/Prisma-7-2D3748?logo=prisma&logoColor=white)](backend/prisma/schema.prisma)
[![Render](https://img.shields.io/badge/API-live%20on%20Render-46E3B7?logo=render&logoColor=black)](https://goplay-api-oheh.onrender.com/docs)

[About](#-about) · [Features](#-features) · [How it works](#-how-it-works) · [Tech stack](#-tech-stack) · [Repository](#-repository-structure) · [Getting started](#-getting-started) · [API](#-api) · [Team](#-team)

</div>

---

## 📖 About

Children today spend many hours a day on phones, and many parents find it hard to set healthy limits and keep them. Most parental-control apps only **block**: they take time away from the child but give nothing back, and they rarely support Arabic.

**GoPlay** keeps the limit and lets the child earn more time. It is **one Flutter app** with a **parent side** and a **child side**:

- The parent sets a **daily limit** and **schedules** (Bedtime, School …), and can **lock the child's Android phone at any moment**.
- When the phone is locked, a **full-screen lock** covers it. Only calls, emergency calls and GoPlay stay open, even without internet.
- The child picks a **hero** that talks to them, sees how much time is left, and (in Part 2) earns extra time by doing **real-world missions** checked by the team's own **AI model**.

<div align="center">
  <img src="docs/images/heroes.png" alt="The six GoPlay heroes" width="720" />
  <br/>
  <sub>The six heroes a child can pick</sub>
</div>

> GoPlay is the graduation project of the Computer Science Department, **Misr Higher Institute for Engineering and Technology (M.E.T)**, 2026 – 2027.
> **Part 1** (this defense) builds the complete locking system. **Part 2** adds missions, the AI and points.

---

## ✨ Features

### 👨‍👩‍👧 Parent

| Feature | Status |
|---|:---:|
| Create an account with email or **Google**, log in, forgot / reset password by email | ✅ |
| **Parent PIN** to leave Child Mode or disconnect a phone (with "Forgot PIN") | ✅ |
| Add children, each with their own hero | ✅ |
| **Daily limit** (school days / weekends) and **schedules** such as Bedtime | ✅ |
| **Lock now** (30 min, 1 hour, until I unlock) and **Add time** for today | ✅ |
| **Unlock during Bedtime** for 15, 30 or 60 minutes, or until it ends; then the schedule locks the phone again by itself | ✅ |
| Connect the child's phone with a **QR code or a 6-digit code** | ✅ |
| Live **screen time**: today, the week chart, the apps used most | ✅ |
| **Notifications** when protection is turned off, a phone connects, and more | ✅ |
| **Child Mode**: hand the parent's own phone to the child (a PIN is needed to leave) | ✅ |
| **Reward Shop** the parent fills with real rewards | ✅ |
| Missions, photo review and points | 🔜 Part 2 |

### 🧒 Child

| Feature | Status |
|---|:---:|
| A home page with the hero, a **time-left ring**, today's quiet times and the Reward Shop | ✅ |
| Full-screen **lock screen** with the child's hero, a call button and the reason for the lock | ✅ |
| Keeps working **offline**: the phone counts the time and locks by itself | ✅ |
| **Anti-uninstall** and a warning to the parent when a permission is turned off | ✅ |
| Earn extra time with **missions** (live photo + a "secret item", checked by **YOLO**) | 🔜 Part 2 |
| Spend **stars** in the Reward Shop | 🔜 Part 2 |

---

## 🧭 How it works

```mermaid
flowchart LR
    subgraph Parent["📱 Parent's phone"]
        PA["GoPlay app<br/>(parent side)"]
    end

    subgraph Cloud["☁️ Cloud"]
        API["GoPlay API<br/>Node.js · Express 5<br/>(Render)"]
        DB[("PostgreSQL<br/>(Neon)")]
        MAIL["Brevo<br/>(emails)"]
    end

    subgraph Child["📱 Child's phone"]
        CA["GoPlay app<br/>(child side)"]
        LOCK["goplay_lock<br/>Kotlin module"]
    end

    PA -- "REST + live events (SSE)" --> API
    CA -- "policy · usage · protection" --> API
    API --> DB
    API --> MAIL
    CA <--> LOCK
    LOCK -- "full-screen lock<br/>works offline" --> LOCK
```

1. The parent creates a child and shows a **QR code**. The child's phone scans it and gets its own **device token**.
2. The child's phone turns on the required Android permissions (Accessibility, Usage access, Display over other apps).
3. Every change the parent makes (limit, schedule, Lock now) raises the child's **policy version**. The phone gets it in about a second over a live connection (Server-Sent Events) while the server is awake, and checks again every 10 seconds.
4. The **Kotlin lock module** counts the time on the phone itself and shows the lock screen when the time is up, during a schedule, or when the parent locks it, **with or without internet**.
5. The phone sends its usage and protection state back, so the parent sees live screen time and gets warned if protection is turned off.

> **Free hosting:** Render's free server sleeps after 15 minutes without requests, and the next request waits about 50 seconds. The phone still locks by itself in the meantime.

---

## 🛠 Tech stack

| Layer | Technology |
|---|---|
| **Mobile app** | Flutter (Dart), Material 3, Google Sign-In, `mobile_scanner` (QR) |
| **Lock module** | Kotlin: Accessibility service, foreground service, overlay lock screen (`mobile/packages/goplay_lock`) |
| **Backend** | Node.js 24, Express 5, Zod 4 validation, JWT, bcrypt, Swagger (OpenAPI) |
| **Database** | PostgreSQL on **Neon**, Prisma 7 ORM with migrations |
| **Live updates** | Server-Sent Events (`/api/v1/live`) |
| **Email** | Brevo API (password reset) |
| **Hosting** | Render (API), Neon (database) |
| **Part 2** | Python FastAPI + YOLO (photo check), Gemini (missions) |

---

## 📂 Repository structure

```text
GoPlay/
├── backend/                  # The REST API (Node.js + Express + Prisma)
│   ├── prisma/               #   Database schema, migrations, seed data
│   ├── scripts/              #   Helper scripts (local demo)
│   └── src/
│       ├── app.js            #   Express app: middleware, routes, Swagger
│       ├── server.js         #   Starts the HTTP server
│       ├── config/           #   Swagger and app config
│       ├── lib/              #   Prisma client, email, live events, phone discovery
│       ├── middleware/       #   Auth, validation, rate limits, errors
│       ├── modules/          #   One folder per feature (routes · controller · service · schema)
│       └── utils/            #   Small shared helpers
├── mobile/                   # The Flutter app (parent side + child side)
│   ├── android/              #   Android project (app id, manifest, Kotlin glue)
│   ├── assets/               #   Logo, heroes, icons, fonts
│   ├── lib/
│   │   ├── main.dart         #   App start, theme, language
│   │   ├── api.dart          #   Every call to the backend
│   │   └── screens/          #   One file per screen or flow
│   ├── packages/goplay_lock/ #   The Kotlin lock module (Flutter plugin)
│   └── test/                 #   Widget and logic tests
└── docs/                     # Database design, API reference, images
```

Every backend feature lives in **one folder** with the same four files:

| File | Job |
|---|---|
| `*.routes.js` | The URLs, who can call them, and their Swagger docs |
| `*.schema.js` | What the request must look like (Zod) |
| `*.controller.js` | Reads the request, calls the service, sends the answer |
| `*.service.js` | The real work and the database queries |

---

## 🚀 Getting started

### Requirements

- Node.js **20+** (24 recommended) and npm
- Flutter **3.x** with the Android SDK
- A PostgreSQL database (a free [Neon](https://neon.tech) project works)

### 1. Backend

```bash
cd backend
npm install                      # also generates the Prisma client
cp .env.example .env             # then fill in the values (see the table below)
npx prisma migrate deploy        # create the tables
npm run db:categories            # the interests a child can pick
npm run dev                      # http://localhost:5000  →  API docs at /docs
```

### 2. Mobile app

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_URL=http://<your-laptop-ip>:5000/api/v1
```

Build an APK for real phones:

```bash
flutter build apk --release --target-platform android-arm,android-arm64 \
  --dart-define=API_URL=https://goplay-api-oheh.onrender.com/api/v1
```

More details: [backend/README.md](backend/README.md) · [mobile/README.md](mobile/README.md)

### Environment variables (`backend/.env`)

| Name | Required | What it is |
|---|:---:|---|
| `DATABASE_URL` | ✅ | PostgreSQL connection string (pooled), used by the server |
| `DIRECT_URL` | ✅ | The direct connection string, used by Prisma migrations |
| `JWT_SECRET` | ✅ | A long random string that signs the tokens |
| `PORT` | | Port to listen on (default `5000`) |
| `PUBLIC_URL` | | The server's public address, used in emails and app links |
| `GOOGLE_CLIENT_ID` | | Google OAuth client id(s), comma-separated, for "Continue with Google" |
| `BREVO_API_KEY`, `MAIL_FROM` | | Send the password-reset email through Brevo |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` | | Or send it through SMTP (e.g. a Gmail app password) |
| `APP_PACKAGE`, `APP_SHA256` | | Android app links (`/.well-known/assetlinks.json`) |

> Never commit `.env` files. They are already in `.gitignore`.

---

## 🔌 API

- **Live docs (Swagger):** <https://goplay-api-oheh.onrender.com/docs>
- **Reference:** [docs/api.md](docs/api.md)
- **Base URL:** `/api/v1`

| Group | Examples |
|---|---|
| Auth | `POST /auth/register` · `POST /auth/login` · `POST /auth/google-auth` · `POST /auth/forgot-password` |
| Parent | `GET /parents/:id` · `PATCH /parents/:id/pin` · `POST /parents/:id/password` · `DELETE /parents/:id` |
| Children | `GET /children` · `POST /children` · `PUT /children/:id/rules` · `POST /children/:id/lock` · `POST /children/:id/open` |
| Child phone | `POST /child/connect` · `GET /child/policy` · `POST /child/usage` · `GET /child/rewards` |
| Live | `GET /live` (Server-Sent Events for the parent and the child's phone) |

**Conventions:** answers are `{ "data": … }`, errors are `{ "error": { "code", "message" } }`. A parent only ever sees their own data: the parent always comes from the token, never from the request body.

---

## 🗄 Database

18 tables in PostgreSQL, managed with Prisma migrations. The full diagram and every table are in **[docs/database.md](docs/database.md)**.

```mermaid
erDiagram
    Parent ||--o{ Child : has
    Parent ||--o{ Reward : offers
    Parent ||--o{ Notification : gets
    Child ||--o{ ChildDevice : "uses"
    Child ||--o| ScreenRule : "has limits"
    Child ||--o{ Schedule : "has"
    Child ||--o| ManualLock : "can be locked"
    Child ||--o{ UsageDay : "uses time"
```

---

## 🗺 Roadmap

- [x] Accounts, Parent PIN, Google sign-in, password reset
- [x] Children, daily limits, schedules, Lock now, Add time
- [x] Pairing with QR, the Kotlin lock module, offline locking
- [x] Live screen time, notifications, Child Mode, Reward Shop (view)
- [ ] Missions with a live photo and a secret item
- [ ] YOLO photo check and parent review
- [ ] Points and buying rewards
- [x] Full Arabic interface

---

## 👥 Team

| Name | Role |
|---|---|
| **Ali Mohamed Ali Abotaleb** | AI |
| **Youssef Mohamed Awad Hebish** | Backend |
| **Mennatullah Elsayed Hussien Mohamed Omar** | Backend |
| **Norhan Nader Gomaa Abdelnaby Elwan** | Mobile application |
| **Hager Mahsoub Mohamed Mahsoub** | UI/UX |

**Supervised by:** Dr. Samah Adel · **Teaching Assistant:** Haneen Diaa

<div align="center">
<sub>Computer Science Department · Misr Higher Institute for Engineering and Technology (M.E.T) · 2026 – 2027</sub>
<br/>
<sub>© 2026 GoPlay team. Built for academic use; all rights reserved.</sub>
</div>
