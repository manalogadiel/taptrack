import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/floating_bottom_nav.dart';

/// Callback type for shell-level scanner launch.
typedef CourseScannerLauncher = Future<void> Function(Course? course);

/// Main professor navigation shell hosting Home, Schedule, Settings, and the NFC action.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.nfcService,
    required this.professor,
    required this.homeTabBuilder,
    required this.scheduleTabBuilder,
    required this.settingsTabBuilder,
    required this.onLaunchScanner,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final NfcScannerService nfcService;
  final Professor professor;
  final Widget Function(
    BuildContext context,
    VoidCallback refreshShell,
    CourseScannerLauncher launchScanner,
  )
  homeTabBuilder;
  final Widget Function(
    BuildContext context,
    VoidCallback refreshShell,
    CourseScannerLauncher launchScanner,
  )
  scheduleTabBuilder;
  final Widget Function(BuildContext context, VoidCallback refreshShell)
  settingsTabBuilder;
  final CourseScannerLauncher onLaunchScanner;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  NavTab _activeTab = NavTab.home;
  int _refreshTick = 0;

  void _triggerRefresh() {
    if (!mounted) return;
    setState(() => _refreshTick++);
  }

  Future<void> _handleScanButton() async {
    final courses = await widget.repository.listCoursesByProfessor(
      widget.professor.id,
    );
    if (!mounted) return;

    if (courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a course folder before starting attendance.'),
        ),
      );
      return;
    }

    if (courses.length == 1) {
      await widget.onLaunchScanner(courses.first);
      _triggerRefresh();
      return;
    }

    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showModalBottomSheet<Course>(
      context: context,
      backgroundColor: tt.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Start Attendance For',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              for (final c in courses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: tt.borderSubtle),
                    ),
                    tileColor: tt.surfaceElevated,
                    leading: CircleAvatar(
                      radius: 6,
                      backgroundColor: c.colorToken.resolvedTint(
                        isDark: isDark,
                      ),
                    ),
                    title: Text(
                      c.displayLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      c.title,
                      style: TextStyle(color: tt.textSecondary, fontSize: 12),
                    ),
                    trailing: Icon(Icons.play_arrow_rounded, color: tt.nfc),
                    onTap: () => Navigator.of(ctx).pop(c),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (picked != null && mounted) {
      await widget.onLaunchScanner(picked);
      _triggerRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: KeyedSubtree(
              key: ValueKey('${_activeTab.name}-$_refreshTick'),
              child: switch (_activeTab) {
                NavTab.home => widget.homeTabBuilder(
                  context,
                  _triggerRefresh,
                  widget.onLaunchScanner,
                ),
                NavTab.schedule => widget.scheduleTabBuilder(
                  context,
                  _triggerRefresh,
                  widget.onLaunchScanner,
                ),
                NavTab.settings => widget.settingsTabBuilder(
                  context,
                  _triggerRefresh,
                ),
              },
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: FloatingBottomNav(
                activeTab: _activeTab,
                onSelectTab: (tab) => setState(() => _activeTab = tab),
                onScanTap: _handleScanButton,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
