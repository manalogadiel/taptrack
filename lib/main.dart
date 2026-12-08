import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/sync/cloud_registration_sync_service.dart';
import 'package:taptrack/services/widget/home_widget_snapshot_service.dart';
import 'package:taptrack/ui/screens/home_screen.dart';
import 'package:taptrack/ui/screens/scanner_screen.dart';
import 'package:taptrack/ui/screens/schedule_screen.dart';
import 'package:taptrack/ui/screens/select_account_screen.dart';
import 'package:taptrack/ui/screens/settings_screen.dart';
import 'package:taptrack/ui/screens/student_digital_id_screen.dart';
import 'package:taptrack/ui/screens/student_schedule_screen.dart';
import 'package:taptrack/ui/shell/main_shell.dart';
import 'package:taptrack/ui/widgets/floating_bottom_nav.dart';
import 'package:taptrack/ui/widgets/register_student.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final database = await AppDatabase.openDefault();
  final repository = TapTrackRepository(database);
  runApp(
    TapTrackApp(
      repository: repository,
      pinLockService: PinLockService(),
      nfcService: AndroidNfcService(),
      cloud: CloudRegistrationSyncService(repository),
    ),
  );
}

class TapTrackApp extends StatefulWidget {
  const TapTrackApp({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.nfcService,
    this.cloud,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final NfcScannerService nfcService;
  final CloudRegistrationSyncService? cloud;

  @override
  State<TapTrackApp> createState() => _TapTrackAppState();
}

class _TapTrackAppState extends State<TapTrackApp> with WidgetsBindingObserver {
  final _navigator = GlobalKey<NavigatorState>();
  final _widgetService = HomeWidgetSnapshotService();
  final _studentSchedules = ValueNotifier<List<ScheduleItem>>(const []);
  ThemeMode _themeMode = ThemeMode.system;
  bool _loading = true;
  Professor? _professor;
  Student? _student;
  Uint8List? _profilePhoto;
  NavTab _studentTab = NavTab.home;
  bool _scannerOpen = false;
  bool _syncing = false;
  bool _requestingProfessorAccess = false;
  bool _syncAgain = false;
  bool _foreground = true;
  Timer? _syncTimer;
  RegistrationSyncResult? _syncResult;
  int _registrationsReceived = 0;
  int _snapshotRequest = 0;
  String? get _profileId => _professor?.id ?? _student?.id;
  AppRole? get _role => _professor != null
      ? AppRole.professor
      : (_student == null ? null : AppRole.student);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _widgetService.listenForLinks(() => unawaited(_readWidgetLink()));
    unawaited(_restoreState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetService.stopListening();
    _studentSchedules.dispose();
    _syncTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      unawaited(_syncRegistrations());
      unawaited(_publishWidget());
      unawaited(_readWidgetLink());
    }
  }

  Future<void> _restoreState() async {
    await widget.pinLockService.migrateLegacyPin((hash) async {
      final legacyProfessor = await widget.repository.getActiveProfessor();
      if (legacyProfessor != null) {
        await widget.repository.updateProfessorPin(legacyProfessor.id, hash);
      }
    });
    final role = await widget.pinLockService.getActiveRole();
    final id = await widget.pinLockService.getActiveProfileId();
    final professor = role == AppRole.professor
        ? (id == null
              ? await widget.repository.getActiveProfessor()
              : await widget.repository.findProfessorById(id))
        : null;
    final student = role == AppRole.student && id != null
        ? await widget.repository.findStudentById(id)
        : null;
    if (student != null) await widget.repository.markStudentAccount(student.id);
    final profileId = professor?.id ?? student?.id;
    final photo = profileId == null
        ? null
        : await widget.repository.profilePhoto(profileId);
    if (!mounted) return;
    setState(() {
      _professor = professor;
      _student = student;
      _profilePhoto = photo;
      _loading = false;
    });
    _syncTimer?.cancel();
    if (_role != null && widget.cloud != null) {
      _syncTimer = Timer.periodic(const Duration(seconds: 45), (_) {
        if (_foreground) unawaited(_syncRegistrations());
      });
      unawaited(_syncRegistrations());
    }
    unawaited(_publishWidget());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_readWidgetLink());
    });
  }

  Future<void> _logout() async {
    await widget.pinLockService.logoutSessionOnly();
    if (!mounted) return;
    _syncTimer?.cancel();
    setState(() {
      _professor = null;
      _student = null;
      _profilePhoto = null;
      _studentTab = NavTab.home;
      _syncResult = null;
      _registrationsReceived = 0;
    });
    await _publishWidget();
  }

  Future<void> _syncRegistrations() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    final cloud = widget.cloud;
    final profile = _profileId;
    final role = _role;
    if (cloud == null || profile == null || role == null) return;
    bool current() => mounted && _role == role && _profileId == profile;
    _syncing = true;
    try {
      final result = await cloud.sync(
        role: role,
        profile: profile,
        isCurrent: current,
        onSchedulesChanged: () => unawaited(_publishWidget()),
        onDownloaded: (count) {
          if (count > 0 && current()) {
            setState(() => _registrationsReceived = count);
          }
        },
      );
      if (current() && result != _syncResult) {
        setState(() => _syncResult = result);
      }
    } catch (_) {
      if (current()) {
        setState(() => _syncResult = RegistrationSyncResult.needsAttention);
      }
    } finally {
      _syncing = false;
      if (_syncAgain) {
        _syncAgain = false;
        if (mounted) unawaited(_syncRegistrations());
      }
    }
  }

  Future<void> _publishWidget() async {
    final request = ++_snapshotRequest;
    final professor = _professor;
    final student = _student;
    final role = _role;
    final items = professor != null
        ? await widget.repository.listAllSchedules(professor.id)
        : student != null
        ? await widget.repository.listStudentSchedules(student.id)
        : const <ScheduleItem>[];
    if (mounted && request == _snapshotRequest) {
      _studentSchedules.value = student == null ? const [] : items;
      await _widgetService.publish(role, items);
    }
  }

  Future<void> _readWidgetLink() async {
    if (_loading || _navigator.currentState == null) return;
    final uri = await _widgetService.takeScanLink();
    if (uri?.scheme != 'taptrack' ||
        uri?.host != 'scan' ||
        _professor == null) {
      return;
    }
    final id = uri!.queryParameters['courseId'];
    if (id == null || id.isEmpty) return;
    final course = await widget.repository.findCourseById(id);
    if (mounted && course != null) await _launchScanner(course);
  }

  Future<void> _launchScanner(Course? course) async {
    final professor = _professor;
    if (_scannerOpen ||
        course == null ||
        professor == null ||
        course.professorId != professor.id) {
      return;
    }
    final navigator = _navigator.currentState;
    if (navigator == null) return;
    _scannerOpen = true;
    try {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ScannerScreen(
            repository: widget.repository,
            professor: professor,
            course: course,
            nfcService: widget.nfcService,
          ),
        ),
      );
    } finally {
      _scannerOpen = false;
    }
  }

  void _scheduleChanged() {
    unawaited(_publishWidget());
    unawaited(_syncRegistrations());
  }

  Future<void> _requestProfessorAccess(BuildContext context) async {
    final cloud = widget.cloud;
    final professor = _professor;
    if (_requestingProfessorAccess ||
        cloud == null ||
        !cloud.usesDeviceRegistration ||
        professor == null) {
      return;
    }
    setState(() => _requestingProfessorAccess = true);
    try {
      await cloud.requestProfessorAccess(professor.id, professor.name);
      if (mounted && _professor?.id == professor.id) {
        await _syncRegistrations();
      }
    } catch (_) {
      if (context.mounted && _professor?.id == professor.id) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t send the request. Try again online.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _requestingProfessorAccess = false);
    }
  }

  Widget _settings(BuildContext context) => SettingsScreen(
    repository: widget.repository,
    pinLockService: widget.pinLockService,
    professor: _professor,
    student: _student,
    themeMode: _themeMode,
    onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
    onLogout: _logout,
    cloud: widget.cloud,
    syncResult: _syncResult,
    registrationsReceived: _registrationsReceived,
    onCheckRegistrations: _syncRegistrations,
    onSyncChanged: _syncRegistrations,
    onRequestProfessorAccess: _requestingProfessorAccess
        ? null
        : () => _requestProfessorAccess(context),
    profilePhoto: _profilePhoto,
    onProfilePhotoChanged: (photo) => setState(() => _profilePhoto = photo),
    onRegisterId: () =>
        _registerCard(context, _student, editProfile: _student?.nfcUid != null),
  );

  Future<void> _registerCard(
    BuildContext context,
    Student? student, {
    bool editProfile = false,
  }) async {
    final saved = await registerStudent(
      context,
      repository: widget.repository,
      reader: widget.nfcService,
      account: student,
      editProfile: editProfile,
    );
    if (student != null && saved != null) {
      await _openStudentProfile(student, saved);
    }
  }

  Future<void> _signInStudent(BuildContext context, Student current) async {
    final student = await openSchoolIdSignIn(
      context,
      repository: widget.repository,
      reader: widget.nfcService,
    );
    if (student != null) await _openStudentProfile(current, student);
  }

  Future<void> _openStudentProfile(Student current, Student student) async {
    if (!mounted || _student?.id != current.id) return;
    if (student.id == current.id) {
      setState(() => _student = student);
    } else {
      final photo = await widget.repository.profilePhoto(student.id);
      if (!mounted || _student?.id != current.id) return;
      await widget.pinLockService.setActiveProfileId(student.id);
      if (!mounted || _student?.id != current.id) return;
      setState(() {
        _student = student;
        _profilePhoto = photo;
        _syncResult = null;
        _studentTab = NavTab.home;
        _studentSchedules.value = const [];
      });
      unawaited(_publishWidget());
    }
    unawaited(_syncRegistrations());
  }

  Widget _studentScreen(Student student, BuildContext context) => PopScope(
    canPop: _studentTab == NavTab.home,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && _studentTab != NavTab.home) {
        setState(() => _studentTab = NavTab.home);
      }
    },
    child: Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: switch (_studentTab) {
              NavTab.home => StudentDigitalIdScreen(
                student: student,
                profilePhoto: _profilePhoto,
                onRegister: () => _registerCard(context, student),
                onSchoolIdSignIn: () => _signInStudent(context, student),
                onEditProfile: () =>
                    _registerCard(context, student, editProfile: true),
              ),
              NavTab.schedule => StudentScheduleScreen(
                schedule: _studentSchedules,
                idRegistered: student.nfcUid != null,
              ),
              NavTab.settings => _settings(context),
            },
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: FloatingBottomNav(
                activeTab: _studentTab,
                studentMode: true,
                onSelectTab: (tab) {
                  setState(() => _studentTab = tab);
                  if (tab == NavTab.schedule) {
                    unawaited(_publishWidget());
                    unawaited(_syncRegistrations());
                  }
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    title: 'TapTrack',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: _themeMode,
    builder: (context, child) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final icons = dark ? Brightness.light : Brightness.dark;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          statusBarIconBrightness: icons,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: icons,
          systemNavigationBarContrastEnforced: false,
        ),
        child: ColoredBox(color: context.tt.canvas, child: child!),
      );
    },
    home: Builder(
      builder: (context) {
        if (_loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final professor = _professor;
        final student = _student;
        if (student != null) return _studentScreen(student, context);
        if (professor != null) {
          return MainShell(
            key: ValueKey(professor.id),
            repository: widget.repository,
            pinLockService: widget.pinLockService,
            nfcService: widget.nfcService,
            professor: professor,
            onLaunchScanner: _launchScanner,
            homeTabBuilder: (_, refresh, launch) => HomeScreen(
              repository: widget.repository,
              professor: professor,
              profilePhoto: _profilePhoto,
              onCoursesChanged: () {
                refresh();
                _scheduleChanged();
              },
              onStartAttendance: launch,
            ),
            scheduleTabBuilder: (_, refresh, launch) => ScheduleScreen(
              repository: widget.repository,
              professor: professor,
              onScheduleChanged: () {
                refresh();
                _scheduleChanged();
              },
              onStartAttendance: launch,
            ),
            settingsTabBuilder: (context, _) => _settings(context),
          );
        }
        return SelectAccountScreen(
          repository: widget.repository,
          pinLockService: widget.pinLockService,
          nfcService: widget.nfcService,
          onCompleted: (_, _) => _restoreState(),
        );
      },
    ),
  );
}
