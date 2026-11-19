import { confirmProfessorSignIn, showProfessorSignIn, startProfessorSignIn } from "./professor-sign-in.mjs";

const headers = {
  "Cache-Control": "no-store",
  "Content-Type": "application/json; charset=utf-8",
  "X-Content-Type-Options": "nosniff",
};
const reply = (body, status = 200) => new Response(JSON.stringify(body), { status, headers });

async function authenticate(request, db) {
  const authorization = request.headers.get("Authorization") ?? "";
  const match = /^Bearer ([A-Za-z0-9_-]{32,128})$/.exec(authorization);
  if (!match) return null;
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(match[1]));
  const hash = Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
  return db.prepare(
    `SELECT access.cohort, access.role, access.sr_code, access.section, access.all_registrations,
            access.professor_email
     FROM registration_access AS access
     LEFT JOIN approved_professors AS professors ON professors.email = access.professor_email
     WHERE access.token_hash = ? AND access.revoked = 0
       AND (access.expires_at IS NULL OR access.expires_at > ?)
       AND (access.professor_email IS NULL OR professors.enabled = 1)`,
  ).bind(hash, Math.floor(Date.now() / 1000)).first();
}

async function readRegistration(request) {
  if (!request.body) return null;
  const reader = request.body.getReader();
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let size = 0;
  let text = "";
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 4096) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    const row = JSON.parse(text + decoder.decode());
    if (row === null || typeof row !== "object" || Array.isArray(row)) return null;
    const limits = { id: 80, sr_code: 40, full_name: 100, program: 100, section: 100, nfc_uid: 60 };
    for (const [field, limit] of Object.entries(limits)) {
      if (typeof row[field] !== "string") return null;
      row[field] = row[field].trim();
      if (!row[field] || row[field].length > limit) return null;
    }
    row.nfc_uid = row.nfc_uid.toUpperCase();
    if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(row.id) ||
        !/^[0-9A-F]{2}(?::[0-9A-F]{2}){3,9}$/.test(row.nfc_uid)) return null;
    return row;
  } catch {
    return null;
  }
}

async function submit(request, db, account) {
  const row = await readRegistration(request);
  if (!row) return reply({ error: "Invalid registration" }, 400);
  if (row.sr_code !== account.sr_code || row.section !== account.section) {
    return reply({ error: "Registration outside access scope" }, 403);
  }
  const save = await db.prepare(
    `INSERT INTO pending_registrations (id, cohort, sr_code, full_name, program, section, nfc_uid)
     SELECT ?, ?, ?, ?, ?, ?, ? WHERE NOT EXISTS (SELECT 1 FROM registration_events WHERE id = ?)
     ON CONFLICT (cohort, sr_code) DO UPDATE SET
       id = excluded.id, full_name = excluded.full_name, program = excluded.program
     WHERE pending_registrations.nfc_uid = excluded.nfc_uid
       AND pending_registrations.section = excluded.section
       AND (pending_registrations.full_name <> excluded.full_name OR pending_registrations.program <> excluded.program)
     ON CONFLICT DO NOTHING RETURNING id`,
  ).bind(row.id, account.cohort, row.sr_code, row.full_name, row.program, row.section, row.nfc_uid, row.id).first();
  if (save) return reply({ saved: true }, 201);
  const existing = await db.prepare(
    "SELECT nfc_uid, section FROM pending_registrations WHERE cohort = ? AND sr_code = ?",
  ).bind(account.cohort, row.sr_code).first();
  return existing?.nfc_uid === row.nfc_uid && existing.section === row.section
    ? reply({ saved: true })
    : reply({ error: "Registration conflict" }, 409);
}

async function download(db, account, url) {
  const raw = url.searchParams.get("after") ?? "0";
  if (!/^\d+$/.test(raw) || !Number.isSafeInteger(Number(raw))) return reply({ error: "Invalid cursor" }, 400);
  const after = Number(raw);
  const table = url.searchParams.get("feed") === "changes" ? "registration_events" : "pending_registrations";
  const feed = `SELECT sequence, id, sr_code, full_name, program, section, nfc_uid FROM ${table}`;
  const query = account.all_registrations
    ? db.prepare(`${feed} WHERE sequence > ? ORDER BY sequence LIMIT 101`).bind(after)
    : db.prepare(`${feed} WHERE cohort = ? AND sequence > ? ORDER BY sequence LIMIT 101`).bind(account.cohort, after);
  const { results } = await query.all();
  const page = results.slice(0, 100);
  return reply({
    next: page.at(-1)?.sequence ?? after,
    more: results.length > page.length,
    registrations: page.map(({ sequence, ...row }) => row),
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    try {
      if (url.pathname === "/professor/device" && request.method === "POST") {
        return await startProfessorSignIn(request, env, reply);
      }
      if (url.pathname === "/professor/sign-in" && request.method === "GET") {
        return await showProfessorSignIn(env, url);
      }
      if (url.pathname === "/professor/google-callback" && request.method === "POST") {
        return await confirmProfessorSignIn(request, env);
      }
      if (url.pathname === "/professor/session" && request.method === "GET") {
        const session = await authenticate(request, env.DB);
        return session?.professor_email
          ? reply({ connected: true })
          : reply({ error: "Unauthorized" }, 401);
      }
      if (url.pathname !== "/registrations") return reply({ error: "Not found" }, 404);
      const account = await authenticate(request, env.DB);
      if (!account) return reply({ error: "Unauthorized" }, 401);
      if (request.method === "POST" && account.role === "student") return await submit(request, env.DB, account);
      if (request.method === "GET" && account.role === "professor") return await download(env.DB, account, url);
      return reply({ error: "Forbidden" }, 403);
    } catch {
      return reply({ error: "Service unavailable" }, 503);
    }
  },
};
