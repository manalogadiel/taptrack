# TapTrack v2 Overhaul — UI, Motion, Student Cloud Sync & Schediel Widget Plan

> **For agentic workers (`6.2 sol`):** REQUIRED: Before writing any code, load the required UI, motion, and anti-slop skills listed in Section 1, and inspect `manalogadiel/schediel` for the Week View and Android Home Screen Widget implementations.

## 1. Required Skills to Load First
Read these `SKILL.md` files before touching any UI or animation code:
- `C:\Users\Diel\.gemini\config\skills\emil-design-eng\SKILL.md` — Emil Kowalski's UI polish, spring animations, optical alignment, and invisible details.
- `C:\Users\Diel\.gemini\config\skills\design-motion-principles\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\interfaces-that-feel\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\make-interfaces-feel-better\SKILL.md` — purposeful motion, tactile feedback, and state transitions.
- `C:\Users\Diel\.gemini\config\skills\antislop\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\antislop-ui\SKILL.md` — eliminate generic AI dark-mode clichés and verbose copy.
- `C:\Users\Diel\.gemini\config\skills\better-ui\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\better-typography\SKILL.md` — hierarchy, SF Pro Display optical sizing, and surface craft.
- `C:\Users\Diel\.gemini\config\skills\impeccable\SKILL.md` & `C:\Users\Diel\.gemini\config\skills\apple-design\SKILL.md` — visual restraint and hardware-grade polish.

---

## 2. Architectural & Feature Revisions

### Task 1: Richer Dark Mode Palette, Brand Mark & De-bloated Copy
- **Files:**
  - Modify: `lib/core/theme/app_theme.dart`
  - Create: `lib/ui/widgets/taptrack_brand_mark.dart`
- **Changes:**
  - Replace generic flat dark grays with a deep, layered carbon-indigo dark palette (`#06070B` base canvas, `#0D1017` primary surface, `#131824` elevated cards, `#1A2030` highest surface, subtle top-edge specular gradient luminance without hard 1px borders).
  - Keep **SF Pro Display** (`SFProDisplay`) across all typography with tight letter-spacing and tabular numerals.
  - Create a custom vector `TapTrackBrandMark` (minimalist geometric card + contactless wave) for the selector screen and headers.
  - Strip all verbose subtitles, helper paragraphs, and wordy empty states across every screen down to concise 1–3 word labels.

### Task 2: Redesigned Account Selector, Strict Role Separation & Offline Saved-Profile Logout
- **Files:**
  - Modify: `lib/services/auth/pin_lock_service.dart`
  - Modify: `lib/data/repositories/taptrack_repository.dart`
  - Modify: `lib/ui/screens/onboarding_screen.dart`
  - Modify: `lib/ui/screens/settings_screen.dart`
  - Modify: `lib/main.dart`
- **Changes:**
  - **Strict QR Role Boundary:** Professor Mode **cannot** generate or display a Student Digital ID QR code. Only Student Mode can generate a student check-in QR. Remove `"Switch to Student Digital ID"` from Professor `SettingsScreen`.
  - **Offline Logout (Keep Profile Saved):** Add `logoutSessionOnly()` to `PinLockService` (clears active session role/profile ID **without** deleting the stored PIN hash or SQLite `professors` / `students` rows). Add a **Log Out** button in `SettingsScreen` (both Professor and Student modes) that returns to the Account Selector while keeping all profiles saved offline on-device.
  - **Sleek Account Selector (`OnboardingScreen`):**
    - Display saved local Professor and Student profiles as instant one-tap cards at the top (tapping a saved Professor card prompts the 4-digit PIN via `PinPromptDialog`; tapping a saved Student card enters Student Mode directly).
    - Provide clean minimal triggers below to register a new Professor or Student profile.

### Task 3: Icon-Only Bottom Navigation Bar (No PDFs Tab, Scanner on Right)
- **Files:**
  - Modify: `lib/ui/widgets/floating_bottom_nav.dart`
  - Modify: `lib/ui/shell/main_shell.dart`
  - Delete or repurpose: `lib/ui/screens/pdfs_screen.dart` (move PDF viewing into Course Folder / Session flow)
