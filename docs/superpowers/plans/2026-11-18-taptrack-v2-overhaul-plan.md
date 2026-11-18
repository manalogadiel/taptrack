# TapTrack v2 Overhaul — UI, Motion, Student Cloud Sync & Schediel Widget Plan

> **For agentic workers (`6.2 sol`):** REQUIRED: Before writing any code, load the required UI, motion, and anti-slop skills listed in Section 1, and inspect `manalogadiel/schediel` for the Week View and Android Home Screen Widget implementations.

## 1. Required Skills to Load First
Read these `SKILL.md` files before touching any UI or animation code:
- `C:\Users\Diel\.gemini\config\skills\emil-design-eng\SKILL.md` — Emil Kowalski's UI polish, spring animations, optical alignment, and invisible details.
- `C:\Users\Diel\.gemini\config\skills\design-motion-principles\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\interfaces-that-feel\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\make-interfaces-feel-better\SKILL.md` — purposeful motion, tactile feedback, and state transitions.
- `C:\Users\Diel\.gemini\config\skills\antislop\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\antislop-ui\SKILL.md` — eliminate generic AI dark-mode clichés and verbose copy.
- `C:\Users\Diel\.gemini\config\skills\better-ui\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\better-typography\SKILL.md` — hierarchy, SF Pro Display optical sizing, and surface craft.

---

## 2. Architectural & Feature Revisions

### Task 1: Richer Dark Mode Palette, Brand Mark & De-bloated Copy
- **Files:**
  - Modify: `lib/core/theme/app_theme.dart`
  - Create: `lib/ui/widgets/taptrack_brand_mark.dart`
- **Changes:**
  - Replace generic flat dark grays with a deep, layered carbon-indigo dark palette (e.g., `#06070B` base canvas, `#0D1017` primary surface, `#131824` elevated cards, `#1A2030` highest surface, subtle top-edge specular gradient luminance without hard 1px borders).
  - Keep **SF Pro Display** (`SFProDisplay`) across all typography with tight letter-spacing and tabular numerals.
  - Create a custom vector `TapTrackBrandMark` (minimalist geometric card + contactless wave) for the selector screen and headers.
  - Strip all verbose subtitles, helper paragraphs, and wordy empty states across every screen down to concise 1–3 word labels.

### Task 2: Redesigned Account Selector & Offline Saved-Profile Logout
- **Files:**
  - Modify: `lib/services/auth/pin_lock_service.dart`
  - Modify: `lib/data/repositories/taptrack_repository.dart`
  - Modify: `lib/ui/screens/onboarding_screen.dart`
  - Modify: `lib/ui/screens/settings_screen.dart`
  - Modify: `lib/main.dart`
- **Changes:**
  - Add `logoutSessionOnly()` to `PinLockService` (clears `activeRole` / `activeProfileId` in session state **without** deleting the stored PIN hash or SQLite `professors` / `students` rows).
  - Redesign `OnboardingScreen` into a sleek **Account Selector & Setup** screen:
    - If saved Professor or Student profiles already exist on the device, show them at the top as instant one-tap profile cards (tapping a saved Professor card prompts the 4-digit PIN via `PinPromptDialog`; tapping a saved Student card enters Student Mode directly).
    - Below saved profiles, provide clean minimal segmented/card triggers to add/edit a Professor or Student profile.
  - Add a **Log Out** button in `SettingsScreen` (both Professor and Student modes) that calls `logoutSessionOnly()` and returns to the Account Selector while keeping all profile and schedule data offline on-device.

### Task 3: Icon-Only Bottom Navigation Bar (No PDFs Tab, Scanner on Right)
- **Files:**
  - Modify: `lib/ui/widgets/floating_bottom_nav.dart`
  - Modify: `lib/ui/shell/main_shell.dart`
  - Delete or repurpose: `lib/ui/screens/pdfs_screen.dart` (move PDF viewing into Course Folder / Session flow)
- **Changes:**
  - Remove the standalone `PDFs` tab and remove all text labels from the bottom navigation bar.
  - **Professor Nav Layout:** Translucent frosted pill on the left/center containing **3 icon-only tabs** (`Home` icon, `Schedule` icon, `Settings` icon) with smooth spring-animated active indicator (`emil-design-eng`), and the prominent circular Cobalt **NFC Scanner button positioned on the RIGHT side** of the dock.
  - **Student Nav Layout:** Icon-only dock with `Schedule` icon, `My ID` (NFC self-registration + QR) icon, and `Settings` icon.

### Task 4: 3D Glossy PVC ID Card with Animated Glowing Silhouette & Live Tapped Text
- **Files:**
  - Modify: `lib/ui/widgets/pvc_id_card_3d.dart`
  - Modify: `lib/ui/screens/scanner_screen.dart`
- **Changes:**
  - **Replace Person Photo with Glowing Vector Silhouette:** Remove `student_id_portrait.jpg` from the ID card center box; draw a clean vector bust/head-and-shoulders silhouette (`CustomPainter`) whose fill/rim glows in the active status color (`#3B82F6` blue waiting, `#22C55E` emerald present, `#F59E0B` amber late, `#EF4444` crimson error/unregistered).
  - **Animated Breathing & Pulse Glow:** Drive the card's outer halo and silhouette glow with a smooth continuous breathing `AnimationController` (gentle sine pulse while waiting, energetic spring flare on scan/error).
  - **Glossy Physical PVC Texture:** Layer a tilt-reactive specular highlight band, diagonal polycarbonate sheen, and fine micro-grain texture over the card face.
  - **Live Student Info on Card Face:** Pass the latest scanned `Student?` into `PvcIdCard3D`. Smoothly cross-fade (`AnimatedSwitcher` with spring slide/fade) the card's crimson name band, program, QR data, and `ID No.` to display the **latest tapped student's real `fullName`, `program`, and `srCode`** (defaulting to `READY TO SCAN` / `Tap BatStateU ID` / `00-00000` before the first tap).

