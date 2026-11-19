import assert from "node:assert/strict";
import { createHash, generateKeyPairSync, sign } from "node:crypto";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import worker from "./registration-worker.mjs";

test("student edits sync by cursor and only approved professors can read all registrations", async () => {
  const sqlite = new DatabaseSync(":memory:");
  try {
    sqlite.exec(readFileSync(new URL("./migrations/0001_registrations.sql", import.meta.url), "utf8"));
    sqlite.exec(readFileSync(new URL("./migrations/0002_registration_updates.sql", import.meta.url), "utf8"));
    sqlite.exec(readFileSync(new URL("./migrations/0003_professor_sign_in.sql", import.meta.url), "utf8"));
    sqlite.exec(readFileSync(new URL("./migrations/0004_student_google_sign_in.sql", import.meta.url), "utf8"));
    const statement = sqlite.prepare(
      "INSERT INTO registration_access (token_hash, cohort, role, sr_code, section) VALUES (?, ?, ?, ?, ?)",
    );
    const student = "a".repeat(64);
    const professor = "b".repeat(64);
    const otherProfessor = "c".repeat(64);
    const sharedProfessor = "d".repeat(64);
    const hash = (token) => createHash("sha256").update(token).digest("hex");
    statement.run(hash(student), "CS", "student", "24-10000", "A");
    statement.run(hash(professor), "CS", "professor", null, null);
    statement.run(hash(otherProfessor), "IT", "professor", null, null);
    statement.run(hash(sharedProfessor), "IT", "professor", null, null);
    sqlite.prepare("UPDATE registration_access SET all_registrations = 1 WHERE token_hash = ?")
      .run(hash(sharedProfessor));
    const env = {
      DB: {
        prepare(query) {
          const db = sqlite.prepare(query);
          return {
            bind(...args) {
              return {
                async first() { return db.get(...args); },
                async all() { return { results: db.all(...args) }; },
                async run() { return { meta: db.run(...args) }; },
              };
            },
          };
        },
      },
    };
    const request = (method, token, row, after) => worker.fetch(new Request(
      `https://test.invalid/registrations?feed=changes&after=${after ?? 0}`, {
        method,
        headers: { Authorization: `Bearer ${token}` },
        body: row === undefined ? undefined : JSON.stringify(row),
      },
    ), env);
    const row = {
      id: "12345678-1234-1234-1234-123456789abc",
      sr_code: "24-10000", full_name: "Student", program: "CS", section: "A",
      nfc_uid: "04:11:22:33",
    };

    assert.equal((await request("GET", student)).status, 403);
    assert.equal((await request("POST", professor, row)).status, 403);
    assert.equal((await request("POST", student, { ...row, section: "B" })).status, 403);
    assert.equal((await request("POST", student, row)).status, 201);
    assert.equal((await request("POST", student, row)).status, 200);
    assert.equal((await request("POST", student, { ...row, nfc_uid: "04:11:22:34" })).status, 409);
    const page = await (await request("GET", professor)).json();
    assert.deepEqual(page.registrations, [row]);
    assert.deepEqual((await (await request("GET", professor, undefined, page.next)).json()).registrations, []);
    assert.deepEqual((await (await request("GET", otherProfessor)).json()).registrations, []);
    const update = { ...row, id: "22345678-1234-1234-1234-123456789abc", full_name: "Edited Student", program: "IT" };
    assert.equal((await request("POST", student, update)).status, 201);
    assert.equal((await request("POST", student, row)).status, 200);
    assert.equal((await request("POST", student, update)).status, 200);
    const updated = await (await request("GET", professor, undefined, page.next)).json();
    assert.deepEqual(updated.registrations, [update]);
    assert.deepEqual((await (await request("GET", sharedProfessor, undefined, page.next)).json()).registrations, [update]);
    assert.deepEqual((await (await request("GET", professor, undefined, updated.next)).json()).registrations, []);
  } finally {
    sqlite.close();
  }
});

