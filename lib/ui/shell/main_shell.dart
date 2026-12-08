import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/floating_bottom_nav.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';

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
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: tt.surfaceElevated,
                  borderRadius: BorderRadius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < courses.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 0.6,
                            thickness: 0.6,
                            indent: 66,
                            endIndent: 18,
                            color: tt.hairline,
                          ),
                        InkWell(
                          onTap: () => Navigator.of(ctx).pop(courses[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                DarkIconMedallion(
                                  icon: Icons.folder_rounded,
                                  size: 38,
                                  iconSize: 18,
                                  backgroundColor: isDark
                                      ? tt.canvas
                                      : tt.surface,
                                  iconColor: courses[i].colorToken.resolvedTint(
                                    isDark: isDark,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        courses[i].displayLabel,
                                        style: TextStyle(
                                          fontFamily: AppTheme.displayFamily,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15.5,
                                          color: tt.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        courses[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: tt.textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.north_east_rounded,
                                  color: tt.textSecondary,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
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
