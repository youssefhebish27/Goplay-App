# Database design

GoPlay uses **PostgreSQL** (hosted on [Neon](https://neon.tech)) through **Prisma 7**.
The single source of truth is [`backend/prisma/schema.prisma`](../backend/prisma/schema.prisma); every change goes through a migration in [`backend/prisma/migrations`](../backend/prisma/migrations).

- All ids are UUIDs.
- Deleting a parent deletes everything that belongs to them (`onDelete: Cascade`).
- Times are stored in UTC; "today" and schedule times use **Cairo time**.

## Entity relationship diagram

```mermaid
erDiagram
    Parent ||--o{ Child : "has"
    Parent ||--o{ RefreshToken : "logs in with"
    Parent ||--o{ PasswordResetToken : "resets with"
    Parent ||--o{ PushToken : "gets pushes on"
    Parent ||--o{ Reward : "offers"
    Parent ||--o{ Notification : "receives"

    Child ||--o{ ChildDevice : "uses"
    Child ||--o{ PairingCode : "connects with"
    Child ||--o| ScreenRule : "has limits"
    Child ||--o{ Schedule : "has"
    Child ||--o| ManualLock : "can be locked by"
    Child ||--o{ BonusTime : "gets extra time"
    Child ||--o{ UsageDay : "uses time on"

    ChildDevice ||--o{ DeviceEvent : "reports"
    Schedule ||--o{ SchedulePause : "can be paused on"

    Parent {
        uuid id PK
        string name
        string email UK
        string phone
        string passwordHash "null for Google-only accounts"
        string googleId UK
        string pinHash "Parent PIN"
        enum language "EN | AR"
        string kidsCallMe "what the kids call the parent"
        json notificationPrefs
    }
    Child {
        uuid id PK
        uuid parentId FK
        string name
        enum ageGroup "A6_7 .. A12_13"
        list interests "Category keys"
        string character "the hero, k1..k6"
        int pointsBalance
    }
    ChildDevice {
        uuid id PK
        uuid childId FK
        string model
        bool protectionOk
        list missingPermissions
        int ackedPolicyVersion
        datetime lastSeenAt
        datetime revokedAt "set when the parent disconnects it"
    }
    ScreenRule {
        uuid childId PK, FK
        int schoolDayLimitMin
        int weekendLimitMin
        datetime openUntil "opened by the parent during a schedule"
        int policyVersion "+1 on every change"
    }
    Schedule {
        uuid id PK
        uuid childId FK
        string name
        list days "SUN..SAT"
        string start "21:00"
        string end "07:00"
        bool enabled
    }
    ManualLock {
        uuid childId PK, FK
        datetime lockedUntil "null = until unlocked"
    }
    UsageDay {
        uuid id PK
        uuid childId FK
        date date
        int usedMin
        int earnedMin
        json apps "top 10 apps"
    }
    Reward {
        uuid id PK
        uuid parentId FK
        string title
        string emoji
        int points
        bool hidden
    }
    Notification {
        uuid id PK
        uuid parentId FK
        string type
        json data
        datetime readAt
        datetime deletedAt
    }
```

## Tables

### Accounts

| Table | What it stores |
|---|---|
| **Parent** | The parent's account: name, email, optional phone, password hash (empty for Google-only accounts), Google id, Parent PIN hash, language, what the kids call them, notification settings. |
| **RefreshToken** | Hashed tokens for longer logins. **Reserved for Part 2**: today a login uses one signed token (JWT) that lasts 7 days. |
| **PasswordResetToken** | Hashed one-time tokens for the reset-password email (15 minutes). |
| **PushToken** | The parent phone's push-notification token. It is saved now; sending pushes comes in Part 2. |

### Children and their phones

| Table | What it stores |
|---|---|
| **Child** | A child of a parent: name, age group, interests, hero, points. |
| **PairingCode** | A 6-digit code (also shown as a QR) that connects a child's phone. Valid for 5 minutes, used once. |
| **ChildDevice** | A connected child phone: model, Android version, whether protection is on, which permissions are missing, the last policy version it received, when it was last seen. |
| **DeviceEvent** | Things the phone reports: clock changed, heartbeat gap, permission lost, force stop, wrong PIN. **Reserved for Part 2.** |

### Screen-time rules

| Table | What it stores |
|---|---|
| **ScreenRule** | One row per child: daily limit for school days and weekends, mission settings, `openUntil` (the parent opened the phone during Bedtime until this time), and `policyVersion`, which goes up by one on every change so the phone knows to update. |
| **Schedule** | Quiet times such as Bedtime: name, days, start and end (can cross midnight). |
| **SchedulePause** | "Skip this schedule today" for one date. **Reserved for Part 2**: the app has no screen for it yet. |
| **ManualLock** | The parent's **Lock now**: until a time, or until the parent unlocks. |
| **BonusTime** | Extra minutes the parent gives for one day. |
| **UsageDay** | Minutes used per child per day, and the 10 apps used most. |
| **AppInfo** | App names and small icons, shared by all children (keyed by package name). |

### Rewards and notifications

| Table | What it stores |
|---|---|
| **Reward** | The parent's Reward Shop: title, emoji, price in points. |
| **Notification** | The parent's notifications (protection off, phone connected, …). Swiped-away ones stay 7 days in "Recently deleted". |
| **Category** | The interests a child can pick (drawing, building, cleaning, …) in English and Arabic. |

## Working with the database

```bash
cd backend
npm run db:migrate      # create a new migration after editing schema.prisma (development)
npm run db:deploy       # apply migrations (production / a fresh database)
npm run db:categories   # fill the Category table
npm run db:seed         # add a test account (test data only)
npm run db:studio       # open Prisma Studio to browse the data
```
