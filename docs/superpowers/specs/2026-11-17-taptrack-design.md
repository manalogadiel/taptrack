---
created: 2026-11-17
updated: 2026-11-18
type: resource
aliases: ["TapTrack Design Spec"]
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
   - *Stage 1:* Complete offline Android Professor Scanner, multi-professor profile + 4-digit PIN gate, Mini-Schediel weekly class schedule (with offline JSON/Schediel share-link import + one-tap `Start Attendance`), bento Course Folders storing each section's PDFs, Quick-Register Modal, Manual Check-In, Offline Rotating Digital ID QR fallback, and Prototype School-Template PDF Export backed by a sync-ready SQLite database.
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
- Mini-Schediel schedule view (importable via Schediel JSON/offline share link or manual entry) with one-tap **Start Attendance** on active/upcoming classes.
- Course/Section Folders on Home organizing each handled section's stored attendance PDFs and enrolled roster.
- Multi-professor ready data model (`professor_id` ownership, course `join_code`) with single-app role separation (Student vs. Professor gated behind a 4-digit PIN in Stage 1 / login in Stage 2).
- Automatic attendance states (`Present`, `Late`, `Absent`, `Excused`) derived from session start time and configurable grace period.
- One-tap generation of an A4 prototype PDF matching a standard college attendance sheet layout with editable institution header + official university seal.
- Sync-ready local SQLite schema (`uuid`, `sync_status`, `updated_at`, `deleted_at`) so Stage 2 cloud sync and student self-registration attach cleanly.
- Lightweight offline rotating Digital ID QR fallback (for iPhone classmates or students who forgot their physical ID).

### Non-Goals
- Writing, formatting, or authenticating MIFARE sectors on school IDs.
- Native iOS `MIFARE Classic` NFC scanning (blocked by Apple `CoreNFC`; documented under Future Recommendations).
- Pre-session CSV/Excel batch roster import or ML Kit COR screenshot OCR in Stage 1 (rosters build via on-the-spot registration on Day 1; schedule import uses lightweight JSON/Schediel links in Stage 1).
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
- **Bundled Visual Assets:**
  - `assets/images/bsu_logo.jpg` — Official Batangas State University seal (used on the 3D PVC scanner card header/watermark and Attendance PDF header).
  - `assets/images/campus_bg.jpg` — Sunlit campus plaza backdrop for the 3D PVC scanner card.
  - `assets/images/student_id_portrait.jpg` — Placeholder portrait for `Juan A. Dela Cruz` (`ID No. 00-00000`).

## 5. UI & Interaction Design Specification (Locked v15)

### 5.1 Visual Language & Color System
- **Theme Mode (Builder Call):** Dark mode (`#090A0D` canvas) as the primary hero look, paired with a clean Light theme following system settings (`ThemeMode.system`).
- **Borderless Surfaces:** Zero border strokes/outlines on cards, search bars, chips, or navigation—depth comes from surface contrast, soft ambient shadows, and translucent frosted materials (`BackdropFilter` blur).
- **Course Folder Bento Palette:** Featured active folder uses a vivid Cobalt Blue gradient (`#60A5FA` → `#3B82F6` → `#1D4ED8`); peer subject folders use soft accent-tinted dark radial gradients (coral `#FB7185`, indigo `#A5B4FC`, mint `#6EE7B7` over `#191A22` → `#111216`) with circular top-right `↗` buttons.
- **Consistent Floating Bottom Shell:** 4-tab + center raised circular Cobalt NFC Scan button (`Home`, `Schedule`, `[NFC]`, `PDFs`, `Settings`) inside a translucent pill dock, identical across all main tabs.
- **No `"Offline Ready"` Labels & No Pill Clutter:** Never display technical connectivity badges like `"Offline Ready"` in chrome; use bare `<` back chevrons, bare icon + short label secondary actions (`QR`, `Manual`), and a single filled primary pill CTA (`End Session`).

### 5.2 Core Screens
1. **Home (Course Folders + Multi-Subject Overview):**
   - Greeting header (`Welcome back`, Professor Name, bare Help/Alerts icons), borderless pill search bar, `2×2` (or responsive 2-column) Course Folders bento grid showing course/section + PDF count, and **Today's Overview** displaying multiple compact rows (one per course & section with sessions today, using tiny `6px` status dots + neutral labels + bold tabular numbers).
