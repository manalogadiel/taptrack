const headers = {
  "Cache-Control": "no-store",
  "Content-Type": "application/json; charset=utf-8",
  "X-Content-Type-Options": "nosniff",
};
const reply = (body, status = 200) => new Response(JSON.stringify(body), { status, headers });

async function credentialHash(request, device = false) {
  const authorization = request.headers.get("Authorization") ?? "";
  const match = /^Bearer ([A-Za-z0-9_-]{32,128})$/.exec(authorization);
  if (!match || (device && !/^[a-f0-9]{64}$/.test(match[1]))) return null;
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(match[1]));
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

async function authenticate(hash, db) {
  const now = Math.floor(Date.now() / 1000);
  return db.prepare(
    `SELECT access.cohort, access.role, access.sr_code, access.section, access.all_registrations
     FROM registration_access AS access
     LEFT JOIN approved_professors AS professors ON professors.email = access.professor_email
     WHERE access.token_hash = ? AND access.revoked = 0
       AND (access.expires_at IS NULL OR access.expires_at > ?)
       AND (access.professor_email IS NULL OR professors.enabled = 1)`,
  ).bind(hash, now).first();
}

async function readJsonObject(request, maxBytes = 4096) {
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
      if (size > maxBytes) {
        await reader.cancel();
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    const data = JSON.parse(text + decoder.decode());
    return data !== null && typeof data === "object" && !Array.isArray(data) ? data : null;
  } catch {
    return null;
  }
}

async function readRegistration(request) {
  const row = await readJsonObject(request);
  if (!row) return null;
  const limits = { id: 80, sr_code: 40, full_name: 100, program: 100, section: 256, nfc_uid: 60 };
  for (const [field, limit] of Object.entries(limits)) {
    if (typeof row[field] !== "string") return null;
    row[field] = row[field].trim();
    if (!row[field] || row[field].length > limit) return null;
  }
  row.nfc_uid = row.nfc_uid.toUpperCase();
  if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(row.id) ||
      !/^[0-9A-F]{2}(?::[0-9A-F]{2}){3,9}$/.test(row.nfc_uid)) return null;
  return row;
}

async function limitDeviceRegistration(request, env, role) {
  if (!env.DEVICE_REGISTRATION_LIMIT) return true;
  const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const { success } = await env.DEVICE_REGISTRATION_LIMIT.limit({ key: `${role}:${ip}` });
  return success;
}

async function professorDevice(db, hash) {
  return db.prepare("SELECT status FROM professor_devices WHERE token_hash = ?").bind(hash).first();
}

async function requestProfessorDevice(request, env) {
  const hash = await credentialHash(request, true);
  if (!hash) return reply({ error: "Unauthorized" }, 401);
  if (!await limitDeviceRegistration(request, env, "professor")) return reply({ error: "Try again later" }, 429);
  const existing = await professorDevice(env.DB, hash);
  if (existing) return reply(existing, existing.status === "revoked" ? 403 : 200);
  const profile = await readJsonObject(request);
  const name = typeof profile?.name === "string" ? profile.name.trim() : "";
  if (!name || name.length > 100) return reply({ error: "Invalid professor name" }, 400);
  await env.DB.prepare(
    "INSERT OR IGNORE INTO professor_devices (token_hash, professor_name) VALUES (?, ?)",
  ).bind(hash, name).run();
  return reply(await professorDevice(env.DB, hash), 201);
}

async function submit(request, db, account, owner = null) {
  const row = await readRegistration(request);
  if (!row) return reply({ error: "Invalid registration" }, 400);
  if (owner === null && (row.sr_code !== account.sr_code || row.section !== account.section)) {
    return reply({ error: "Registration outside access scope" }, 403);
  }
  if (owner !== null) {
    const revised = await reviseDeviceRegistration(db, account.cohort, owner, row);
    if (revised) return revised;
  }
  const save = await db.prepare(
    `INSERT INTO pending_registrations
       (id, cohort, sr_code, full_name, program, section, nfc_uid, student_device)
     SELECT ?, ?, ?, ?, ?, ?, ?, ?
     WHERE NOT EXISTS (SELECT 1 FROM registration_events WHERE id = ?)
       AND NOT EXISTS (
         SELECT 1 FROM pending_registrations
         WHERE cohort <> ? AND (sr_code = ? OR nfc_uid = ?)
           AND (? IS NOT NULL OR student_device IS NOT NULL OR google_student_subject IS NOT NULL)
       )
     ON CONFLICT (cohort, sr_code) DO UPDATE SET
       id = excluded.id, full_name = excluded.full_name, program = excluded.program
     WHERE pending_registrations.nfc_uid = excluded.nfc_uid
       AND pending_registrations.section = excluded.section
       AND pending_registrations.google_student_subject IS NULL
       AND pending_registrations.student_device IS excluded.student_device
       AND (pending_registrations.full_name <> excluded.full_name OR pending_registrations.program <> excluded.program)
     ON CONFLICT DO NOTHING RETURNING id`,
  ).bind(
    row.id, account.cohort, row.sr_code, row.full_name, row.program, row.section, row.nfc_uid, owner,
    row.id, account.cohort, row.sr_code, row.nfc_uid, owner,
  ).first();
  if (save) return reply({ saved: true }, 201);
  const existing = await db.prepare(
    "SELECT nfc_uid, section, student_device, google_student_subject FROM pending_registrations WHERE cohort = ? AND sr_code = ?",
  ).bind(account.cohort, row.sr_code).first();
  return existing?.nfc_uid === row.nfc_uid && existing.section === row.section &&
    existing.student_device === owner && existing.google_student_subject === null
    ? reply({ saved: true })
    : reply({ error: "Registration conflict" }, 409);
}

