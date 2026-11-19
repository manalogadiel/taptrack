import assert from "node:assert/strict";
import { createHash } from "node:crypto";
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
    sqlite.exec(readFileSync(new URL("./migrations/0005_device_registration.sql", import.meta.url), "utf8"));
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


test("device registration syncs students automatically and requires professor approval", async () => {
  const sqlite = new DatabaseSync(":memory:");
  try {
    for (const migration of [
      "0001_registrations", "0002_registration_updates", "0003_professor_sign_in",
      "0004_student_google_sign_in", "0005_device_registration",
    ]) {
      sqlite.exec(readFileSync(new URL("./migrations/" + migration + ".sql", import.meta.url), "utf8"));
    }
    let allowRequests = true;
    const env = {
      DEVICE_REGISTRATION_LIMIT: { async limit() { return { success: allowRequests }; } },
      DB: {
        prepare(query) {
          const statement = sqlite.prepare(query);
          return { bind(...args) {
            return {
              async first() { return statement.get(...args); },
              async all() { return { results: statement.all(...args) }; },
              async run() { return { meta: statement.run(...args) }; },
            };
          } };
        },
      },
    };
    const student = "a".repeat(64);
    const otherStudent = "b".repeat(64);
    const professor = "c".repeat(64);
    const first = {
      id: "12345678-1234-1234-1234-123456789abc",
      sr_code: "26-101", full_name: "New Student", program: "CS", section: "A",
      nfc_uid: "04:12:23:34",
    };
    const update = { ...first, id: "32345678-1234-1234-1234-123456789abc", full_name: "Edited Student" };
    const request = (path, auth, body) => worker.fetch(new Request("https://test.invalid" + path, {
      method: body === undefined ? "GET" : "POST",
      headers: auth ? { Authorization: "Bearer " + auth } : {},
      body: body === undefined ? undefined : JSON.stringify(body),
    }), env);
    const submit = (auth, row) => request("/student/registrations", auth, row);
    const feed = (auth, after = 0) => request("/registrations?feed=changes&after=" + after, auth);

    assert.equal((await feed()).status, 401);
    assert.equal((await feed(professor)).status, 401);
    assert.equal((await submit(undefined, first)).status, 401);
    allowRequests = false;
    assert.equal((await submit(student, first)).status, 429);
    assert.equal((await request("/professor/devices", professor, { name: "Professor" })).status, 429);
    allowRequests = true;
    assert.equal((await submit(student, first)).status, 201);
    assert.equal((await feed(student)).status, 401);
    assert.equal((await request("/professor/devices", professor, { name: "Professor" })).status, 201);
    assert.equal((await request("/professor/devices", professor, { name: "Professor" })).status, 200);
    assert.equal((await feed(professor)).status, 202);
    sqlite.prepare("UPDATE professor_devices SET status = 'approved' WHERE token_hash = ?")
      .run(createHash("sha256").update(professor).digest("hex"));
    const originalPage = await (await feed(professor)).json();
    assert.deepEqual(originalPage.registrations, [first]);
    assert.equal((await submit(otherStudent, update)).status, 409);
    assert.equal((await submit(student, { ...update, sr_code: "26-102", nfc_uid: "04:01:02:03" })).status, 409);
    assert.equal((await submit(student, update)).status, 201);
    assert.equal((await submit(student, first)).status, 200);
    const newPage = await (await feed(professor, originalPage.next)).json();
    assert.deepEqual(newPage.registrations, [update]);
    assert.deepEqual((await (await feed(professor, newPage.next)).json()).registrations, []);
    sqlite.prepare("UPDATE professor_devices SET status = 'revoked'").run();
    assert.equal((await feed(professor)).status, 403);
    assert.equal((await request("/professor/devices", professor, { name: "Professor" })).status, 403);
  } finally {
    sqlite.close();
  }
});
