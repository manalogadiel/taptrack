import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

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
  static const _highlightWidth = 42.0;
  static const _highlightHeight = 38.0;
  static const _highlightRadius = BorderRadius.all(Radius.circular(14));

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
              borderRadius: BorderRadius.circular(27),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(27),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dockSurface,
                    borderRadius: BorderRadius.circular(27),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedPositionedDirectional(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          start:
                              activeTab.index * _slotWidth +
                              (_slotWidth - _highlightWidth) / 2,
                          top: (_slotHeight - _highlightHeight) / 2,
                          width: _highlightWidth,
                          height: _highlightHeight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryActionBg,
                              borderRadius: _highlightRadius,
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
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colors.nfc.withValues(alpha: isDark ? 0.42 : 0.30),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: SizedBox.square(
                dimension: 54,
                child: IconButton.filled(
                  key: const Key('nav_scan_btn'),
                  tooltip: 'Start NFC Attendance Scan',
                  onPressed: onScanTap,
                  style: IconButton.styleFrom(
                    backgroundColor: colors.nfc,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.contactless_rounded, size: 28),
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
