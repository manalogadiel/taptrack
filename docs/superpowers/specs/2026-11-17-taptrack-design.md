---
created: 2026-11-17
updated: 2026-11-17
type: resource
tags: [spec, design, flutter, nfc, taptrack, app-dev]
connections: ["[[10 Projects/NFC Attendance App/_index]]", "[[Coding Preferences]]", "[[UI Design Preferences]]"]
---

# Design Spec — TapTrack (NFC School ID Attendance App)

**App & Repository Name:** `TapTrack` (`github.com/manalogadiel/taptrack`, Dart package `taptrack`)

## 1. Intent & Why
In face-to-face college classes, attendance is currently tracked by passing a paper sheet around the room and manually writing names. This wastes class time, invites proxy ("ghost") signing, gives no reliable timestamp for tardiness, and forces professors to manually encode attendance into school forms.

Because the school's newly issued student IDs contain a readable `MIFARE Classic` NFC chip with a static hardware UID, **TapTrack** turns an NFC-enabled Android phone into a sub-second classroom scanner—logging verified student names and timestamps offline and exporting a printable PDF formatted as an official attendance sheet.

## 2. Project Size & Chosen Approach
**Size:** Full project (Application Development course deliverable).

### Approaches Considered
1. **Approach 1 (Selected): Offline-First Core + Sync-Ready Schema (Two-Stage Build)**
   - *Stage 1:* Complete offline Android Professor Scanner, multi-professor profile + 4-digit PIN gate, Course/Session management, Quick-Register Modal, Manual Check-In, Offline Rotating Digital ID QR fallback, and Prototype School-Template PDF Export backed by a sync-ready SQLite database.
   - *Stage 2:* Student Self-Registration mode, two-way cloud sync (Firebase Firestore or Supabase), conflict resolution queue, and Google Drive auto-backup for exported PDFs.
   - *Tradeoff:* Guarantees a reliable, demo-ready deliverable on time while avoiding database rewrites when cloud sync is wired in.
2. **Approach 2: Full Offline + Cloud + Google Drive in v1**
   - *Tradeoff:* Delivers every feature upfront, but introduces heavy OAuth, backend setup, and conflict-resolution testing risks before the class deadline.
3. **Approach 3: Pure Offline Professor-Only App**
   - *Tradeoff:* Simplest codebase, but drops student self-registration, Digital ID fallback, and Google Drive PDF backup.

## 3. Goals, Non-Goals & Anti-Goals

### Goals
- Read-only capture of static `NfcA` / `MifareClassic` card UIDs on Android in under 1 second per tap.
- 100% offline classroom operation: creating sessions, scanning taps, registering unknown cards, and exporting PDFs work with zero internet.
- Multi-professor ready data model (`professor_id` ownership, course `join_code`) with single-app role separation (Student vs. Professor gated behind a 4-digit PIN in Stage 1 / login in Stage 2).
- Automatic attendance states (`Present`, `Late`, `Absent`, `Excused`) derived from session start time and configurable grace period.
- One-tap generation of an A4 prototype PDF matching a standard college attendance sheet layout with editable institution header fields.
- Sync-ready local SQLite schema (`uuid`, `sync_status`, `updated_at`, `deleted_at`) so Stage 2 cloud sync and student self-registration attach cleanly.
- Lightweight offline rotating Digital ID QR fallback (for iPhone classmates or students who forgot their physical ID).

### Non-Goals
- Writing, formatting, or authenticating MIFARE sectors on school IDs.
- Native iOS `MIFARE Classic` NFC scanning (blocked by Apple `CoreNFC`; documented under Future Recommendations).
- Pre-session CSV/Excel batch roster import in Stage 1 (rosters are built via on-the-spot registration on Day 1).
- Full LMS, grading, or tuition/portal integration.

### Anti-Goals (Failure Conditions)
- **Never brick or alter school IDs:** Never write NDEF or sector data onto student cards used by campus gates or libraries.
- **No classroom Wi-Fi dependency:** Attendance scanning and on-the-spot registration must never fail or stall due to missing internet.
- **No duplicate attendance rows:** Accidental double-taps within the same session must be debounced and flagged without inserting duplicates.
- **No unauthorized role switching:** Students must not be able to enter Professor Mode, modify `attendance_logs`, or approve UIDs without the professor's PIN/login.
- **No silent UID hijacking:** Remote student self-registration must never overwrite an already-verified UID binding without explicit professor confirmation.

