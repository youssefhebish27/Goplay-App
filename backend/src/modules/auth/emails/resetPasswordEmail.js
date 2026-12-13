// Description: P-04m — the "Reset your GoPlay password" email (HTML + plain text).
// Built with tables and inline styles so it looks the same in Gmail, Outlook and phone mail apps.
// The logo: from our own server (GET /email/logo.png) once it is online on https (PUBLIC_URL), so nothing
// is attached. Before that (local testing) it is attached inline (cid:goplay-logo) so it still shows.

import { fileURLToPath } from "node:url";

const LOGO = fileURLToPath(new URL("../../../assets/email/logo.png", import.meta.url));

// -> The logo's web address, only when the server is public (Gmail can't load pictures from a home Wi-Fi)
const logoUrl = () => {
  const base = String(process.env.PUBLIC_URL || "").replace(/\/+$/, "");
  return base.startsWith("https://") ? `${base}/email/logo.png` : null;
};

const esc = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

const FONT = "'Nunito','Segoe UI',Roboto,Helvetica,Arial,sans-serif";
const NAVY = "#0B1B3F";
const GREY = "#6B7A90";
const BLUE = "#1E88E5";

/**
 * @param {{ name: string, email: string, link: string, minutes?: number }} p
 * @returns {{ subject: string, html: string, text: string, attachments?: object[] }}
 */
export const resetPasswordEmail = ({ name, email, link, minutes = 15 }) => {
  const first = esc(String(name || "").trim().split(/\s+/)[0] || "there");
  const url = esc(link);
  const subject = "Reset your GoPlay password";
  const src = logoUrl();
  const logo = `<img src="${src ? esc(src) : "cid:goplay-logo"}" width="150" alt="GoPlay" style="display:block;width:150px;max-width:150px;height:auto;border:0;">`;

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="supported-color-schemes" content="light">
<title>${subject}</title>
</head>
<body style="margin:0;padding:0;background:#EEF4FB;">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">Tap the button to choose a new password. The link works for ${minutes} minutes.</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="background:#EEF4FB;">
<tr><td align="center" style="padding:28px 14px;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:520px;table-layout:fixed;">

    <!-- card -->
    <tr><td style="background:#FFFFFF;border-radius:28px;overflow:hidden;box-shadow:0 6px 24px rgba(11,27,63,0.08);">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="table-layout:fixed;">

        <!-- colour band + logo -->
        <tr><td style="height:8px;line-height:8px;font-size:0;background:${BLUE};background-image:linear-gradient(90deg,#1E88E5,#2EC4B6,#FFC83D);">&nbsp;</td></tr>
        <tr><td align="center" style="padding:30px 24px 6px;background:#F5FAFF;">
          ${logo}
        </td></tr>
        <tr><td style="height:24px;line-height:24px;font-size:0;background:#F5FAFF;border-bottom:1px solid #E3ECF7;">&nbsp;</td></tr>

        <!-- message -->
        <tr><td style="padding:30px 32px 6px;font-family:${FONT};">
          <p style="margin:0 0 6px;font-size:15px;color:${GREY};">Hi ${first} 👋</p>
          <h1 style="margin:0 0 12px;font-size:25px;line-height:1.25;font-weight:900;color:${NAVY};">Let's set a new password</h1>
          <p style="margin:0;font-size:16px;line-height:1.6;color:#3A4A63;">
            Someone (we hope you!) asked to reset the password for your GoPlay account.
            Tap the button on the phone that has GoPlay to choose a new one.
          </p>
        </td></tr>

        <!-- button -->
        <tr><td align="center" style="padding:26px 32px 10px;">
          <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="max-width:360px;">
            <tr><td align="center" bgcolor="${BLUE}" style="border-radius:16px;background:${BLUE};background-image:linear-gradient(180deg,#2B95F0,#1E7FDB);box-shadow:0 6px 0 #1565C0;">
              <a href="${url}" target="_blank" style="display:block;padding:17px 22px;font-family:${FONT};font-size:18px;font-weight:800;color:#FFFFFF;text-decoration:none;border-radius:16px;">Set a new password &rarr;</a>
            </td></tr>
          </table>
        </td></tr>

        <!-- timer pill -->
        <tr><td align="center" style="padding:14px 32px 4px;">
          <table role="presentation" cellpadding="0" cellspacing="0" border="0">
            <tr><td style="background:#FFF4D6;border-radius:999px;padding:8px 16px;white-space:nowrap;font-family:${FONT};font-size:13.5px;font-weight:800;color:#8A5A00;">
              ⏱&nbsp; ${minutes} minutes &middot; one time only
            </td></tr>
          </table>
        </td></tr>

        <!-- safety note -->
        <tr><td style="padding:24px 32px 30px;">
          <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
            <tr><td style="background:#F1F8F4;border:1px solid #D5EEDF;border-radius:18px;padding:14px 16px;font-family:${FONT};">
              <p style="margin:0;font-size:14px;line-height:1.55;color:#24553A;">
                <b>🛡️ Didn't ask for this?</b><br>
                Just ignore this email — your password stays the same and your kids' rules keep working.
              </p>
            </td></tr>
          </table>
        </td></tr>

      </table>
    </td></tr>

    <!-- footer -->
    <tr><td align="center" style="padding:22px 20px 6px;font-family:${FONT};">
      <p style="margin:0 0 6px;font-size:13px;font-weight:800;color:${NAVY};">GoPlay &middot; Pause the Screen. Start the Adventure.</p>
      <p style="margin:0;font-size:12px;line-height:1.5;color:${GREY};">
        You got this email because a password reset was asked for ${esc(email)}.<br>
        GoPlay will never ask for your password or PIN by email.
      </p>
    </td></tr>

  </table>
</td></tr>
</table>
</body>
</html>`;

  const text = [
    `Hi ${String(name || "").trim().split(/\s+/)[0] || "there"},`,
    "",
    "Someone (we hope you!) asked to reset the password for your GoPlay account.",
    "Open this link on the phone that has GoPlay to choose a new password:",
    link,
    "",
    `The link works for ${minutes} minutes, one time only.`,
    "Didn't ask for this? Ignore this email — your password stays the same.",
    "",
    "GoPlay · Pause the Screen. Start the Adventure.",
  ].join("\n");

  const attachments = src ? undefined : [{ filename: "goplay-logo.png", path: LOGO, cid: "goplay-logo" }];
  return { subject, html, text, ...(attachments && { attachments }) };
};
