import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/screens/home_screen.dart';
import 'package:taptrack/ui/screens/onboarding_screen.dart';
import 'package:taptrack/ui/screens/pdfs_screen.dart';
import 'package:taptrack/ui/screens/scanner_screen.dart';
import 'package:taptrack/ui/screens/schedule_screen.dart';
import 'package:taptrack/ui/screens/settings_screen.dart';
import 'package:taptrack/ui/screens/student_digital_id_screen.dart';
import 'package:taptrack/ui/shell/main_shell.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await AppDatabase.openDefault();
  final repository = TapTrackRepository(database);
  final pinLockService = PinLockService();
  final nfcService = AndroidNfcService();

  runApp(
    TapTrackApp(
      repository: repository,
      pinLockService: pinLockService,
      nfcService: nfcService,
    ),
  );
}

/// Root TapTrack Flutter widget coordinating theme, PIN lock, and active mode.
class TapTrackApp extends StatefulWidget {
  const TapTrackApp({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.nfcService,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final NfcScannerService nfcService;

  @override
  State<TapTrackApp> createState() => _TapTrackAppState();
}

class _TapTrackAppState extends State<TapTrackApp> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _loading = true;
  AppRole? _role;
  Professor? _professor;
  Student? _student;

  @override
  void initState() {
    super.initState();
    _restoreState();
  }

  Future<void> _restoreState() async {
    final role = await widget.pinLockService.getActiveRole();
    final prof = await widget.repository.getActiveProfessor();
    Student? student;
    final profileId = await widget.pinLockService.getActiveProfileId();
    if (role == AppRole.student && profileId != null) {
      final rows = await widget.repository.db.raw.query(
        'students',
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [profileId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final r = rows.first;
        student = Student(
          id: r['id'] as String,
          srCode: r['sr_code'] as String,
          fullName: r['full_name'] as String,
          program: r['program'] as String,
          nfcUid: r['nfc_uid'] as String?,
          nfcUidHash: r['nfc_uid_hash'] as String?,
          createdAt: DateTime.parse(r['created_at'] as String),
          updatedAt: DateTime.parse(r['updated_at'] as String),
        );
      }
    }
    if (!mounted) return;
    setState(() {
      _role = role;
      _professor = prof;
      _student = student;
      _loading = false;
    });
  }

  Future<void> _launchScanner(BuildContext navContext, Course? course) async {
    final prof = _professor;
    if (prof == null || course == null) return;
    await Navigator.of(navContext).push(
      MaterialPageRoute<void>(
        builder: (_) => ScannerScreen(
          repository: widget.repository,
          professor: prof,
          course: course,
          nfcService: widget.nfcService,
        ),
      ),
    );
  }

  Future<void> _switchToStudentMode(BuildContext navContext) async {
    final existing = await widget.repository.findStudentBySrCode('00-00000');
    final demoStudent =
        existing ??
        await widget.repository.saveLocalStudentProfile(
          srCode: '00-00000',
          fullName: 'Juan A. Dela Cruz',
          program: 'BS Computer Science',
        );
    await widget.pinLockService.setActiveRole(AppRole.student);
    await widget.pinLockService.setActiveProfileId(demoStudent.id);
    if (!mounted) return;
    setState(() {
      _role = AppRole.student;
      _student = demoStudent;
    });
  }

  Future<void> _switchToProfessorMode(BuildContext navContext) async {
    final hasPin = await widget.pinLockService.hasPin();
    if (!hasPin || _professor == null) {
      await widget.pinLockService.clearSessionState();
      if (!mounted) return;
      setState(() => _role = null);
      return;
    }

    if (!navContext.mounted) return;
    final ok = await PinPromptDialog.verifyWithDialog(
      navContext,
      widget.pinLockService,
    );
    if (ok && mounted) {
      await widget.pinLockService.setActiveRole(AppRole.professor);
      setState(() => _role = AppRole.professor);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TapTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: Builder(
        builder: (homeContext) {
          if (_loading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (_role == AppRole.student && _student != null) {
            return StudentDigitalIdScreen(
              student: _student!,
              onSwitchToProfessor: () => _switchToProfessorMode(homeContext),
            );
          }

          if (_role == AppRole.professor && _professor != null) {
            final prof = _professor!;
            return MainShell(
              repository: widget.repository,
              pinLockService: widget.pinLockService,
              nfcService: widget.nfcService,
              professor: prof,
              onLaunchScanner: (c) => _launchScanner(homeContext, c),
              homeTabBuilder: (ctx, refresh, launch) => HomeScreen(
                repository: widget.repository,
                professor: prof,
                onCoursesChanged: refresh,
                onStartAttendance: (c) => launch(c),
              ),
              scheduleTabBuilder: (ctx, refresh, launch) => ScheduleScreen(
                repository: widget.repository,
                professor: prof,
                onScheduleChanged: refresh,
                onStartAttendance: (c) => launch(c),
              ),
              pdfsTabBuilder: (ctx, _) => PdfsScreen(
                repository: widget.repository,
                professor: prof,
              ),
              settingsTabBuilder: (ctx, _) => SettingsScreen(
                repository: widget.repository,
                pinLockService: widget.pinLockService,
                professor: prof,
                themeMode: _themeMode,
                onThemeModeChanged: (m) => setState(() => _themeMode = m),
                onSwitchToStudentMode: () => _switchToStudentMode(homeContext),
              ),
            );
          }

          return OnboardingScreen(
            repository: widget.repository,
            pinLockService: widget.pinLockService,
            onCompleted: (_, _) => _restoreState(),
          );
        },
      ),
    );
  }
}