## 4. Constraints & Preferences
- **Tech Stack:** Plain Flutter & Dart (no heavy architecture frameworks).
  - NFC (Android): `nfc_manager` (wrapped behind an abstract `NfcScannerService` with a `MockNfcService` for emulator/UI testing).
  - Local Storage: `sqflite`, `path`, `uuid`, `flutter_secure_storage` (for Professor PIN hash).
  - Digital ID QR (Stage 1 fallback): `qr_flutter`, `mobile_scanner`, `crypto` (HMAC-SHA256).
  - PDF & Sharing: `pdf`, `printing`, `path_provider`, `share_plus`.
  - Feedback: `HapticFeedback` + lightweight chime audio (`audioplayers` or system feedback).
  - Stage 2 Cloud: `connectivity_plus`, `cloud_firestore` (or `supabase_flutter` behind an abstract `SyncService`), `google_sign_in` + `googleapis` (Drive API `drive.file` scope).
- **Hardware Verified (2026-11-17):** School ID reports `NfcA`, `MifareClassic`, `NdefFormatable` with a static serial number across 3 consecutive taps.
- **UI & Code Guidelines:** Clean, minimal, soft friendly cards/pills, light & dark system theme, mobile-first accessible contrast, smooth subtle feedback; direct, maintainable Dart code without slop comments.

## 5. System Architecture & Functional Specification

### 5.1 Role Separation & Onboarding Gate
- Single Flutter application (`TapTrack`).
- First-launch onboarding lets the user select **Student** or **Professor**:
  - **Professor Onboarding:** Enters `Full Name`, optional `Department/School Header`, and sets a **4-digit PIN** (stored as salted SHA-256 hash in `flutter_secure_storage`). Stage 2 upgrades/links this profile to authenticated cloud login.
  - **Student Onboarding:** Enters `Student No.`, `Full Name`, and `Program/Section` to generate their **Digital ID QR** (and optionally binds NFC UID if on an NFC-capable Android device in Stage 2).
- Switching from Student Mode to Professor Mode always prompts for the Professor PIN (Stage 1) or Professor Auth (Stage 2).

### 5.2 NFC Reader Layer (Read-Only UID)
- `NfcScannerService` exposes `Stream<String> get tagUidStream`, `bool get isNfcSupported`, `startSession()`, and `stopSession()`.
- **Builder Call — UID Normalization & Debounce:** On Android (`AndroidNfcService`), extract raw UID bytes from `nfca.identifier` (fallback `mifareclassic.identifier`) and normalize to uppercase colonless hex (e.g., `04A1B2C3`). Apply a 1.5-second per-UID in-memory cooldown so holding a card on the reader does not re-trigger rapidly.
- On iOS, `isNfcSupported` returns `false` for physical MIFARE Classic scanning; physical NFC tap controls are hidden/marked Android-only while Student Digital ID QR, attendance history, and PDF viewing remain usable.

### 5.3 Sync-Ready Local Data Model (`sqflite`)
Every synced table uses client-generated UUID v4 primary keys (`id`), `sync_status` (`pending` | `synced`), `updated_at` (ISO-8601 UTC), and nullable `deleted_at` (soft delete):

1. **`professors`**
   - `id` (TEXT PK), `full_name` (TEXT), `institution_name` (TEXT), `department_name` (TEXT), `auth_uid` (TEXT nullable, Stage 2), `sync_status`, `updated_at`, `deleted_at`
2. **`courses`**
   - `id` (TEXT PK), `professor_id` (TEXT FK), `join_code` (TEXT UNIQUE, 6-char uppercase), `code` (TEXT), `title` (TEXT), `section` (TEXT), `schedule_label` (TEXT), `default_grace_minutes` (INTEGER, default `15`), `sync_status`, `updated_at`, `deleted_at`
