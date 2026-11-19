import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import test from "node:test";
import worker from "./registration-worker.mjs";

test("a student can submit only their registration and professors read only their cohort", async () => {
  const sqlite = new DatabaseSync(":memory:");
  try {
    sqlite.exec(readFileSync(new URL("./migrations/0001_registrations.sql", import.meta.url), "utf8"));
    const statement = sqlite.prepare(
      "INSERT INTO registration_access (token_hash, cohort, role, sr_code, section) VALUES (?, ?, ?, ?, ?)",
    );
    const student = "a".repeat(64);
    const professor = "b".repeat(64);
    const otherProfessor = "c".repeat(64);
    const hash = (token) => createHash("sha256").update(token).digest("hex");
    statement.run(hash(student), "CS", "student", "24-10000", "A");
    statement.run(hash(professor), "CS", "professor", null, null);
    statement.run(hash(otherProfessor), "IT", "professor", null, null);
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
      `https://test.invalid/registrations${after === undefined ? "" : `?after=${after}`}`, {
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
  } finally {
    sqlite.close();
  }
});