2. **Schedule (Mini-Schediel):**
   - Date header (`Tuesday • Today`, `November 17`) with bare `+ Import` icon action (supports Schediel JSON / offline share link import + manual schedule entry).
   - Borderless 7-day week strip with cobalt active day glow and schedule dot indicators.
   - Cobalt-slate translucent `Next` class card featuring a single **`Start Attendance`** white pill CTA (`▶` optically centered in dark circle), plus quiet `Later Today` rows below.
3. **Course Folder Detail:**
   - Lists all saved session PDFs for that course/section (tap to preview/print/share), **Enrolled Roster** tab, course `join_code`, and **Start New Attendance Session**.
4. **Live NFC Scanner (3D PVC ID + Soft Edge Glow):**
   - Minimal top bar: bare `<` back icon, centered `Course • Section`, quiet tabular count (`24 / 38`).
   - Minimal status indicator directly above card: colored `9px` dot + plain text (`Waiting` in blue, `Scanned` in green, `Retry` in red)—no container pill.
   - Centerpiece: **3D perspective-tilted BatStateU-style PVC ID card** (`Transform` with `Matrix4` perspective + `rotateX`/`rotateY`), featuring official BSU seal, full campus backdrop + watermark, centered placeholder portrait (`Juan A. Dela Cruz`, `BS Computer Science`, `ID No. 00-00000`), vertical brushed-gold EMV smart chip, QR glyph, footer URL, subtle PVC surface sheen & texture, and a **soft diffused radial glow** behind the card edges (`blue` waiting → critically-damped spring settle to `green` on scan, or `red` on retry).
   - **Builder Call — 3D Card Face on Tap:** Card keeps the clean placeholder identity (`Juan A. Dela Cruz` / `00-00000`) as the visual scanner target while the tapped student's real **Full Name, SR Code, and Timestamp** appear cleanly directly underneath the card (`Juan A. Dela Cruz • 00-00000 • 8:34 AM`).
   - Bottom controls: centered bare icon + short label actions (`QR`, `Manual`) above one white primary pill (`End Session` with check icon).

## 6. System Architecture & Data Model

### 6.1 Role Separation & Onboarding Gate
- Single Flutter application (`TapTrack`).
- First-launch onboarding lets the user select **Student** or **Professor**:
  - **Professor Onboarding:** Enters `Full Name`, optional `Department/School Header`, and sets a **4-digit PIN** (stored as salted SHA-256 hash in `flutter_secure_storage`). Stage 2 upgrades/links this profile to authenticated cloud login.
  - **Student Onboarding:** Enters `Student No.`, `Full Name`, and `Program/Section` to generate their **Digital ID QR**.
- Switching from Student Mode to Professor Mode always prompts for the Professor PIN (Stage 1) or Professor Auth (Stage 2).

### 6.2 NFC Reader Layer (Read-Only UID)
- `NfcScannerService` exposes `Stream<String> get tagUidStream`, `bool get isNfcSupported`, `startSession()`, and `stopSession()`.
- **Builder Call — UID Normalization & Debounce:** On Android (`AndroidNfcService`), extract raw UID bytes from `nfca.identifier` (fallback `mifareclassic.identifier`) and normalize to uppercase colonless hex (e.g., `04A1B2C3`). Apply a 1.5-second per-UID in-memory cooldown so holding a card on the reader does not re-trigger rapidly.
- On iOS, `isNfcSupported` returns `false` for physical MIFARE Classic scanning; physical NFC tap controls are hidden/disabled while Student Digital ID QR, attendance history, and PDF viewing remain usable.

### 6.3 Sync-Ready Local Data Model (`sqflite`)
Every synced table uses client-generated UUID v4 primary keys (`id`), `sync_status` (`pending` | `synced`), `updated_at` (ISO-8601 UTC), and nullable `deleted_at` (soft delete):