- **Changes:**
  - Remove the standalone `PDFs` tab and remove all text labels from the bottom navigation bar.
  - **Professor Nav Layout:** Translucent frosted pill on the left/center containing **3 icon-only tabs** (`Home` icon, `Schedule` icon, `Settings` icon) with a smooth spring-animated active pill/indicator (`emil-design-eng`), and the prominent circular Cobalt **NFC Scanner button positioned on the RIGHT side** of the dock.
  - **Student Nav Layout:** Icon-only dock with `Schedule` icon, `My ID` (QR + NFC self-registration) icon, and `Settings` icon.

### Task 4: Scanner Screen Overhaul — Modern `NFC | QR` Sliding Selector, In-Place QR Viewfinder with Ambient Glow, Explicit NFC Readiness & 3D Glossy Card
- **Files:**
  - Modify: `lib/services/nfc/nfc_scanner_service.dart`
  - Modify: `lib/ui/widgets/pvc_id_card_3d.dart`
  - Modify: `lib/ui/screens/scanner_screen.dart`
- **Changes:**
  1. **Modern Sliding Mode Selector (`NFC` | `QR`) at Top:**
     - Add a sleek spring-animated segmented sliding pill (`NFC` | `QR`) near the top of `ScannerScreen` (above the center stage).
     - Remove the bottom `QR` button (leaving a clean bare icon+label `Manual` button above the primary `End Session` pill).
  2. **In-Place Center Stage (`NFC` Card vs. `QR` Camera Viewfinder with Shared Ambient Glow):**
     - When **`NFC`** is selected: Center stage displays the **3D Glossy PVC ID Card** (`PvcIdCard3D`).
     - When **`QR`** is selected: The entire center stage smoothly morphs (`AnimatedSwitcher` with spring scale + fade) into an **in-place rounded `MobileScanner` camera viewfinder** (not a modal bottom sheet) wrapped in the **exact same animated breathing/pass/fail ambient light glow halo** (`#3B82F6` blue waiting, `#22C55E` green valid scan, `#F59E0B` amber late, `#EF4444` red invalid/expired QR).
  3. **Explicit NFC Readiness Status (Never Show `"Waiting for ID tap..."` When NFC is Off/Unavailable):**
     - Expose full hardware state from `NfcScannerService`: `NfcHardwareState { enabled, disabled, unsupported }` (mapped from `NfcManager.instance.checkAvailability()`), plus a `"Recheck"` action.
     - In `NFC` mode:
       - If `enabled`: Blue breathing dot + `"Ready — Tap ID Card"`.
       - If `disabled`: Amber/Red dot + `"NFC is Off — Enable NFC or switch to QR"` + quick `"Switch to QR"` / `"Recheck"` action (do **not** show `"Waiting for ID tap..."`).
       - If `unsupported`: Amber/Muted dot + `"NFC Unavailable on this device"` (and offer one-tap switch to `QR` mode).
     - In `QR` mode: Blue breathing dot + `"Ready — Align Student QR"`.
  4. **3D Glossy PVC ID Card (`PvcIdCard3D`):**
     - **Replace Person Photo with Glowing Vector Silhouette:** Remove `student_id_portrait.jpg`; draw a clean vector head-and-shoulders silhouette (`CustomPainter`) whose fill and rim glow in the active status color (`blue` waiting, `green` present, `amber` late, `red` error).
     - **Animated Breathing & Pulse Glow:** Drive both the outer card halo (and QR frame halo) and the silhouette glow with a continuous breathing `AnimationController` (soft sine pulse while waiting; spring flare on scan/error).
     - **Glossy Physical PVC Texture:** Layer a tilt-reactive specular highlight sweep and fine polycarbonate micro-grain over the card.
     - **Live Student Info on Card Face:** Dynamically cross-fade (`AnimatedSwitcher`) the name, program, QR code, and `ID No.` printed on the 3D card face to show the **latest tapped student's real `fullName`, `program`, and `srCode`**.

### Task 5: Student Mode (Schedule + NFC Self-Reg with `Section` + Cloud Sync) & Professor On-Device "Register Student" Button
- **Files:**
  - Modify: `lib/data/db/app_database.dart` & `lib/data/models/models.dart` (add `section` column to `students` and `pending_registrations`)
  - Create: `lib/services/sync/cloud_registration_sync_service.dart`
  - Modify: `lib/ui/widgets/quick_register_sheet.dart`
  - Modify: `lib/ui/screens/student_digital_id_screen.dart` -> Student Shell (`Schedule`, `My ID`, `Settings`)
  - Modify: `lib/ui/screens/home_screen.dart` & `lib/ui/screens/course_folder_screen.dart`