3. **`students`**
   - `id` (TEXT PK), `nfc_uid` (TEXT UNIQUE nullable), `student_no` (TEXT UNIQUE), `full_name` (TEXT), `program_section` (TEXT), `verification_status` (TEXT: `verified` | `pending`), `sync_status`, `updated_at`, `deleted_at`
4. **`enrollments`**
   - `id` (TEXT PK), `course_id` (TEXT FK), `student_id` (TEXT FK), `sync_status`, `updated_at`, `deleted_at`
   - Constraint: `UNIQUE(course_id, student_id)`
5. **`sessions`**
   - `id` (TEXT PK), `course_id` (TEXT FK), `professor_id` (TEXT FK), `started_at` (TEXT), `ended_at` (TEXT nullable), `grace_minutes` (INTEGER), `status` (TEXT: `active` | `closed`), `pdf_drive_uploaded` (INTEGER default `0`), `sync_status`, `updated_at`, `deleted_at`
6. **`attendance_logs`**
   - `id` (TEXT PK), `session_id` (TEXT FK), `student_id` (TEXT FK), `checked_in_at` (TEXT), `status` (TEXT: `present` | `late` | `absent` | `excused`), `method` (TEXT: `nfc` | `qr` | `manual`), `sync_status`, `updated_at`, `deleted_at`
   - Constraint: `UNIQUE(session_id, student_id)`
7. **`pending_registrations`** *(Builder Call — Stage 2 Conflict Staging Queue)*
   - `id` (TEXT PK), `course_id` (TEXT FK), `student_no` (TEXT), `full_name` (TEXT), `program_section` (TEXT), `nfc_uid` (TEXT nullable), `conflict_reason` (TEXT nullable: `duplicate_uid` | `duplicate_student_no` | `none`), `resolution_status` (TEXT: `pending` | `approved` | `rejected`), `created_at` (TEXT)
   - *Why:* Prevents incoming Stage 2 self-registrations from failing `students` `UNIQUE` constraints when colliding with existing verified records.

### 5.4 Core Classroom Flows (Stage 1)

#### Flow A: Rapid-Tap Class Session (Professor Mode)
1. Professor selects one of their Courses (`professor_id`) and taps **Start Session** (confirms or overrides `grace_minutes`).
2. Screen enters **Live Scanner Mode** (keeps screen awake; shows live `Present` / `Late` counters, recent tap feed, and buttons for `Scan QR`, `Manual Check-In`, and `End Session`).
3. When a card UID is read:
   - **Case 1 — Known student, enrolled in course, not yet logged in session:**
     - If `tapTime <= started_at + grace_minutes` -> `present`; else -> `late`.
     - Insert `attendance_logs` (`method: 'nfc'`).
     - UI flashes **Green** banner (`"Checked In • [Name] • [HH:mm] • On Time/Late"`), plays short chime, light haptic tap.
   - **Case 2 — Known student, already logged in session:**
     - Do not insert a row.
     - UI flashes **Amber** banner (`"Already checked in at [HH:mm]"`), double haptic buzz.
   - **Case 3 — Known student, NOT enrolled in this course:**
     - Show compact bottom sheet: `"[Name] ([Student No.]) isn't enrolled in [Course]. Enroll & check in?"` -> 1-tap confirm creates `enrollments` + `attendance_logs`.
   - **Case 4 — Unknown NFC UID:**
     - Pause scanner briefly, play neutral prompt tone, and open **Quick-Register Modal** pre-filled with the read-only `nfc_uid` chip.
     - Enter `Student No.`, `Full Name`, and `Program/Section` (defaults to course section).
     - On save: inserts `students` (`verification_status: 'verified'`), inserts `enrollments`, and immediately inserts `attendance_logs` (`method: 'nfc'`), then resumes scanning.

#### Flow B: Offline Digital ID QR Fallback (iOS & Forgotten IDs)
- **Student Digital ID Screen:** Available on both Android and iOS builds. Displays student profile and a QR code (`qr_flutter`) encoding JSON:
  `{"v":1,"sno":"<student_no>","name":"<full_name>","sec":"<section>","ts":<epoch_30s_bucket>,"sig":"<hmac_sha256_prefix>"}`
