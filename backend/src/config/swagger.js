import swaggerJSDoc from "swagger-jsdoc";

const description = `
The GoPlay server. One parent app and one child phone talk to it.

**How to try it**
1. **Auth → Log in** (or **Create account**) and copy the \`token\` from the answer.
2. Press **Authorize** (top right), paste the token and press **Authorize** again.
3. Now every lock icon 🔒 works for that parent. For **Parents**, use your own id (\`data.user.id\` from log in).

**The usual order:** Log in → Parents (Parent PIN) → Children (add a child) → Rules (daily limits)
→ Pairing (6-digit code, the child phone joins) → Screen time (lock / unlock).

Every answer is \`{ "data": … }\`. Every error is \`{ "error": { "code", "message" } }\`.
`;

const id = { type: "string", example: "cmj2k1x0p0001abcd1234efgh" };

const options = {
  definition: {
    openapi: "3.0.0",
    info: { title: "GoPlay API", version: "1.0.0", description },
    // "/" = the same address the page was opened from, so it works on any Wi-Fi or hotspot.
    servers: [{ url: "/", description: "This server" }],
    tags: [
      { name: "Health", description: "Is the server and the database up?" },
      { name: "Auth", description: "Create an account, log in and reset a forgotten password." },
      { name: "Parents", description: "The logged-in parent's own account: profile, notification settings, first setup, the Parent PIN and deleting the account." },
      { name: "Children", description: "The parent's children." },
      { name: "Rules", description: "How many minutes a child may use the phone each day." },
      { name: "Pairing", description: "Connect a child's phone with a 6-digit code or QR." },
      { name: "Devices", description: "The child's connected phone, seen by the parent." },
      { name: "Screen time", description: "Lock the child's phone now, unlock it, and see its state." },
      { name: "Schedules", description: "Quiet times (Bedtime, School…): the phone is locked between start and end on the chosen days." },
      { name: "Child phone", description: "Called by the child's phone itself (device token, not the parent token)." },
      { name: "Categories", description: "The interests a child can pick (building, drawing…). Anyone can read them." },
      { name: "Rewards", description: "The parent's Reward Shop: what the child can buy with points." },
      { name: "Notifications", description: "The parent's notifications (reviews, rewards, locks…)." },
      { name: "PushTokens", description: "The parent phone's push token, so the server can send notifications." },
      { name: "Live", description: "One open connection per phone: changes arrive without asking again." },
    ],
    components: {
      securitySchemes: { bearerAuth: { type: "http", scheme: "bearer", bearerFormat: "JWT" } },
      schemas: {
        Error: {
          type: "object",
          properties: {
            error: {
              type: "object",
              properties: {
                code: { type: "string", example: "VALIDATION_ERROR" },
                message: { type: "string", example: "Something is wrong in the data you sent" },
              },
            },
          },
        },
        Child: {
          type: "object",
          properties: {
            id,
            name: { type: "string", example: "Adam" },
            ageGroup: { type: "string", example: "A8_9", description: "A6_7, A8_9, A10_11 or A12_13" },
            character: { type: "string", example: "k1_boy_yellow" },
            interests: { type: "array", items: { type: "string" }, example: ["building", "drawing"] },
          },
        },
        Device: {
          type: "object",
          properties: {
            id,
            model: { type: "string", example: "Samsung SM-T585" },
            androidVersion: { type: "string", example: "8.1.0" },
            protectionOk: { type: "boolean", example: true, description: "All the phone's permissions are on" },
            missingPermissions: { type: "array", items: { type: "string" }, example: [] },
            ackedPolicyVersion: { type: "integer", example: 3, description: "The last rules version the phone took" },
            lastSeenAt: { type: "string", format: "date-time" },
            pairedAt: { type: "string", format: "date-time" },
          },
        },
        Rules: {
          type: "object",
          properties: {
            schoolDayLimitMin: { type: "integer", example: 180 },
            weekendLimitMin: { type: "integer", example: 240 },
            policyVersion: { type: "integer", example: 3, description: "Goes up by 1 on every change, so the phone knows to update." },
          },
        },
        Parent: {
          type: "object",
          properties: {
            id,
            name: { type: "string", example: "Youssef Hebish" },
            email: { type: "string", example: "youssef@example.com" },
            phone: { type: "string", example: "01012345678" },
            kidsCallMe: { type: "string", example: "Dad" },
            language: { type: "string", example: "EN" },
            googleId: { type: "string", nullable: true },
            notificationPrefs: {
              type: "object",
              example: { reviews: true, rewards: true, locks: true, dailySummary: true },
            },
            children: { type: "array", items: { $ref: "#/components/schemas/Child" } },
            hasPin: { type: "boolean", example: true },
            setup: {
              type: "object",
              description: "Where the first setup stopped, so the app can continue from there.",
              properties: {
                step: { type: "string", enum: ["PIN", "CHILD", "RULES", "CONNECT", "DONE"], example: "CONNECT" },
                childId: { type: "string", nullable: true },
              },
            },
          },
        },
      },
    },
  },
  apis: ["./src/app.js", "./src/modules/**/*.js"],
};

export const swaggerSpec = swaggerJSDoc(options);