### Task 5: Student Mode — Personal Schedule, Section + NFC Self-Registration & Cloud Auto-Sync
- **Files:**
  - Modify: `lib/data/db/app_database.dart` & `lib/data/models/models.dart` (add `section` column to `students` and `pending_registrations`)
  - Create: `lib/services/sync/cloud_registration_sync_service.dart`
  - Modify: `lib/ui/screens/student_digital_id_screen.dart` -> expand into Student Shell (`Schedule` + `My ID & NFC Registration` + `Settings`)
- **Changes:**
  - Add `section TEXT NOT NULL DEFAULT ''` to `students` and `pending_registrations` (e.g., `CS-3101` or `Sec A`).
  - **Student Schedule:** Give Student Mode the same Schedule screen (Today + Week view + Schediel import) for the student's own classes.
  - **Student NFC Self-Registration:** In Student Mode (`My ID` tab), allow the student to tap their physical BatStateU ID card to their own phone via `AndroidNfcService` to capture its `nfcUid`, fill in `SR Code`, `Full Name`, `Program`, and **`Section`**, save locally, and queue to cloud (`CloudRegistrationSyncService`).
  - **Professor Wi-Fi Auto-Pull:** When the Professor app is online (Wi-Fi/mobile data), `CloudRegistrationSyncService` automatically pulls new `pending_registrations` from the cloud into local SQLite `students` (tagged by `section`), so they are ready for offline attendance immediately.

### Task 6: Professor Per-Subject Student Roster by Section + Filtered In-App PDF Viewer
- **Files:**
  - Modify: `lib/data/repositories/taptrack_repository.dart`
  - Modify: `lib/ui/screens/course_folder_screen.dart`
  - Modify: `lib/services/pdf/attendance_pdf_service.dart`
  - Create: `lib/ui/screens/pdf_viewer_screen.dart`
- **Changes:**
  - **Enroll by Section / Student Picker:** Inside `CourseFolderScreen` -> `Students`, let the professor filter/select registered students by their `section` (e.g. "Add all from Sec A" or multi-select students) to enroll them into the subject roster so `Absent` students are automatically tracked against the full roster.
  - **PDF Status Filter (`Present` / `Late` / `Absent`):** When viewing a session or exporting its PDF, allow the professor to filter which statuses to include (`All`, `Present Only`, `Late Only`, `Absent Only`, or custom toggle chips).
  - **In-App PDF Viewer:** Create `PdfViewerScreen` embedding `PdfPreview` (`package:printing/printing.dart`) with inline status filter chips at the top so the professor can visually inspect the exact generated A4 document inside the app before printing or sharing.

### Task 7: Schedule Week View (Ported from `manalogadiel/schediel`)
- **Files:**
  - Modify: `lib/ui/screens/schedule_screen.dart`
  - Create: `lib/ui/widgets/schedule_week_grid.dart` (modeled on `manalogadiel/schediel`'s `lib/features/schedules/presentation/week_screen.dart`)
- **Changes:**
  - Add a smooth `Today` | `Week` segmented toggle in `ScheduleScreen`.
  - Implement the multi-day `Week` timetable grid matching `manalogadiel/schediel` (`week_screen.dart`), showing color-coded subject blocks across days and hours; tapping a class block opens its details or starts attendance (Professor Mode).

### Task 8: Android Home Screen Widget with One-Tap Professor NFC Scan (Ported from `manalogadiel/schediel`)
- **Files:**
  - Reference in `manalogadiel/schediel`:
    - `android/app/src/main/kotlin/com/manalogadiel/schediel/widget/{ScheduleWidgetProvider,SnapshotReader,WidgetPlanner,WidgetRenderer}.kt`
    - `android/app/src/main/res/layout/widget_schedule*.xml` & `res/xml/schedule_widget_info.xml`
    - `lib/features/widgets/application/widget_snapshot_service.dart`
  - Create in `taptrack`:
    - `android/app/src/main/kotlin/dev/taptrack/taptrack/widget/TapTrackWidgetProvider.kt`
    - `android/app/src/main/res/layout/widget_taptrack_schedule.xml`
    - `android/app/src/main/res/xml/taptrack_widget_info.xml`
    - `lib/services/widget/home_widget_snapshot_service.dart`
  - Modify: `android/app/src/main/AndroidManifest.xml` & `lib/main.dart`
- **Changes:**
  - Port the Schediel home screen widget snapshot writer and Android `AppWidgetProvider` so users can pin the **TapTrack Schedule Widget** on their Android home screen showing their current or upcoming class.
  - **Professor Mode One-Tap NFC Button:** On the right side of the current/upcoming subject row in the home screen widget (when active role is `professor`), display a prominent **NFC Scan icon button** bound to a deep-link `PendingIntent` (`taptrack://scan?courseId=<id>`). Tapping that icon on the Android home screen opens TapTrack directly into `ScannerScreen` for that subject and begins NFC attendance recording immediately.
