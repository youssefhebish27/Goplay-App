# API reference

The GoPlay REST API. **71 endpoints**, the same list as the Swagger comments in the code.

- **Live, interactive docs:** <https://goplay-api-oheh.onrender.com/docs> (or `http://localhost:5000/docs` locally)
- **Base URL:** `https://goplay-api-oheh.onrender.com/api/v1`

## Conventions

| | |
|---|---|
| **Auth** | 🔒 = send `Authorization: Bearer <token>`. Parent endpoints take the parent's token from log in. `/child/*` endpoints take the child phone's **device token** from `POST /child/connect`. |
| **Success** | `{ "data": … }` |
| **Error** | `{ "error": { "code": "WRONG_PASSWORD", "message": "…" } }` with the right HTTP status |
| **Ownership** | A parent only sees and changes their own data. The parent always comes from the token, never from the body. |
| **Validation** | Every body, query and path is checked with Zod. A bad request answers `400 VALIDATION_ERROR`. |
| **Live updates** | `GET /live` keeps a Server-Sent Events stream open (`hello`, `changed`, `policy`, `notification`). |
| **Rate limits** | A general limit on every request, and stricter ones on log in, forgot password and connecting a child phone. |

## Endpoints

### Health

Is the server and the database up?

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/health` |  | Is the server up? |

### Auth

Create an account, log in and reset a forgotten password.

| Method | Path | | What it does |
|---|---|:---:|---|
| `POST` | `/auth/register` |  | Create a parent account |
| `POST` | `/auth/login` |  | Log in with email and password |
| `POST` | `/auth/google-auth` |  | Log in with Google |
| `POST` | `/auth/refresh-token` | 🔒 | Get a new token |
| `POST` | `/auth/forgot-password` |  | Send a password reset email (always `202`, with or without an account) |
| `POST` | `/auth/reset-check` |  | Check a reset link before showing the new password page |
| `POST` | `/auth/reset-password` |  | Save the new password |
| `GET` | `/auth/reset-link` |  | The page the email button opens |

### Parents

The logged-in parent's own account: profile, notification settings, first setup, the Parent PIN and deleting the account.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/parents/{id}` | 🔒 | The logged-in parent |
| `PATCH` | `/parents/{id}` | 🔒 | Change the name, phone, language, what the kids call the parent, or the notification settings |
| `DELETE` | `/parents/{id}` | 🔒 | Delete the account |
| `PATCH` | `/parents/{id}/pin` | 🔒 | Create or change the 4-digit Parent PIN |
| `POST` | `/parents/{id}/pin/verify` | 🔒 | Check the Parent PIN |
| `POST` | `/parents/{id}/pin/reset` | 🔒 | Forgot PIN - set a new PIN with the account password (or Google) |
| `PATCH` | `/parents/{id}/password` | 🔒 | Change the password |
| `POST` | `/parents/{id}/password` | 🔒 | Add a password (an account made with Google) |

### Children

The parent's children.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/children` | 🔒 | List the parent's children |
| `POST` | `/children` | 🔒 | Add a child |
| `GET` | `/children/{id}` | 🔒 | Get one child |
| `PATCH` | `/children/{id}` | 🔒 | Edit a child |
| `DELETE` | `/children/{id}` | 🔒 | Delete a child |

### Rules

How many minutes a child may use the phone each day.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/children/{id}/rules` | 🔒 | The child's daily limits |
| `PUT` | `/children/{id}/rules` | 🔒 | Save the child's daily limits |

### Pairing

Connect a child's phone with a 6-digit code or QR.

| Method | Path | | What it does |
|---|---|:---:|---|
| `POST` | `/children/{id}/pairing-code` | 🔒 | Make a 6-digit code to connect the child's phone |
| `POST` | `/child/connect` |  | The child's phone joins with the code |

### Devices

The child's connected phone, seen by the parent.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/children/{id}/devices` | 🔒 | The child's connected phone |
| `DELETE` | `/devices/{id}` | 🔒 | Disconnect the child's phone |

### Screen time

Lock the child's phone now, unlock it, and see its state.

