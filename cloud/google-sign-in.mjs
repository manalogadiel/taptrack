const challengePattern = /^[a-f0-9]{64}$/;
const ticketPattern = /^(professor|student)\.([a-f0-9]{64})\.([0-9]{10,12})\.([a-f0-9]{64})$/;
const clientIdPattern = /^[0-9]+-[a-zA-Z0-9_-]+\.apps\.googleusercontent\.com$/;
const signInLifetime = 10 * 60;
const sessionLifetime = 30 * 24 * 60 * 60;

const pageHeaders = {
  "Cache-Control": "no-store",
  "Content-Type": "text/html; charset=utf-8",
  "Content-Security-Policy": "default-src 'none'; script-src https://accounts.google.com/gsi/client; frame-src https://accounts.google.com/gsi/; connect-src https://accounts.google.com/gsi/; form-action 'self'; frame-ancestors 'none'; style-src 'unsafe-inline' https://accounts.google.com/gsi/style",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "X-Content-Type-Options": "nosniff",
};

function page(status, title, detail, action = "") {
  return new Response(`<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title} · TapTrack</title>
<style>body{font:1.1rem system-ui;margin:12vh auto;padding:0 1.5rem;max-width:30rem;color:#181818}button{font:inherit;background:#181818;color:white;border:0;border-radius:.75rem;padding:.75rem 1rem}</style>
<main><h1>${title}</h1><p>${detail}</p>${action}</main></html>`, { status, headers: pageHeaders });
}

const utf8 = new TextEncoder();
const hex = (buffer) => Array.from(new Uint8Array(buffer), (byte) => byte.toString(16).padStart(2, "0")).join("");
const key = (secret) => crypto.subtle.importKey(
  "raw", utf8.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"],
);

function enabled(env) {
  return clientIdPattern.test(env.TAPTRACK_GOOGLE_CLIENT_ID ?? "") && env.TAPTRACK_GOOGLE_SIGN_IN_SECRET;
}

async function verifyTicket(ticket, secret) {
  const parsed = typeof ticket === "string" && ticketPattern.exec(ticket);
  if (!parsed) return null;
  const [, role, challenge, deadline, signature] = parsed;
  if (Number(deadline) <= Math.floor(Date.now() / 1000)) return null;
  const proof = Uint8Array.from(signature.match(/../g), (byte) => Number.parseInt(byte, 16));
  const valid = await crypto.subtle.verify(
    "HMAC", await key(secret), proof, utf8.encode(`${role}.${challenge}.${deadline}`),
  );
  return valid ? { role, challenge } : null;
}

export async function startGoogleSignIn(request, env, role, reply) {
  if (!enabled(env)) {
    return reply({ error: "Sign-in unavailable" }, 503);
  }
  const challenge = request.headers.get("X-TapTrack-Sign-In") ?? "";
  if (!challengePattern.test(challenge)) return reply({ error: "Invalid sign-in request" }, 400);
  const now = Math.floor(Date.now() / 1000);
  const payload = `${role}.${challenge}.${now + signInLifetime}`;
  const signature = await crypto.subtle.sign("HMAC", await key(env.TAPTRACK_GOOGLE_SIGN_IN_SECRET), utf8.encode(payload));
  return reply({ ticket: `${payload}.${hex(signature)}` }, 201);
}

export async function showGoogleSignIn(env, url, role) {
  if (!enabled(env)) return page(503, "Sign-in unavailable", "Try again later.");
  const ticket = url.searchParams.get("ticket") ?? "";
  const signed = await verifyTicket(ticket, env.TAPTRACK_GOOGLE_SIGN_IN_SECRET);
  if (signed?.role !== role) {
    return page(410, "Sign-in expired", "Start again from TapTrack.");
  }
  const detail = role === "professor"
    ? "Use your approved Google account if you started signing in from TapTrack on this phone."
    : "Sign in with the Google account you’ll use for your student registration.";
  return page(200, "Connect TapTrack", detail,
    `<script src="https://accounts.google.com/gsi/client" async></script>
<div id="g_id_onload" data-client_id="${env.TAPTRACK_GOOGLE_CLIENT_ID}" data-nonce="${ticket}"
  data-ux_mode="redirect" data-auto_prompt="false" data-login_uri="${url.protocol}//${url.host}/professor/google-callback"></div>
<div class="g_id_signin" data-type="standard" data-text="signin_with"></div>`);
}

function decodePart(part) {
  if (!/^[A-Za-z0-9_-]+$/.test(part)) throw new Error("Invalid token part");
  return Uint8Array.from(atob(part.replace(/-/g, "+").replace(/_/g, "/")), (byte) => byte.charCodeAt(0));
}

