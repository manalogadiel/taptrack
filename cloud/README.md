# Registration sync

TapTrack syncs registrations while the app is open and on resume. Every profile
enters its own access token in **Settings > Registration Sync**. Student devices
queue NFC registrations in SQLite and send them after
reconnecting. Professor devices download new registrations for their assigned
cohort and keep the roster available offline. Courses, schedules, and attendance
history stay on-device.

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
flutter build apk --release --dart-define=TAPTRACK_REGISTRATION_URL=https://YOUR-WORKER.YOUR-SUBDOMAIN.workers.dev/registrations
```

The HTTPS URL is public build configuration. Hosted builds hide the URL field
and keep per-profile access tokens in secure storage. Existing tokens are
reused only for the same endpoint. Builds without the flag still allow manual
endpoint configuration. Never include a profile token or Cloudflare credentials
in build flags.

## Enable Google sign-in

Create a Google Identity Services **Web application** client. Authorize the
Worker origin and the redirect URI at `/professor/google-callback`. Configure
`TAPTRACK_GOOGLE_CLIENT_ID` with the public client ID and
`TAPTRACK_GOOGLE_SIGN_IN_SECRET` with a random secret of at least 32 bytes. The
Google client secret is unused.

Apply the D1 migrations and add verified professor email addresses, lowercased,
to `approved_professors`. Set `enabled = 0` on an address to revoke access
from all of its devices. The first sign-in binds the approved email to its
Google account ID. A student Google account can bind one registration using
its SR code and card UID. Google verifies the account, while the student
supplies their school identity details. Student credentials can upload and
edit their own registration. Only approved professors can download the shared
feed. The Android build flag `--dart-define=TAPTRACK_GOOGLE_SIGN_IN=true`
replaces manual token setup for both roles on hosted builds.

## Manual access for builds without Google sign-in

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