async function reviseDeviceRegistration(db, cohort, owner, row) {
  const saved = await db.prepare(
    `UPDATE pending_registrations AS current
     SET id = ?, sr_code = ?, full_name = ?, program = ?, section = ?
     WHERE current.student_device = ? AND current.cohort = ?
       AND current.nfc_uid = ? AND current.google_student_subject IS NULL
       AND (current.sr_code <> ? OR current.full_name <> ? OR current.program <> ? OR current.section <> ?)
       AND NOT EXISTS (SELECT 1 FROM registration_events WHERE id = ?)
       AND NOT EXISTS (
         SELECT 1 FROM pending_registrations AS other
         WHERE other.sr_code = ? COLLATE NOCASE AND other.sequence <> current.sequence
       )
     RETURNING id`,
  ).bind(
    row.id, row.sr_code, row.full_name, row.program, row.section,
    owner, cohort, row.nfc_uid,
    row.sr_code, row.full_name, row.program, row.section,
    row.id, row.sr_code,
  ).first();
  if (saved) return reply({ saved: true }, 201);

  // A retried event can use the student's previous SR code.
  const replay = await db.prepare(
    `SELECT event.id FROM registration_events AS event
     JOIN pending_registrations AS student ON student.cohort = event.cohort
       AND student.nfc_uid = event.nfc_uid AND student.student_device = ?
     WHERE event.id = ? AND event.cohort = ? AND event.nfc_uid = ?
       AND event.sr_code = ? AND event.full_name = ? AND event.program = ? AND event.section = ?`,
  ).bind(owner, row.id, cohort, row.nfc_uid, row.sr_code, row.full_name, row.program, row.section).first();
  return replay ? reply({ saved: true }) : null;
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

const validText = (value, max) =>
  typeof value === "string" && value.trim().length > 0 && value.length <= max;
const validUid = (value) =>
  typeof value === "string" && /^[0-9a-f]{2}(?::[0-9a-f]{2}){3,9}$/i.test(value);
const validTime = (value) =>
  typeof value === "string" && /^(?:[01][0-9]|2[0-3]):[0-5][0-9]$/.test(value);

async function publishClassSchedule(request, env, hash) {
  const { DB: db } = env;
  if ((await professorDevice(db, hash))?.status !== "approved") {
    return reply({ error: "Professor approval required" }, 403);
  }
  const data = await readJsonObject(request, 128 * 1024);
  if (!data ||
      !validText(data.course_id, 80) ||
      !validText(data.course_code, 100) ||
      !validText(data.course_section, 100) ||
      !validText(data.course_title, 200) ||
      !Array.isArray(data.meetings) || data.meetings.length > 50 ||
      !Array.isArray(data.members) || data.members.length > 1000) {
    return reply({ error: "Invalid class schedule" }, 400);
  }
  const { course_id, course_code, course_section, course_title } = data;
  const meetings = [];
  const ids = new Set();
  for (const meeting of data.meetings) {
    if (!meeting || !validText(meeting.id, 80) || ids.has(meeting.id) ||
        !Number.isInteger(meeting.day_of_week) || meeting.day_of_week < 1 || meeting.day_of_week > 7 ||
        !validTime(meeting.start_time) || !validTime(meeting.end_time) ||
        meeting.start_time >= meeting.end_time ||
        typeof meeting.room !== "string" || meeting.room.length > 200) {
      return reply({ error: "Invalid meeting" }, 400);
    }
    const { id, day_of_week, start_time, end_time, room } = meeting;
    ids.add(id);
    meetings.push({ id, course_id, course_code, course_section, course_title, day_of_week, start_time, end_time, room });
  }
  const members = [];
  for (const member of data.members) {
    if (!validText(member?.sr_code, 40) || !validUid(member.nfc_uid)) {
      return reply({ error: "Invalid class member" }, 400);
    }
    members.push({ sr_code: member.sr_code.trim(), nfc_uid: member.nfc_uid.toUpperCase() });
  }

  if (meetings.length === 0 || members.length === 0) {
    await db.prepare("DELETE FROM class_schedule_shares WHERE professor_device = ? AND course_id = ?")
      .bind(hash, course_id).run();
  } else {
    await db.batch([
      db.prepare(
        `INSERT INTO class_schedule_shares (professor_device, course_id, meetings)
         VALUES (?, ?, ?) ON CONFLICT (professor_device, course_id)
         DO UPDATE SET meetings = excluded.meetings`,
      ).bind(hash, course_id, JSON.stringify(meetings)),
      db.prepare("DELETE FROM class_schedule_members WHERE professor_device = ? AND course_id = ?")
        .bind(hash, course_id),
      db.prepare(
        `INSERT OR IGNORE INTO class_schedule_members (professor_device, course_id, sr_code, nfc_uid)
         SELECT ?, ?, json_extract(value, '$.sr_code'), json_extract(value, '$.nfc_uid')
         FROM json_each(?)`,
      ).bind(hash, course_id, JSON.stringify(members)),
    ]);
  }
  return reply({ saved: true });
}

async function studentSchedules(request, db, hash) {
  const { results } = await db.prepare(
    `SELECT shares.meetings FROM pending_registrations AS student
     LEFT JOIN class_schedule_members AS members
       ON members.nfc_uid = student.nfc_uid COLLATE NOCASE
       AND (members.sr_code = student.sr_code COLLATE NOCASE OR EXISTS (
         SELECT 1 FROM registration_events AS previous
         WHERE previous.cohort = student.cohort AND previous.nfc_uid = student.nfc_uid
           AND previous.sr_code = members.sr_code COLLATE NOCASE
       ))
     LEFT JOIN professor_devices AS professor
       ON professor.token_hash = members.professor_device AND professor.status = 'approved'
     LEFT JOIN class_schedule_shares AS shares
       ON shares.professor_device = professor.token_hash AND shares.course_id = members.course_id
     WHERE student.student_device = ? AND student.cohort = 'taptrack-university'
     GROUP BY shares.professor_device, shares.course_id, shares.meetings
     ORDER BY shares.professor_device, shares.course_id`,
  ).bind(hash).all();

  if (results.length === 0) return reply({ error: "Registration required" }, 401);
  const schedules = results.flatMap(({ meetings }) => meetings === null ? [] : JSON.parse(meetings));
  const payload = JSON.stringify({ schedules });
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(payload));
  const tag = '"' + Array.from(new Uint8Array(digest), byte => byte.toString(16).padStart(2, "0")).join("") + '"';
  const status = request.headers.get("If-None-Match") === tag ? 304 : 200;
  return new Response(status === 304 ? null : payload, { status, headers: { ...headers, ETag: tag } });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    try {
      if (url.pathname === "/professor/devices" && request.method === "POST") {
        return await requestProfessorDevice(request, env);
      }
      if (url.pathname === "/student/registrations" && request.method === "POST") {
        const hash = await credentialHash(request, true);
        if (!hash) return reply({ error: "Unauthorized" }, 401);
        if (!await limitDeviceRegistration(request, env, "student")) return reply({ error: "Try again later" }, 429);
        return await submit(request, env.DB, { cohort: "taptrack-university" }, hash);
      }
      if (url.pathname === "/professor/class-schedule" && request.method === "PUT") {
        const hash = await credentialHash(request, true);
        return hash ? await publishClassSchedule(request, env, hash) : reply({ error: "Unauthorized" }, 401);
      }
      if (url.pathname === "/student/schedules" && request.method === "GET") {
        const hash = await credentialHash(request, true);
        return hash ? await studentSchedules(request, env.DB, hash) : reply({ error: "Unauthorized" }, 401);
      }
      if (url.pathname !== "/registrations") return reply({ error: "Not found" }, 404);
      const hash = await credentialHash(request);
      if (!hash) return reply({ error: "Unauthorized" }, 401);
      if (request.method === "GET") {
        const device = await professorDevice(env.DB, hash);
        if (device?.status === "approved") return await download(env.DB, { all_registrations: true }, url);
        if (device?.status === "pending") return reply({ status: "pending" }, 202);
        if (device?.status === "revoked") return reply({ status: "revoked" }, 403);
      }
      const account = await authenticate(hash, env.DB);
      if (!account) return reply({ error: "Unauthorized" }, 401);
      if (request.method === "POST" && account.role === "student") return await submit(request, env.DB, account);
      if (request.method === "GET" && account.role === "professor") return await download(env.DB, account, url);
      return reply({ error: "Forbidden" }, 403);
    } catch {
      return reply({ error: "Service unavailable" }, 503);
    }
  },
};