async function verifiedGoogleIdentity(token, env) {
  if (typeof token !== "string" || token.length > 8192) return null;
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let header, payload, signature;
  try {
    header = JSON.parse(decoder.decode(decodePart(parts[0])));
    payload = JSON.parse(decoder.decode(decodePart(parts[1])));
    signature = decodePart(parts[2]);
  } catch {
    return null;
  }
  const now = Math.floor(Date.now() / 1000);
  if (header?.alg !== "RS256" || typeof header.kid !== "string" ||
      !payload || !["https://accounts.google.com", "accounts.google.com"].includes(payload.iss) ||
      payload.aud !== env.TAPTRACK_GOOGLE_CLIENT_ID ||
      (payload.azp !== undefined && payload.azp !== env.TAPTRACK_GOOGLE_CLIENT_ID) ||
      !Number.isSafeInteger(payload.exp) || payload.exp <= now ||
      !Number.isSafeInteger(payload.iat) || payload.iat > now + 60 ||
      typeof payload.sub !== "string" || !payload.sub || payload.email_verified !== true ||
      typeof payload.email !== "string") return null;
  const signed = await verifyTicket(payload.nonce, env.TAPTRACK_GOOGLE_SIGN_IN_SECRET);
  if (!signed) return null;
  const response = await fetch("https://www.googleapis.com/oauth2/v3/certs");
  if (!response.ok) throw new Error("Google signing keys unavailable");
  const { keys } = await response.json();
  const jwk = keys.find((candidate) => candidate.kid === header.kid && candidate.kty === "RSA");
  if (!jwk) return null;
  const algorithm = { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" };
  const publicKey = await crypto.subtle.importKey("jwk", jwk, algorithm, false, ["verify"]);
  if (!await crypto.subtle.verify(algorithm, publicKey, signature, utf8.encode(`${parts[0]}.${parts[1]}`))) return null;
  const email = payload.email.trim().toLowerCase();
  if (!email.endsWith("@gmail.com") && payload.hd !== email.split("@").at(-1)) return null;
  return { email, subject: payload.sub, ...signed };
}

async function readSignInForm(request) {
  const contentType = request.headers.get("Content-Type")?.split(";", 1)[0]?.trim();
  const json = contentType === "application/json";
  if ((!json && contentType !== "application/x-www-form-urlencoded") || !request.body) return null;
  const reader = request.body.getReader();
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let size = 0;
  let text = "";
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) {
        text += decoder.decode();
        if (json) return JSON.parse(text);
        const form = new URLSearchParams(text);
        return { credential: form.get("credential"), g_csrf_token: form.get("g_csrf_token") };
      }
      size += value.length;
      if (size > 16384) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
  } catch {
    return null;
  }
}

export async function confirmGoogleSignIn(request, env) {
  if (!enabled(env)) return page(503, "Sign-in unavailable", "Try again later.");
  const form = await readSignInForm(request);
  if (!form) return page(400, "Invalid sign-in", "Start again from TapTrack.");
  const csrf = form.g_csrf_token;
  const cookie = (request.headers.get("Cookie") ?? "").match(/(?:^|;\s*)g_csrf_token=([^;]+)/)?.[1];
  if (typeof csrf !== "string" || !csrf || cookie !== csrf) {
    return page(403, "Invalid sign-in", "Start again from TapTrack.");
  }
  const identity = await verifiedGoogleIdentity(form.credential, env);
  if (!identity) return page(403, "Google sign-in could not be verified", "Start again from TapTrack.");
  const now = Math.floor(Date.now() / 1000);
  if (identity.role === "student") {
    const session = await env.DB.prepare(
      `INSERT OR IGNORE INTO student_google_sessions (token_hash, google_subject, expires_at)
       VALUES (?, ?, ?) RETURNING token_hash`,
    ).bind(identity.challenge, identity.subject, now + sessionLifetime).first();
    if (!session) return page(410, "Sign-in already used", "Return to TapTrack or start a new sign-in.");
    return page(200, "Phone connected", "Return to TapTrack to sync your registration.");
  }
  const [, session] = await env.DB.batch([
    env.DB.prepare(
      "UPDATE approved_professors SET google_subject = ? WHERE email = ? AND enabled = 1 AND google_subject IS NULL",
    ).bind(identity.subject, identity.email),
    env.DB.prepare(
    `INSERT OR IGNORE INTO registration_access
       (token_hash, cohort, role, all_registrations, professor_email, expires_at)
     SELECT ?, 'approved-professors', 'professor', 1, email, ?
     FROM approved_professors WHERE email = ? AND enabled = 1
       AND google_subject = ?
     RETURNING token_hash`,
    ).bind(identity.challenge, now + sessionLifetime, identity.email, identity.subject),
  ]);
  if (!session.results.length) return page(403, "Sign-in unavailable", "Use an approved professor account or start a new sign-in.");
  return page(200, "Phone connected", "Return to TapTrack to sync registrations.");
}