1. **`professors`** — `id`, `full_name`, `institution_name`, `department_name`, `auth_uid`, `sync_status`, `updated_at`, `deleted_at`
2. **`courses`** — `id`, `professor_id`, `join_code` (`UNIQUE`), `code`, `title`, `section`, `room`, `color_token`, `default_grace_minutes` (`15`), `sync_status`, `updated_at`, `deleted_at`
3. **`schedules`** — `id`, `course_id`, `day_of_week` (`1..7`), `start_minutes` (`0..1439`), `end_minutes` (`0..1439`), `room`, `sync_status`, `updated_at`, `deleted_at`
4. **`students`** — `id`, `nfc_uid` (`UNIQUE` nullable), `student_no` (`UNIQUE`), `full_name`, `program_section`, `verification_status` (`verified` | `pending`), `sync_status`, `updated_at`, `deleted_at`
5. **`enrollments`** — `id`, `course_id`, `student_id`, `sync_status`, `updated_at`, `deleted_at` (`UNIQUE(course_id, student_id)`)
6. **`sessions`** — `id`, `course_id`, `professor_id`, `started_at`, `ended_at`, `grace_minutes`, `status` (`active` | `closed`), `pdf_path` (nullable), `pdf_drive_uploaded` (`0`), `sync_status`, `updated_at`, `deleted_at`
7. **`attendance_logs`** — `id`, `session_id`, `student_id`, `checked_in_at`, `status` (`present` | `late` | `absent` | `excused`), `method` (`nfc` | `qr` | `manual`), `sync_status`, `updated_at`, `deleted_at` (`UNIQUE(session_id, student_id)`)
8. **`pending_registrations`** — `id`, `course_id`, `student_no`, `full_name`, `program_section`, `nfc_uid`, `conflict_reason`, `resolution_status`, `created_at`

### 6.4 Core Classroom Flows (Stage 1)
- **Flow A (NFC Tap):** Known enrolled student -> compute `present` (`tap <= started_at + grace`) or `late`, log `attendance_logs`, flash green aura + chime + haptic. Already logged -> subtle amber notice, no duplicate. Known not enrolled -> 1-tap enroll & check in sheet. Unknown UID -> **Quick-Register Modal** pre-filled with read-only `nfc_uid` -> saves `students` + `enrollments` + `attendance_logs`.
- **Flow B (Offline Digital ID QR Fallback):** Student screen generates 30s rotating HMAC-SHA256 QR (`qr_flutter`). Professor `QR` action (`mobile_scanner`) validates HMAC & +/-1 window; unknown `student_no` prompts 1-tap face-to-face verification before saving.
- **Flow C (End Session & Manual Override):** Prompts confirmation, closes session, bulk-inserts `absent` for remaining enrolled students, and generates/saves the session PDF into the course folder (`pdf_path`).
- **Flow D (Prototype School-Template PDF):** A4 Portrait PDF (`pdf` + `printing`) with BSU seal/editable school header, course/section/schedule/date/instructor metadata, alphabetical student table (`#`, `SR Code / Student No.`, `Student Name`, `Time In`, `Method`, `Status`), summary tally footer, and Instructor signature line.
- **Flow E (Mini-Schediel Import — Builder Call):** Stage 1 imports schedules from pasted/scanned **Schediel JSON / offline share snapshot** (or manual entry), creating/linking `courses` + `schedules` records ready for **Start Attendance**.

### 6.5 Stage 2: Cloud Sync, Student Self-Registration & Google Drive Backup
- Abstracted behind `SyncService` (Firebase Firestore or Supabase, partitioned by `professor_id` / `join_code`) + `GoogleDriveService` (`google_sign_in` + `googleapis` `drive.file` scope strictly for archiving finished PDFs).

## 7. Future Recommendations (Out of Stage 1–2 Scope)
1. **iOS Native NFC via `NTAG213` Stickers (~₱4 each) or Upgraded ID Batches:** Requires paid Apple Developer NFC entitlement; use off-coil/shielded stickers to prevent 13.56 MHz RF collision with MIFARE Classic cards.
2. **External Portable NFC Reader (BLE / USB-C):** Enables iOS-only professors to scan legacy `MIFARE Classic` IDs without altering cards.
3. **Batch Roster Import (CSV / Excel) & COR Screenshot OCR:** Optional Stage 2/Future enhancements.
