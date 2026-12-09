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

/** @param {string} token — only letters, digits, - and _ are kept */
export const resetLinkPage = (token) => {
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
  <h1>Set your new password</h1>
  <p>Tap the button to open GoPlay on this phone and choose a new password.</p>
  <a class="btn" id="open" href="${intent}">Open GoPlay</a>
  <small>Nothing happens? Open this email on the phone that has GoPlay installed.<br>The link works for 15 minutes, one time only.</small>
</div>
<script>
  // Android browsers understand intent://, other browsers get the plain app link
  if (!/Android/i.test(navigator.userAgent)) document.getElementById('open').href = ${JSON.stringify(app)};
  setTimeout(function () { location.href = document.getElementById('open').href; }, 300);
</script>
</body>
</html>`;
};
