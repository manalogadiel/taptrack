# Registration sync

TapTrack syncs registrations while the app is open and on resume. Student devices
queue NFC registrations in SQLite and send them after reconnecting. Approved
professor devices download the shared registration feed and keep it available
offline. Courses, schedules, and attendance history stay on-device.

## Deploy the reference backend

The included Cloudflare Worker uses D1 for storage. Create a D1 database, copy
`wrangler.example.toml` to a local Wrangler config, and set its database ID. From
this directory, apply the migration and deploy with Wrangler.

```sh
npx wrangler d1 migrations apply DB --remote --config wrangler.local.toml
npx wrangler deploy --config wrangler.local.toml
```

Follow the [Cloudflare D1 setup guide](https://developers.cloudflare.com/d1/get-started/)
for account setup and database creation. The app endpoint is the deployed Worker
URL with `/registrations` appended.

## Build the app for your hosted endpoint

From the repository root, build the APK with the Worker endpoint:

```sh
flutter build apk --release --dart-define=TAPTRACK_REGISTRATION_URL=https://YOUR-WORKER.YOUR-SUBDOMAIN.workers.dev/registrations --dart-define=TAPTRACK_DEVICE_REGISTRATION=true
```

The HTTPS URL is public build configuration. Device builds keep generated
credentials in secure storage and use them in the background. Never include a
profile credential or Cloudflare credentials in build flags.

## Approve a professor device

On the professor's phone, open **Settings > Request professor access**.
From the project root, list pending requests:

~~~sh
npx wrangler d1 execute DB --remote --config cloud/wrangler.local.toml --command "SELECT token_hash, professor_name, requested_at FROM professor_devices WHERE status = 'pending' ORDER BY requested_at;"
~~~

Confirm the person and the request time with the professor. The displayed name
comes from the device profile. Approve only the matching request:

~~~sql
UPDATE professor_devices
SET status = 'approved'
WHERE token_hash = 'EXACT_REQUEST_HASH' AND status = 'pending';
~~~

Run the update against the same D1 database. The app receives approval on its
next sync. Set the matching device's status to 'revoked' to stop future
downloads. Professor access is granted separately for each device.

Students register their card and sync in the background. Their school
identity details are self-reported. The cloud keeps the first card and SR code
binding for the device. It rejects attempts to overwrite it from another
device. A lost or reset phone needs administrator-assisted recovery.

## Legacy access codes

Generate one random 32-byte hex token per account. Give the raw token to its
owner and store only its lowercase SHA-256 hash in `registration_access`.
Assign each professor to the cohort they manage. A student requires a matching
cohort, SR code, and section. An approved professor can receive registrations
from all cohorts by setting `all_registrations = 1` on that professor's access
row. For example, insert the following with your actual token hashes.

```sql
INSERT INTO registration_access (token_hash, cohort, role)
VALUES ('PROFESSOR_TOKEN_HASH', '2026-CS', 'professor');

INSERT INTO registration_access (token_hash, cohort, role, sr_code, section)
VALUES ('STUDENT_TOKEN_HASH', '2026-CS', 'student', '24-10001', 'CS-3101');
```

Student tokens can submit only for their assigned SR code and section. Set
`revoked = 1` to revoke a token. The server preserves the first accepted card
binding and returns a conflict for another UID. Students can update their name
and program against the same binding. Each update has its own cursor position
so professors can download only new changes.

Use synthetic registrations when validating a new deployment. A real
registration sends the student's SR code, name, program, section, and card UID
to the configured endpoint.

Run the backend contract test locally with `node --test cloud/registration-worker.test.mjs` from the repository root (Node.js 24).
