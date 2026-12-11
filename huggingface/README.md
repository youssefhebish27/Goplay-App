---
title: GoPlay API
emoji: 🎮
colorFrom: blue
colorTo: purple
sdk: docker
app_port: 7860
pinned: false
short_description: The GoPlay parental-control server (graduation project)
---

# GoPlay API

The server behind the GoPlay app (Node.js, Express 5, Prisma 7, PostgreSQL on Neon).

- Health: `/api/v1/health`
- API docs: `/docs`

Secrets (database, JWT, Google, Brevo) are set in this Space's Settings, never in the code.
