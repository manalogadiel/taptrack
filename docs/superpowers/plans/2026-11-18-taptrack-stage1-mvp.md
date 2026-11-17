# TapTrack Stage 1 MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the offline-first Stage 1 MVP of **TapTrack** in plain Flutter & Dart—delivering Android NFC school ID UID scanning with a 3D PVC ID glow interface, Mini-Schediel class scheduling, bento Course Folders storing generated school-template PDFs, and an offline rotating Digital ID QR fallback.

**Architecture:** Clean plain-Flutter layering without heavy frameworks: `sqflite` local-first database with sync-ready UUID v4 / `sync_status` / `updated_at` / `deleted_at` columns, abstract `NfcScannerService` (Android `nfc_manager` + `MockNfcService`), pure-Dart `QrTokenCodec` (HMAC-SHA256), `SchedielImportParser`, `AttendancePdfService` (`pdf` + `printing`), and borderless Obsidian + Cobalt UI screens anchored by a shared translucent floating bottom dock.

**Tech Stack:** Flutter 3.47.4, Dart 3.13.3, `sqflite`, `sqflite_common_ffi` (dev/test), `nfc_manager`, `qr_flutter`, `mobile_scanner`, `crypto`, `pdf`, `printing`, `path_provider`, `share_plus`, `flutter_secure_storage`, `uuid`.

**Spec:** [docs/superpowers/specs/2026-11-17-taptrack-design.md](../specs/2026-11-17-taptrack-design.md)

## Global Constraints

- Flutter 3.47.4 / Dart 3.13.3 (`pubspec.yaml` SDK constraint `^3.13.3`, plain Flutter & Dart with no heavy state-management frameworks).
- Target Android as the primary NFC scanning platform; read-only UID capture (`NfcA` / `MifareClassic`), never write or format NDEF on school IDs.
- Dark hero theme (`#090A0D` canvas, `#171922`/`#111218` gradient surfaces, `#3B82F6` cobalt accent) paired with a Light theme following `ThemeMode.system`.
- Zero visible border strokes on cards, pills, search bars, or the 3D PVC ID card; no `"Offline Ready"` text in UI chrome.
- Bare `<` back icon on scanner, bare `QR` / `Manual` icon+short-label secondary actions, single primary `End Session` white pill CTA, and uniform 4-tab + raised NFC floating bottom nav across main tabs.
- All synced SQLite tables must carry UUID v4 `id`, `sync_status`, `updated_at`, and `deleted_at` columns; `courses` carries `professor_id` and `join_code`; Professor Mode is gated behind a salted SHA-256 4-digit PIN.

## Review Focus

- **Rapid/duplicate NFC card taps in one session** -> `NfcScannerService` enforces a 1.5s per-UID cooldown, and `TapTrackRepository.recordTap` checks existing session logs + SQLite `UNIQUE(session_id, student_id)` returning an `alreadyCheckedIn` result with zero duplicate rows (pinned in Task 3 & Task 4 tests).
- **Malformed or non-MIFARE NFC tag payloads** -> `normalizeTagUid` safely extracts `nfca.identifier` or `mifareclassic.identifier` bytes and returns `null` without throwing on missing/empty payloads, keeping the scanner in `Retry` state (pinned in Task 4 tests).
- **Expired, skewed, or tampered offline Digital ID QR payloads** -> `QrTokenCodec` rejects invalid HMAC signatures, rejects timestamps outside +/-1 30-second bucket, and returns `null` cleanly on invalid JSON (pinned in Task 4 tests).
- **Malformed or duplicate Schediel schedule imports** -> `SchedielImportParser` validates weekday (`1..7`) and `HH:mm` windows, skips/reports invalid entries without crashing, and `TapTrackRepository` merges existing `code + section` pairs without creating duplicate Course Folders (pinned in Task 3 & Task 5 tests).
- **Closing a session with absent students & long names in PDF export** -> `closeSession` bulk-inserts `absent` rows for remaining enrolled students inside a single SQLite transaction, and `AttendancePdfService` renders valid non-empty A4 PDF bytes with accurate `Present / Late / Absent / Excused` tallies (pinned in Task 3 & Task 5 tests).

---

## File Map