test("Google sign-in binds an approved identity to a device without exposing its token", async (t) => {
  const sqlite = new DatabaseSync(":memory:");
  try {
    for (const migration of [
      "0001_registrations", "0002_registration_updates",
      "0003_professor_sign_in", "0004_student_google_sign_in",
    ]) {
      sqlite.exec(readFileSync(new URL(`./migrations/${migration}.sql`, import.meta.url), "utf8"));
    }
    sqlite.prepare("INSERT INTO approved_professors (email) VALUES (?)").run("professor@gmail.com");
    const { publicKey, privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
    const jwk = { ...publicKey.export({ format: "jwk" }), kid: "test-key" };
    const google = t.mock.method(globalThis, "fetch", async (url) => {
      assert.equal(url, "https://www.googleapis.com/oauth2/v3/certs");
      return Response.json({ keys: [jwk] });
    });
    const env = {
      TAPTRACK_GOOGLE_CLIENT_ID: "1234-test.apps.googleusercontent.com",
      TAPTRACK_GOOGLE_SIGN_IN_SECRET: "test-only-sign-in-secret-not-for-deployment",
      DB: {
        prepare(query) {
          const statement = sqlite.prepare(query);
          return { bind(...args) {
            return {
              async first() { return statement.get(...args); },
              async all() { return { results: statement.all(...args) }; },
            };
          } };
        },
        async batch(statements) {
          await statements[0].all();
          return [{}, await statements[1].all()];
        },
      },
    };
    const url = "https://test.invalid";
    const deviceToken = "a".repeat(64);
    const challenge = createHash("sha256").update(deviceToken).digest("hex");
    const request = (path, init) => worker.fetch(new Request(`${url}${path}`, init), env);
    const start = await request("/professor/device", {
      method: "POST",
      headers: { "X-TapTrack-Sign-In": challenge },
    });
    assert.equal(start.status, 201);
    const { ticket } = await start.json();
    const screen = await request(`/professor/sign-in?ticket=${ticket}`);
    const html = await screen.text();
    assert.equal(screen.status, 200);
    assert.ok(html.includes(ticket) && !html.includes(deviceToken));
    const token = (overrides = {}, badSignature = false) => {
      const part = (obj) => Buffer.from(JSON.stringify(obj)).toString("base64url");
      const now = Math.floor(Date.now() / 1000);
      const unsigned = `${part({ alg: "RS256", kid: jwk.kid })}.${part({
        iss: "https://accounts.google.com", aud: env.TAPTRACK_GOOGLE_CLIENT_ID,
        sub: "professor-account", nonce: ticket, email: "professor@gmail.com",
        email_verified: true, iat: now, exp: now + 60, ...overrides,
      })}`;
      const signature = sign("RSA-SHA256", Buffer.from(unsigned), privateKey);
      if (badSignature) signature[0] ^= 1;
      return `${unsigned}.${signature.toString("base64url")}`;
    };
    const complete = (credential, cookie = "match", json = false) => {
      const fields = { credential, g_csrf_token: "match" };
      const body = json ? JSON.stringify(fields) : new URLSearchParams(fields).toString();
      return request("/professor/google-callback", {
        method: "POST",
        headers: {
          "Content-Type": json ? "application/json; charset=UTF-8" : "application/x-www-form-urlencoded",
          "Content-Length": String(body.length),
          Cookie: `g_csrf_token=${cookie}`,
        },
        body,
      });
    };
    const session = (token, role = "professor") => request(`/${role}/session`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal((await session(deviceToken)).status, 401);
    assert.equal((await complete(token(), "other")).status, 403);
    assert.equal((await complete(token({ aud: "wrong" }))).status, 403);
    assert.equal((await complete(token({ nonce: `${ticket.slice(0, -1)}x` }))).status, 403);
    assert.equal((await complete(token({}, true))).status, 403);
    assert.equal((await complete(token({ email: "different@gmail.com" }))).status, 403);
    assert.equal((await complete(token(), "match", true)).status, 200);
    assert.equal((await session(deviceToken)).status, 200);
    assert.equal((await session(challenge)).status, 401);
    assert.equal((await complete(token())).status, 403);

    const studentSession = async (deviceToken, subject) => {
      const challenge = createHash("sha256").update(deviceToken).digest("hex");
      const start = await request("/student/device", {
        method: "POST", headers: { "X-TapTrack-Sign-In": challenge },
      });
      assert.equal(start.status, 201);
      const { ticket: studentTicket } = await start.json();
      assert.equal((await request(`/professor/sign-in?ticket=${studentTicket}`)).status, 410);
      assert.equal((await complete(token({
        nonce: studentTicket, sub: subject, email: `${subject}@gmail.com`,
      }))).status, 200);
      assert.equal((await session(deviceToken, "student")).status, 200);
      assert.equal((await session(deviceToken, "professor")).status, 401);
      return deviceToken;
    };
    const student = await studentSession("b".repeat(64), "student-one");
    const otherStudent = await studentSession("c".repeat(64), "student-two");
    const row = {
      id: "12345678-1234-1234-1234-123456789abc", sr_code: "26-101",
      full_name: "New Student", program: "CS", section: "A", nfc_uid: "04:12:23:34",
    };
    const submit = (auth, row) => request("/registrations", {
      method: "POST", headers: { Authorization: `Bearer ${auth}` }, body: JSON.stringify(row),
    });
    assert.equal((await request("/registrations", { headers: { Authorization: `Bearer ${student}` } })).status, 403);
    assert.equal((await submit(student, row)).status, 201);
    const changed = { ...row, id: "32345678-1234-1234-1234-123456789abc", full_name: "Changed" };
    assert.equal((await submit(otherStudent, changed)).status, 409);
    assert.equal((await submit(student, { ...changed, sr_code: "26-102", nfc_uid: "04:01:02:03" })).status, 409);
    assert.equal((await submit(student, changed)).status, 201);
    const feed = await request("/registrations?feed=changes", { headers: { Authorization: `Bearer ${deviceToken}` } });
    assert.deepEqual((await feed.json()).registrations, [row, changed]);

    sqlite.prepare("UPDATE approved_professors SET enabled = 0").run();
    assert.equal((await session(deviceToken)).status, 401);
    assert.ok(google.mock.callCount() >= 3);
  } finally {
    sqlite.close();
  }
});
