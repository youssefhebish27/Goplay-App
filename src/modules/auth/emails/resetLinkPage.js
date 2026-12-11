// Description: The small web page behind the email button (GET /auth/reset-link?token=…).
// Mail apps don't open app links (goplay://…) by themselves, so the button opens this page in the phone's
// browser, and the page opens GoPlay straight on P-05 "Create a new password".
// Android: an intent:// link (opens the app, or shows a note when it is not installed).

import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const LOGO = `data:image/png;base64,${readFileSync(
  fileURLToPath(new URL("../../../assets/email/logo.png", import.meta.url)),
).toString("base64")}`;

const PACKAGE = () => process.env.APP_PACKAGE || "com.goplay.goplay_test";

/**
 * @param {string} token — only letters, digits, - and _ are kept
 * @param {"ok"|"used"|"expired"} state — used / expired: the page says so and doesn't open the app
 */
export const resetLinkPage = (token, state = "ok") => {
  const t = String(token || "").replace(/[^A-Za-z0-9_-]/g, "");
  const app = `goplay://reset?token=${t}`;
  const intent = `intent://reset?token=${t}#Intent;scheme=goplay;package=${PACKAGE()};end`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Open GoPlay</title>
<style>
  body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#EEF4FB;
       font-family:'Nunito','Segoe UI',Roboto,Arial,sans-serif;color:#0B1B3F}
  .card{background:#fff;border-radius:28px;box-shadow:0 6px 24px rgba(11,27,63,.08);padding:30px 26px;margin:20px;
        max-width:420px;text-align:center}
  img{width:150px;height:auto}
  h1{font-size:23px;margin:18px 0 8px}
  p{color:#5B6B82;line-height:1.55;margin:0 0 22px}
  a.btn{display:block;background:#1E88E5;color:#fff;text-decoration:none;font-weight:800;font-size:18px;
        padding:16px;border-radius:16px;box-shadow:0 6px 0 #1565C0}
  small{display:block;color:#8A97AB;margin-top:18px;line-height:1.5}
</style>
</head>
<body>
<div class="card">
  <img src="${LOGO}" alt="GoPlay">
${
    state === "ok"
      ? `<h1>Opening GoPlay…</h1>
  <p>GoPlay opens by itself to set your new password. If it doesn't, tap the button.</p>
  <a class="btn" id="open" href="${intent}">Open GoPlay</a>
  <small>Open this email on the phone that has GoPlay installed.<br>The link works for 15 minutes, one time only.</small>`
      : state === "used"
        ? `<h1>This link was already used</h1>
  <p>Your password was changed with it. Open GoPlay and log in with your new password.</p>
  <a class="btn" href="${intent.replace(`reset?token=${t}`, "open")}">Open GoPlay</a>
  <small>Forgot it again? Tap "Forgot password?" in GoPlay to get a new link.</small>`
        : `<h1>This link has expired</h1>
  <p>Reset links work for 15 minutes. Open GoPlay and tap "Forgot password?" to get a new one.</p>
  <a class="btn" href="${intent.replace(`reset?token=${t}`, "open")}">Open GoPlay</a>`
  }
</div>
${
    state === "ok"
      ? `<script>
  // Android browsers understand intent://, other browsers get the plain app link. Open the app at once.
  if (!/Android/i.test(navigator.userAgent)) document.getElementById('open').href = ${JSON.stringify(app)};
  location.href = document.getElementById('open').href;
</script>`
      : ""
  }
</body>
</html>`;
};