- `pubspec.yaml` & `android/app/src/main/AndroidManifest.xml` — dependencies, bundled images (`assets/images/bsu_logo.jpg`, `campus_bg.jpg`, `student_id_portrait.jpg`), Android `NFC` + `CAMERA` permissions.
- `lib/core/theme/app_theme.dart` — Dark/Light `ThemeData`, color tokens, `FolderPalette` (`blue`, `coral`, `indigo`, `mint`), tabular numeral helper.
- `lib/core/utils/pin_hasher.dart` — Salted SHA-256 PIN hashing & constant-time verification.
- `lib/data/models/models.dart` — Immutable models (`Professor`, `Course`, `ScheduleItem`, `Student`, `SessionRecord`, `AttendanceLog`, `CourseOverviewRow`, `TapOutcome`).
- `lib/data/db/app_database.dart` — `sqflite` database initializer (v1 schema: all 8 tables + unique constraints + indexes).
- `lib/data/repositories/taptrack_repository.dart` — All local queries/transactions (onboarding, courses, schedules, quick-register, NFC/QR/manual check-in, session close, multi-subject Today's Overview).
- `lib/services/auth/pin_lock_service.dart` — Key-value storage abstraction + Professor PIN + active role persistence.
- `lib/services/nfc/nfc_scanner_service.dart` — `NfcScannerService`, `normalizeTagUid`, 1.5s cooldown filter, `AndroidNfcService`, `MockNfcService`.
- `lib/services/qr/qr_token_codec.dart` — Rotating offline HMAC-SHA256 Digital ID QR encode/decode/verify.
- `lib/services/schedule/schediel_import_parser.dart` — Schediel JSON & offline share-link snapshot parser.
- `lib/services/pdf/attendance_pdf_service.dart` — A4 prototype college attendance sheet PDF generator + local file persistence.
- `lib/ui/widgets/pvc_id_card_3d.dart` — 3D perspective BatStateU-style PVC ID card with official seal, campus backdrop, placeholder portrait, vertical gold EMV chip, PVC sheen/grain, and soft diffused blue/green/red edge glow.
- `lib/ui/widgets/floating_bottom_nav.dart` — Shared translucent 4-tab + raised cobalt NFC scan floating dock.
- `lib/ui/screens/onboarding_screen.dart` — Student vs. Professor setup.
- `lib/ui/screens/home_screen.dart` — Header, search, `2×2` Course Folders bento grid, multi-row Today's Overview.
- `lib/ui/screens/schedule_screen.dart` — Mini-Schediel week strip, cobalt `Next` class card (`Start Attendance`), `+ Import` modal, `Later Today` list.
- `lib/ui/screens/course_folder_screen.dart` — Course PDF archive, Enrolled Roster, Join Code, Start Session button.
- `lib/ui/screens/scanner_screen.dart` — Live NFC Scanner (bare `<` back, `Waiting`/`Scanned`/`Retry` dot, `PvcIdCard3D`, Quick-Register Modal, QR scanner modal, Manual check-in sheet, `End Session` PDF preview).
- `lib/ui/screens/pdfs_screen.dart`, `lib/ui/screens/settings_screen.dart`, `lib/ui/screens/student_digital_id_screen.dart`, `lib/ui/shell/main_shell.dart`.

---

### Task 1: Project Scaffold, Visual Assets & Android Manifest

**Files:**
- Create: `pubspec.yaml` (via `flutter create --org dev.taptrack --project-name taptrack .`)
- Copy: `assets/images/bsu_logo.jpg`, `assets/images/campus_bg.jpg`, `assets/images/student_id_portrait.jpg`
- Modify: `android/app/src/main/AndroidManifest.xml`
- Test: `test/widget_test.dart`

- [ ] **Step 1: Scaffold Flutter app & copy visual assets**
  Run inside `C:\Users\Diel\.gemini\antigravity\scratch\taptrack`:
  `flutter create --org dev.taptrack --project-name taptrack --platforms=android,ios .`
  Copy the 3 approved assets into `assets/images/` (`bsu_logo.jpg`, `campus_bg.jpg`, `student_id_portrait.jpg`).
- [ ] **Step 2: Configure `pubspec.yaml` dependencies & assets**
  Add `sqflite`, `path`, `uuid`, `crypto`, `nfc_manager`, `qr_flutter`, `mobile_scanner`, `pdf`, `printing`, `path_provider`, `share_plus`, `flutter_secure_storage`, plus `sqflite_common_ffi` under `dev_dependencies`, and declare `assets/images/` under `flutter: assets:`.
- [ ] **Step 3: Add Android NFC & Camera permissions in `AndroidManifest.xml`**
  Add `<uses-permission android:name="android.permission.NFC" />`, `<uses-permission android:name="android.permission.CAMERA" />`, and `<uses-feature android:name="android.hardware.nfc" android:required="false" />`.
- [ ] **Step 4: Run `flutter pub get && flutter analyze && flutter test`**
  Expected: `No issues found!` and baseline widget test passes.
- [ ] **Step 5: Commit**
  `git add -A && git commit -m "chore: scaffold TapTrack Flutter project, assets, and NFC permissions"`

---

### Task 2: Theme Tokens, Models & PIN Security Core

**Files:**
- Create: `lib/core/theme/app_theme.dart`
- Create: `lib/core/utils/pin_hasher.dart`
- Create: `lib/services/auth/pin_lock_service.dart`
- Create: `lib/data/models/models.dart`
- Test: `test/core/pin_hasher_test.dart`

**Interfaces:**
- Produces:
  - `AppTheme.dark()`, `AppTheme.light()`, `FolderColorToken` (`cobalt`, `coral`, `indigo`, `mint`)
  - `PinHasher.hashPin(String pin, {String? salt}) -> String`, `PinHasher.verifyPin(String pin, String storedHash) -> bool`
  - `PinLockService` (`setPin`, `verifyPin`, `hasPin`, `setActiveRole`, `getActiveRole`)
  - `Professor`, `Course`, `ScheduleItem`, `Student`, `SessionRecord`, `AttendanceLog`, `CourseOverviewRow`, `TapResult`

- [ ] **Step 1: Write failing test for `PinHasher` and `PinLockService`**
  Assert `hashPin('1234')` generates a salted `salt:digest` string, `verifyPin('1234', stored)` returns `true`, wrong PIN returns `false`, and non-4-digit PINs throw `ArgumentError`.
- [ ] **Step 2: Run `flutter test test/core/pin_hasher_test.dart`**
  Expected: FAIL (`pin_hasher.dart` not found).
- [ ] **Step 3: Implement `app_theme.dart`, `pin_hasher.dart`, `pin_lock_service.dart`, and `models.dart`**
- [ ] **Step 4: Run `flutter test test/core/pin_hasher_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/core lib/services/auth lib/data/models test/core && git commit -m "feat: add theme tokens, domain models, and salted PIN lock service"`

---

### Task 3: Sync-Ready SQLite Database & Repository

**Files:**
- Create: `lib/data/db/app_database.dart`
- Create: `lib/data/repositories/taptrack_repository.dart`
- Test: `test/data/taptrack_repository_test.dart`

**Interfaces:**
- Consumes: `models.dart`
- Produces:
  - `AppDatabase.openInMemory()` (for tests) and `AppDatabase.openDefault()`
  - `TapTrackRepository`:
    - `saveProfessor(Professor)`, `getActiveProfessor()`
    - `createCourse(Course)`, `listCoursesByProfessor(String professorId)`, `findCourseByCodeSection(...)`
    - `saveSchedules(List<ScheduleItem>)`, `listSchedulesForDay(String professorId, int dayOfWeek)`
    - `startSession({required String courseId, required String professorId, int? graceMinutes}) -> Future<SessionRecord>`
    - `recordNfcTap({required String sessionId, required String nfcUid, required DateTime tappedAt}) -> Future<TapResult>`
    - `registerAndCheckInNfc({required String sessionId, required String nfcUid, required String studentNo, required String fullName, required String programSection, required DateTime tappedAt}) -> Future<TapResult>`
    - `recordQrCheckIn(...)`, `recordManualCheckIn(...)`
    - `closeSession(String sessionId, {required String pdfPath}) -> Future<SessionSummary>`
    - `listTodayOverview(String professorId, DateTime day) -> Future<List<CourseOverviewRow>>`

- [ ] **Step 1: Write failing repository tests**
  Test against `sqflite_common_ffi` in-memory DB covering:
  - Creating professor + course + schedule (`dayOfWeek`), querying `listSchedulesForDay`.
  - Unknown UID tap returns `TapStatus.unregistered`; `registerAndCheckInNfc` inserts student (`verified`), enrollment, and `present`/`late` log.
  - Duplicate tap in the same session returns `TapStatus.alreadyCheckedIn` with count remaining `1` (pins Review Focus #1).
  - Tap after `graceMinutes` marks status `late`; `closeSession` bulk-inserts `absent` for unenrolled-absent students inside a transaction (pins Review Focus #5).
  - `listTodayOverview` returns multi-row summaries per subject/section.
- [ ] **Step 2: Run `flutter test test/data/taptrack_repository_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `AppDatabase` (all 8 tables + indexes) and `TapTrackRepository`**
- [ ] **Step 4: Run `flutter test test/data/taptrack_repository_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/data test/data && git commit -m "feat: implement sync-ready SQLite schema and TapTrack repository"`

---

### Task 4: Read-Only NFC Service & Offline Rotating QR Codec

**Files:**
- Create: `lib/services/nfc/nfc_scanner_service.dart`
- Create: `lib/services/qr/qr_token_codec.dart`
- Test: `test/services/nfc_and_qr_test.dart`

**Interfaces:**
- Produces:
  - `normalizeTagUid(Map<String, dynamic> tagData) -> String?`
  - `NfcScannerService` (`isNfcSupported`, `tagUidStream`, `startSession`, `stopSession`), `AndroidNfcService`, `MockNfcService`
  - `QrTokenCodec.encode({required String studentNo, required String fullName, required String section, required DateTime now}) -> String`
  - `QrTokenCodec.verify(String rawJson, {required DateTime now}) -> QrStudentPayload?`

- [ ] **Step 1: Write failing tests for UID normalization, cooldown, and QR HMAC verification**
  - Assert `normalizeTagUid` extracts `nfca.identifier` `[0x04, 0xa1, 0xb2, 0xc3]` -> `'04A1B2C3'`, falls back to `mifareclassic.identifier`, and returns `null` on missing/empty bytes (pins Review Focus #2).
  - Assert `MockNfcService` suppresses duplicate emissions of the same UID within 1.5s while emitting distinct UIDs immediately (pins Review Focus #1).
  - Assert `QrTokenCodec.verify` accepts current and +/-1 30s buckets, rejects expired (+/-2+ buckets), rejects tampered signatures, and returns `null` on malformed strings (pins Review Focus #3).
- [ ] **Step 2: Run `flutter test test/services/nfc_and_qr_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `NfcScannerService` and `QrTokenCodec`**
- [ ] **Step 4: Run `flutter test test/services/nfc_and_qr_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/services/nfc lib/services/qr test/services && git commit -m "feat: add read-only NFC UID scanner service and offline HMAC QR codec"`

---

### Task 5: Schediel Import Parser & School-Template PDF Service

**Files:**
- Create: `lib/services/schedule/schediel_import_parser.dart`
- Create: `lib/services/pdf/attendance_pdf_service.dart`
- Test: `test/services/import_and_pdf_test.dart`

**Interfaces:**
- Consumes: `models.dart`, `assets/images/bsu_logo.jpg`
- Produces:
  - `SchedielImportParser.parse(String rawInput) -> SchedielImportResult` (supports raw JSON array/object and `schediel://` / base64url offline snapshot links; reports skipped invalid items cleanly)
  - `AttendancePdfService.buildAttendancePdfBytes({required Course course, required Professor professor, required SessionRecord session, required List<SessionLogView> rows, Uint8List? logoBytes}) -> Future<Uint8List>`
  - `AttendancePdfService.saveSessionPdf(...) -> Future<String>`

- [ ] **Step 1: Write failing tests for `SchedielImportParser` and `AttendancePdfService`**
  - Assert parser extracts valid courses + weekday schedules from JSON and base64url offline snapshot, and safely skips entries with bad `HH:mm` or out-of-range days (pins Review Focus #4).
  - Assert `buildAttendancePdfBytes` returns valid PDF header bytes (`%PDF-`) for both empty and populated alphabetical rosters with long names and mixed `present`/`late`/`absent`/`excused` counts (pins Review Focus #5).
- [ ] **Step 2: Run `flutter test test/services/import_and_pdf_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `SchedielImportParser` and `AttendancePdfService`**
- [ ] **Step 4: Run `flutter test test/services/import_and_pdf_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/services/schedule lib/services/pdf test/services/import_and_pdf_test.dart && git commit -m "feat: add Schediel JSON/link schedule importer and prototype PDF generator"`

---

### Task 6: Onboarding, Student Digital ID QR & Shared Floating Nav Shell

**Files:**
- Create: `lib/ui/widgets/floating_bottom_nav.dart`
- Create: `lib/ui/screens/onboarding_screen.dart`
- Create: `lib/ui/screens/student_digital_id_screen.dart`
- Create: `lib/ui/widgets/pin_prompt_dialog.dart`
- Create: `lib/ui/shell/main_shell.dart`
- Test: `test/ui/onboarding_and_nav_test.dart`

**Interfaces:**
- Consumes: `PinLockService`, `QrTokenCodec`, `TapTrackRepository`
- Produces: `MainShell`, `FloatingBottomNav`, `OnboardingScreen`, `StudentDigitalIdScreen`, `PinPromptDialog`

- [ ] **Step 1: Write failing widget test for onboarding role gate & shared nav consistency**
  - Test Professor onboarding creates profile + PIN; Student onboarding shows rotating Digital ID QR; switching Student -> Professor prompts `PinPromptDialog` and blocks wrong PIN.
- [ ] **Step 2: Run `flutter test test/ui/onboarding_and_nav_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `FloatingBottomNav` (translucent pill + raised Cobalt NFC FAB), `OnboardingScreen`, `StudentDigitalIdScreen`, `PinPromptDialog`, and `MainShell`**
- [ ] **Step 4: Run `flutter test test/ui/onboarding_and_nav_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/ui/widgets lib/ui/screens/onboarding_screen.dart lib/ui/screens/student_digital_id_screen.dart lib/ui/shell test/ui/onboarding_and_nav_test.dart && git commit -m "feat: add onboarding, PIN role gate, Digital ID QR, and shared floating dock"`

---

### Task 7: Home Course Folders, Mini-Schediel Schedule, Course Folder Detail, PDFs & Settings

**Files:**
- Create: `lib/ui/screens/home_screen.dart`
- Create: `lib/ui/screens/schedule_screen.dart`
- Create: `lib/ui/screens/course_folder_screen.dart`
- Create: `lib/ui/screens/pdfs_screen.dart`
- Create: `lib/ui/screens/settings_screen.dart`
- Test: `test/ui/home_and_schedule_test.dart`

**Interfaces:**
- Consumes: `TapTrackRepository`, `SchedielImportParser`, `AttendancePdfService`

- [ ] **Step 1: Write failing widget tests for Home & Schedule**
  - Verify `HomeScreen` renders color-coded Course Folders (`cobalt`, `coral`, `indigo`, `mint`—zero borders, no `"Offline Ready"` text) and multi-row `Today's Overview` per course/section.
  - Verify `ScheduleScreen` renders week strip, cobalt `Next` card with `Start Attendance`, and imports a Schediel JSON payload via the `+ Import` sheet.
- [ ] **Step 2: Run `flutter test test/ui/home_and_schedule_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `HomeScreen`, `ScheduleScreen`, `CourseFolderScreen`, `PdfsScreen`, and `SettingsScreen`**
- [ ] **Step 4: Run `flutter test test/ui/home_and_schedule_test.dart && flutter analyze`**
  Expected: PASS.
- [ ] **Step 5: Commit**
  `git add lib/ui/screens test/ui/home_and_schedule_test.dart && git commit -m "feat: implement Home course folders, Mini-Schediel screen, and PDF archive views"`

---

### Task 8: 3D PVC ID Card, Live NFC Scanner Screen & End-to-End Wiring

**Files:**
- Create: `lib/ui/widgets/pvc_id_card_3d.dart`
- Create: `lib/ui/screens/scanner_screen.dart`
- Create: `lib/ui/widgets/quick_register_sheet.dart`
- Modify: `lib/main.dart`
- Test: `test/ui/scanner_screen_test.dart`

**Interfaces:**
- Consumes: `NfcScannerService`, `QrTokenCodec`, `TapTrackRepository`, `AttendancePdfService`

- [ ] **Step 1: Write failing widget test for `ScannerScreen` & `PvcIdCard3D`**
  - Verify bare `<` back icon, `Waiting` dot + plain label (no pill box), ghost `QR` & `Manual` icon+label actions, single `End Session` pill CTA.
  - Inject `MockNfcService`: emit unknown UID -> `QuickRegisterSheet` opens with UID pre-filled -> save -> transitions to `Scanned` green dot + student name/SR/time below card -> emit same UID again -> shows already-checked-in feedback without incrementing count.
- [ ] **Step 2: Run `flutter test test/ui/scanner_screen_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Implement `PvcIdCard3D` (perspective `Matrix4`, official BSU seal, campus backdrop, `Juan A. Dela Cruz` / `00-00000`, vertical gold chip, PVC sheen, soft diffused animated edge glow respecting `MediaQuery.disableAnimations`), `QuickRegisterSheet`, `ScannerScreen`, and `lib/main.dart`**
- [ ] **Step 4: Run full suite `flutter analyze && flutter test`**
  Expected: `No issues found!` and all unit + widget tests pass.
- [ ] **Step 5: Commit**
  `git add lib test && git commit -m "feat: add 3D PVC ID scanner, quick-register modal, and wire TapTrack MVP"`
