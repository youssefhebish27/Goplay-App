// Description: Sends emails (P-04m reset email).
// Online (Render): Brevo's web API over https, because the free server blocks the email (SMTP) ports.
//   .env: BREVO_API_KEY, MAIL_FROM ("GoPlay <sender@example.com>", a sender confirmed in Brevo).
// On the laptop: SMTP, e.g. a Gmail account with an App Password.
//   .env: SMTP_USER, SMTP_PASS (16-letter Gmail App Password) · optional SMTP_HOST, SMTP_PORT, MAIL_FROM.
// Neither set → nothing is sent; the email's link is printed in the server log instead (local testing).

import nodemailer from "nodemailer";

let transport;

const smtp = () => {
  if (!process.env.SMTP_USER || !process.env.SMTP_PASS) return null;
  if (!transport) {
    const port = Number(process.env.SMTP_PORT || 465);
    transport = nodemailer.createTransport({
      host: process.env.SMTP_HOST || "smtp.gmail.com",
      port,
      secure: port === 465,
      auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS },
    });
  }
  return transport;
};

// -> "GoPlay <hi@goplay.app>" → { name: "GoPlay", email: "hi@goplay.app" }
const sender = () => {
  const from = process.env.MAIL_FROM || `GoPlay <${process.env.SMTP_USER || ""}>`;
  const m = from.match(/^\s*(.*?)\s*<\s*([^>]+)\s*>\s*$/);
  return m ? { name: m[1] || "GoPlay", email: m[2] } : { name: "GoPlay", email: from.trim() };
};

// -> Brevo transactional email API (https, port 443). Attachments are not used online: the logo is a link.
const sendBrevo = async (mail) => {
  const res = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: { "api-key": process.env.BREVO_API_KEY, "content-type": "application/json", accept: "application/json" },
    body: JSON.stringify({
      sender: sender(),
      to: [{ email: mail.to }],
      subject: mail.subject,
      htmlContent: mail.html,
      textContent: mail.text,
    }),
    signal: AbortSignal.timeout(10000),
  });
  if (!res.ok) throw new Error(`Brevo ${res.status}: ${(await res.text()).slice(0, 200)}`);
};

/**
 * Send one email. Never throws: a failed email is logged, so the API answer stays the same.
 * @param {{ to: string, subject: string, html: string, text: string, attachments?: object[], devLink?: string }} mail
 */
export const sendMail = async ({ devLink, ...mail }) => {
  const brevo = Boolean(process.env.BREVO_API_KEY);
  const t = brevo ? null : smtp();
  if (!brevo && !t) {
    console.log(`[mail] email is not set up. Email to ${mail.to}: "${mail.subject}"${devLink ? ` → ${devLink}` : ""}`);
    return false;
  }
  try {
    if (brevo) await sendBrevo(mail);
    else await t.sendMail({ from: `${sender().name} <${sender().email}>`, ...mail });
    console.log(`[mail] sent "${mail.subject}" to ${mail.to}`);
    return true;
  } catch (e) {
    console.error(`[mail] could not send to ${mail.to}: ${e.message}`);
    return false;
  }
};
