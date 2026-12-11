// Description: Sends emails (P-04m reset email) through SMTP, e.g. a Gmail account with an App Password.
// .env: SMTP_USER, SMTP_PASS (16-letter Gmail App Password) · optional SMTP_HOST, SMTP_PORT, MAIL_FROM.
// No SMTP_USER → nothing is sent; the email's link is printed in the server log instead (local testing).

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

/**
 * Send one email. Never throws: a failed email is logged, so the API answer stays the same.
 * @param {{ to: string, subject: string, html: string, text: string, attachments?: object[], devLink?: string }} mail
 */
export const sendMail = async ({ devLink, ...mail }) => {
  const t = smtp();
  if (!t) {
    console.log(`[mail] SMTP is not set up. Email to ${mail.to}: "${mail.subject}"${devLink ? ` → ${devLink}` : ""}`);
    return false;
  }
  try {
    await t.sendMail({ from: process.env.MAIL_FROM || `GoPlay <${process.env.SMTP_USER}>`, ...mail });
    console.log(`[mail] sent "${mail.subject}" to ${mail.to}`);
    return true;
  } catch (e) {
    console.error(`[mail] could not send to ${mail.to}: ${e.message}`);
    return false;
  }
};