- **Changes:**
  - Add `section TEXT NOT NULL DEFAULT ''` to `students` and `pending_registrations` (e.g. `Sec A`, `CS-3101`).
  - **Student Mode Schedule + Self-Registration:** Student Mode includes the `Schedule` view (Today + Week) for their own classes, plus the `My ID` tab where only students can view their rotating HMAC QR code and tap their physical NFC school ID on their phone to register (`SR Code`, `Full Name`, `Program`, `Section`) and upload to cloud (`CloudRegistrationSyncService`).
  - **Professor Wi-Fi Auto-Pull:** When the Professor's device has Wi-Fi/internet, `CloudRegistrationSyncService` automatically pulls new cloud registrations into local SQLite `students` so they work offline.
  - **Professor On-Device "Register Student" Button:** Add a **`Register Student`** button in Professor Mode (on `HomeScreen` header/actions and inside `CourseFolderScreen` -> `Students`) that opens a registration sheet listening to the professor's NFC reader so a student can tap their ID card directly on the professor's phone, enter `SR Code`, `Full Name`, `Program`, and `Section`, and be saved/enrolled immediately on the professor's device.

### Task 6: Professor Per-Subject Student Selection by Section + Filtered In-App PDF Viewer
- **Files:**
  - Modify: `lib/data/repositories/taptrack_repository.dart`
  - Modify: `lib/ui/screens/course_folder_screen.dart`
  - Modify: `lib/services/pdf/attendance_pdf_service.dart`
  - Create: `lib/ui/screens/pdf_viewer_screen.dart`
- **Changes:**
  - **Enroll by Section / Student Picker:** Inside `CourseFolderScreen` -> `Students`, let the professor filter registered students by `section` and one-tap enroll a whole section or selected students into that subject so `Absent` students are accurately tracked against the full class list.
  - **PDF Status Filter (`Present` / `Late` / `Absent`):** Allow the professor to filter which attendance statuses are included in the PDF (`All`, `Present Only`, `Late Only`, `Absent Only`, or multi-select status chips).
  - **In-App PDF Viewer:** Create `PdfViewerScreen` using `PdfPreview` (`package:printing/printing.dart`) with the status filter bar at the top so the professor can inspect the generated A4 sheet inside the app before printing or sharing.

### Task 7: Schedule Week View (Ported from `manalogadiel/schediel`)
- **Files:**
  - Modify: `lib/ui/screens/schedule_screen.dart`
  - Create: `lib/ui/widgets/schedule_week_grid.dart` (modeled on `manalogadiel/schediel`'s `lib/features/schedules/presentation/week_screen.dart`)
- **Changes:**
  - Add a smooth `Today` | `Week` segmented toggle in `ScheduleScreen` (available in both Professor and Student modes).
  - Port the multi-day `Week` timetable grid from `manalogadiel/schediel`.

### Task 8: Android Home Screen Widget with One-Tap Professor NFC Scan (Ported from `manalogadiel/schediel`)
- **Files:**
  - Reference in `manalogadiel/schediel`: `android/app/src/main/kotlin/com/manalogadiel/schediel/widget/` & `lib/features/widgets/`
  - Create in `taptrack`:
    - `android/app/src/main/kotlin/dev/taptrack/taptrack/widget/TapTrackWidgetProvider.kt`
    - `android/app/src/main/res/layout/widget_taptrack_schedule.xml`
    - `android/app/src/main/res/xml/taptrack_widget_info.xml`
    - `lib/services/widget/home_widget_snapshot_service.dart`
  - Modify: `android/app/src/main/AndroidManifest.xml` & `lib/main.dart`
- **Changes:**
  - Port the Schediel Android home screen widget showing the current or upcoming class for both Student and Professor modes.
  - **Professor Mode One-Tap NFC Button:** On the right side of the current/upcoming subject card in the Android home screen widget (Professor Mode only), render an **NFC Scan icon button** that deep-links (`taptrack://scan?courseId=<id>`) straight into `ScannerScreen` for that subject in one tap.
