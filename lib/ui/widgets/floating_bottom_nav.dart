import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

enum NavTab { home, schedule, settings }

class FloatingBottomNav extends StatelessWidget {
  const FloatingBottomNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    this.onScanTap,
    this.studentMode = false,
  });

  final NavTab activeTab;
  final ValueChanged<NavTab> onSelectTab;
  final VoidCallback? onScanTap;
  final bool studentMode;

  static const _slotWidth = 50.0;
  static const _slotHeight = 48.0;
  static const _highlightSize = 42.0;
  static const _highlightRadius = BorderRadius.all(Radius.circular(21));

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);

    return Center(
      heightFactor: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: ColoredBox(
                  color: colors.dockSurface,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedPositionedDirectional(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          start:
                              activeTab.index * _slotWidth +
                              (_slotWidth - _highlightSize) / 2,
                          top: (_slotHeight - _highlightSize) / 2,
                          width: _highlightSize,
                          height: _highlightSize,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryActionBg,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final tab in NavTab.values)
                                _buildTab(
                                  tab,
                                  colors.primaryActionFg,
                                  colors.textSecondary,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onScanTap != null) ...[
            const SizedBox(width: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: colors.nfc.withValues(alpha: isDark ? 0.36 : 0.26),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  key: const Key('nav_scan_btn'),
                  onPressed: onScanTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.nfc,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(27),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  icon: const TapTrackLogo(color: Colors.white, size: 22),
                  label: const Text('Scan'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTab(NavTab tab, Color selectedInk, Color idleInk) {
    final (label, glyph) = switch (tab) {
      NavTab.home =>
        studentMode
            ? ('Digital ID', Icons.badge_rounded)
            : ('Home', Icons.home_rounded),
      NavTab.schedule => ('Schedule', Icons.calendar_month_rounded),
      NavTab.settings => ('Settings', Icons.settings_rounded),
    };
    final selected = tab == activeTab;
    return Semantics(
      selected: selected,
      child: SizedBox(
        width: _slotWidth,
        height: _slotHeight,
        child: IconButton(
          key: studentMode && tab == NavTab.settings
              ? const Key('student_settings_btn')
              : null,
          tooltip: label,
          onPressed: () => onSelectTab(tab),
          style: IconButton.styleFrom(
            foregroundColor: selected ? selectedInk : idleInk,
            overlayColor: selected ? selectedInk : idleInk,
            shape: const RoundedRectangleBorder(borderRadius: _highlightRadius),
          ),
          icon: Icon(glyph, size: 22),
        ),
      ),
    );
  }
}