- QR regenerates automatically every 30 seconds offline; professor's `Scan QR` (`mobile_scanner`) validates the HMAC signature and accepts buckets within +/- 1 window (~60s tolerance for minor clock skew).
- **Builder Call — Offline QR Face-to-Face Verification:** Because Stage 1 works completely offline without prior cryptographic key provisioning, scanning a `student_no` that is not yet enrolled/verified in the professor's DB prompts a 1-tap professor confirmation (`"Verify & Check In: [Full Name] ([Student No.])?"`) so the professor visually confirms the student standing in front of them before creating the `students` / `enrollments` record.

#### Flow C: End Session & Manual Override
- Tapping **End Session** prompts confirmation, sets `ended_at = now` and `status = 'closed'`, and bulk-inserts `absent` rows for every enrolled student in the course who has no log for that session. (Day 1 builds the roster as students tap; Day 2+ tracks absents automatically.)
- Professor can tap any student row to toggle `present` / `late` / `excused` / `absent` (manual check-in/override sets `method: 'manual'`).

#### Flow D: Prototype School-Template PDF Export (The Twist)
- Available immediately after ending a session and from Past Sessions history.
- Generates an A4 Portrait PDF (`pdf` package) using a clean prototype college attendance sheet layout:
  - **Header:** Editable Institution Name & Department (from Professor Settings), Document Title (`CLASS ATTENDANCE SHEET`), Course Code & Title, Section, Schedule, Session Date & Time Window, Instructor Name, Course Join Code.
  - **Student Table:** `#`, `Student No.`, `Student Name` (sorted alphabetically), `Time In`, `Method` (`NFC` / `QR` / `Manual`), `Status` (`Present` / `Late` / `Absent` / `Excused`).
  - **Summary Footer:** Totals for `Enrolled`, `Present`, `Late`, `Absent`, `Excused`, `Generated At` timestamp, and `Instructor Signature` line.
- Previewed inline with `printing` and exported via system Share Sheet / local storage (`share_plus`).

### 5.5 Stage 2: Cloud Sync, Student Self-Registration & Google Drive Backup
- **Two Separate Cloud Roles (abstracted behind `SyncService`):**
  1. **Structured Sync (BaaS — Firebase Firestore or Supabase):**
     - Partitioned by `professor_id` and `course_id` (via course `join_code`) so professors only pull their own courses, sessions, and enrolled students.
     - Pushes all local rows where `sync_status = 'pending'` when `connectivity_plus` detects internet (or on manual **Sync Now**).
     - Pulls student self-registrations for the professor's `join_code` into `pending_registrations`. Non-colliding entries can be approved in 1 tap (or batch-approved), while colliding `nfc_uid` / `student_no` entries require explicit professor review—never overwriting a `verified` student silently.
  2. **Google Drive PDF Archive (`google_sign_in` + `googleapis`):**
     - Used **strictly** for uploading finished PDF attendance sheets (`TapTrack/<Course - Section>/<YYYY-MM-DD_Session>.pdf`)—never for syncing raw SQLite/JSON files.
     - Tracks `pdf_drive_uploaded` flag per session so offline-exported PDFs auto-upload once online.

## 6. Future Recommendations (Out of Stage 1–2 Scope)
1. **iOS Native NFC via `NTAG213` Stickers (~₱4 each) or Upgraded ID Batches:** Enables native iPhone `CoreNFC` scanning (requires paid Apple Developer NFC entitlement). Because existing IDs use 13.56 MHz `MIFARE Classic`, `NTAG213` stickers placed directly over the card's copper antenna coil cause RF collision—use anti-metal/shielded stickers positioned off-coil (e.g., on an ID case/lanyard) or upgrade future ID batches to NTAG/MIFARE DESFire.
2. **External Portable NFC Reader (BLE / USB-C):** Pairing an external reader (e.g., ACS ACR1255U-J1) allows an iOS-only professor to scan legacy `MIFARE Classic` IDs without altering student cards.
3. **Batch Roster Import (CSV / Excel):** Allow professors to pre-load official class lists prior to Day 1.
