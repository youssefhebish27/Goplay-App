# GoPlay · Backend

The GoPlay REST API: **Node.js 24 · Express 5 · PostgreSQL (Neon) · Prisma 7 · Zod 4**.

It serves both sides of the app: the **parent** (accounts, children, rules, locks, notifications) and the **child's phone** (pairing, policy, usage, protection).

- Live docs: <https://goplay-api-oheh.onrender.com/docs>
- API reference: [../docs/api.md](../docs/api.md)
- Database design: [../docs/database.md](../docs/database.md)

## Run it locally

```bash
npm install                   # installs packages and generates the Prisma client
cp .env.example .env          # fill in DATABASE_URL, DIRECT_URL and JWT_SECRET at least
npm run db:deploy             # create the tables
npm run db:categories         # the interests a child can pick
npm run dev                   # http://localhost:5000 (restarts when a file changes)
```

Open <http://localhost:5000/docs> to try every endpoint from the browser.

## Scripts

| Command | What it does |
|---|---|
| `npm run dev` | Start the server and restart it when a file changes |
| `npm start` | Start the server (production) |
| `npm run demo` | Check the laptop, start the server and print the address the phones need on a local network |
| `npm run db:migrate` | Create a migration after editing `prisma/schema.prisma` |
| `npm run db:deploy` | Apply the migrations to the database |
| `npm run db:categories` | Fill the categories table |
| `npm run db:seed` | Add a test account (test data only) |
| `npm run db:studio` | Browse the data in Prisma Studio |

## Folder structure

```text
backend/
├── prisma/
│   ├── schema.prisma          # The database: 18 tables
│   ├── migrations/            # Every change to the database, in order
│   ├── seed.js                # A test account
│   └── seed-categories.js     # The interests a child can pick
├── scripts/demo.js            # npm run demo
├── prisma.config.ts           # Prisma settings (uses DIRECT_URL for migrations)
└── src/
    ├── server.js              # Starts the HTTP server
    ├── app.js                 # Middleware, routes, Swagger, the live stream
    ├── config/                # env.js (checks the environment), swagger.js
    ├── lib/
    │   ├── prisma.js          # The one database client
    │   ├── live.js            # Server-Sent Events hub (/api/v1/live)
    │   ├── mailer.js          # Emails (Brevo API or SMTP)
    │   ├── google.js          # Checks Google sign-in tokens
    │   └── discovery.js       # Lets phones find the server on a local Wi-Fi (UDP 5001)
    ├── middleware/            # auth (JWT), validate (Zod), rateLimit, error
    ├── utils/                 # AppError, password hashing, Cairo time helpers
    └── modules/
        ├── auth/              # Sign up, log in, Google, refresh, forgot / reset password
        ├── parents/           # Profile, Parent PIN, password, delete account
        ├── home/              # Everything on the parent's Home screen in one request
        ├── children/          # Add, list, edit, delete children
        ├── categories/        # Interests
        ├── rewards/           # The Reward Shop
        ├── notifications/     # The parent's notifications
        ├── push-tokens/       # The parent phone's push token
        └── android-integration/   # What the phones need
            ├── pairing/       #   6-digit code / QR, POST /child/connect
            ├── devices/       #   The child's phone, protection state
            ├── rules/         #   Daily limits
            ├── schedules/     #   Bedtime, School …
            └── screen-time/   #   Lock now, open during Bedtime, add time, policy, usage, rewards for the child
```

### One module = four files

```text
modules/children/
├── children.routes.js       # URLs + who can call them + Swagger docs
├── children.schema.js       # Zod: what the request must look like
├── children.controller.js   # Reads the request, calls the service, sends { data }
└── children.service.js      # The real work and the Prisma queries
```

To add a feature, copy this shape, then register the router in `src/app.js`.

## Rules every endpoint follows

- **Auth:** parent endpoints need the parent token (`auth("parent")`); the child's phone uses its device token (`auth("device")`). A password change or account deletion makes old tokens stop working.
- **Ownership:** the parent always comes from the token, never from the body, so a parent can only reach their own children.
- **Validation:** every request goes through `validate(schema)` first.
- **Answers:** `{ "data": … }`. **Errors:** `throw new AppError(status, "CODE", "message")`, which becomes `{ "error": { "code", "message" } }`.
- **Phone updates:** any change that affects a child's phone calls `policyChanged(childId)`, so the phone picks it up in about a second while the server is awake.
- **Privacy:** `POST /auth/forgot-password` gives the same answer for every email, so it never shows which emails have an account.

## Deployment

The API runs on **Render** (free web service) and the database on **Neon**.

| Render setting | Value |
|---|---|
| Root directory | `backend` |
| Build command | `npm ci && npx prisma migrate deploy && npm run db:categories` |
| Start command | `npm start` |
| Health check | `/api/v1/health` |

Every push to `main` deploys again by itself. Environment variables are set in the Render dashboard (see `.env.example`).
