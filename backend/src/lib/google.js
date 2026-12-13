// Description: Checks a Google ID token with Google before we trust it.
// The app signs in with Google and sends us the ID token; we never trust an email or Google id typed in the body.
// GOOGLE_CLIENT_ID in .env = the app's OAuth client id(s) from Google Cloud (comma-separated if more than one).

import { AppError } from "../utils/AppError.js";

const ISSUERS = ["accounts.google.com", "https://accounts.google.com"];

const clientIds = () =>
  (process.env.GOOGLE_CLIENT_ID || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);

const invalid = () => new AppError(401, "GOOGLE_TOKEN_INVALID", "The Google sign-in is not valid. Try again.");

// -> Returns { googleId, email, name } from Google's own answer
export const verifyGoogleIdToken = async (idToken) => {
  const ids = clientIds();
  // Without the client id we can't tell our app's tokens from any other app's, so refuse
  if (ids.length === 0) throw new AppError(503, "GOOGLE_NOT_SET", "Google log in is not set up on the server yet");

  let res;
  try {
    res = await fetch("https://oauth2.googleapis.com/tokeninfo", {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ id_token: idToken }),
      signal: AbortSignal.timeout(8000),
    });
  } catch {
    throw new AppError(502, "GOOGLE_UNREACHABLE", "Could not reach Google. Try again.");
  }
  if (!res.ok) throw invalid();

  const t = await res.json();
  const ok =
    ids.includes(t.aud) && // made for our app
    ISSUERS.includes(t.iss) && // made by Google
    Number(t.exp) * 1000 > Date.now() && // not expired
    t.sub &&
    t.email &&
    String(t.email_verified) === "true"; // Google checked the email
  if (!ok) throw invalid();

  return { googleId: t.sub, email: t.email.toLowerCase(), name: t.name || t.email.split("@")[0] };
};