| Method | Path | | What it does |
|---|---|:---:|---|
| `POST` | `/children/{id}/lock` | 🔒 | Lock the child's phone now |
| `DELETE` | `/children/{id}/lock` | 🔒 | Unlock the child's phone |
| `POST` | `/children/{id}/open` | 🔒 | Open the child's phone during Bedtime or another schedule: 15, 30 or 60 minutes, or until it ends |
| `GET` | `/children/{id}/screen-time` | 🔒 | The child's screen time today |
| `POST` | `/children/{id}/bonus` | 🔒 | Add time for today |
| `POST` | `/child/usage-report` | 🔒 | The phone's own usage records (last days + top apps) |
| `GET` | `/children/{id}/usage` | 🔒 | Screen time for the last 7 days |
| `GET` | `/home` | 🔒 | Everything on the parent's Home screen in one request |

### Schedules

Quiet times (Bedtime, School…): the phone is locked between start and end on the chosen days.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/children/{id}/schedules` | 🔒 | The child's schedules |
| `POST` | `/children/{id}/schedules` | 🔒 | Add a schedule |
| `PATCH` | `/children/{id}/schedules/{scheduleId}` | 🔒 | Change a schedule (or turn it on / off) |
| `DELETE` | `/children/{id}/schedules/{scheduleId}` | 🔒 | Remove a schedule |

### Child phone

Called by the child's phone itself (device token, not the parent token).

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/child/policy` | 🔒 | The child's phone gets its rules |
| `GET` | `/child/rewards` | 🔒 | The child's phone shows the Reward Shop |
| `POST` | `/child/usage` | 🔒 | The phone sends its minutes used |
| `POST` | `/child/protection` | 🔒 | The child's phone says which permissions are on |
| `PUT` | `/child/character` | 🔒 | The child picks their hero |
| `POST` | `/child/verify-pin` | 🔒 | Check the Parent PIN on the child's phone |
| `POST` | `/child/disconnect` | 🔒 | Disconnect this phone, with the Parent PIN |

### Categories

The interests a child can pick (building, drawing…). Anyone can read them.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/categories` |  | Get all categories |
| `POST` | `/categories` | 🔒 | Create a new category |
| `GET` | `/categories/{key}` |  | Get a category by key |
| `PATCH` | `/categories/{key}` | 🔒 | Update a category by key |
| `DELETE` | `/categories/{key}` | 🔒 | Delete a category by key |

### Rewards

The parent's Reward Shop: what the child can buy with points.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/rewards` | 🔒 | Get all rewards |
| `POST` | `/rewards` | 🔒 | Create a new reward |
| `PUT` | `/rewards` | 🔒 | Save the whole Reward Shop in one request |
| `GET` | `/rewards/{id}` | 🔒 | Get a reward by id |
| `PATCH` | `/rewards/{id}` | 🔒 | Update a reward by id |
| `DELETE` | `/rewards/{id}` | 🔒 | Delete a reward by id |

### Notifications

The parent's notifications (reviews, rewards, locks…).

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/notifications` | 🔒 | Get all notifications |
| `POST` | `/notifications` | 🔒 | Create a new notification |
| `PATCH` | `/notifications/{id}/read` | 🔒 | Mark a notification as read |
| `POST` | `/notifications/read-all` | 🔒 | Mark all as read |
| `DELETE` | `/notifications/deleted` | 🔒 | Empty "Recently deleted" (removes them for good) |
| `POST` | `/notifications/{id}/restore` | 🔒 | Bring a deleted notification back (within 7 days) |
| `GET` | `/notifications/{id}` | 🔒 | Get a notification by id |
| `PATCH` | `/notifications/{id}` | 🔒 | Update a notification by id |
| `DELETE` | `/notifications/{id}` | 🔒 | Delete a notification by id |

### PushTokens

The parent phone's push token, so the server can send notifications.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/push-tokens` | 🔒 | Get registered push tokens |
| `POST` | `/push-tokens` | 🔒 | Register or update a push token for a parent |
| `DELETE` | `/push-tokens/{token}` | 🔒 | Delete a push token |

### Live

One open connection per phone. The parent's app and the child's phone hear about a change without asking again.

| Method | Path | | What it does |
|---|---|:---:|---|
| `GET` | `/live` | 🔒 | Live updates (Server-Sent Events) |

