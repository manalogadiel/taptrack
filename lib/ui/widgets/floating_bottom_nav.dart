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

  static const _selectedFill = Color(0xFFFDFEED);
  static const _selectedInk = Color(0xFF181818);
  static const _slotWidth = 50.0;
  static const _slotHeight = 48.0;
  static const _highlightWidth = 42.0;
  static const _highlightHeight = 38.0;
  static const _highlightRadius = BorderRadius.all(Radius.circular(12));

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);

    return Center(
      heightFactor: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: ColoredBox(
                color: colors.dockSurface,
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
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: _selectedFill,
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
                              _buildTab(tab, colors.textSecondary),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (onScanTap != null) ...[
            const SizedBox(width: 8),
            SizedBox.square(
              dimension: 54,
              child: IconButton.filled(
                key: const Key('nav_scan_btn'),
                tooltip: 'Start NFC Attendance Scan',
                onPressed: onScanTap,
                style: IconButton.styleFrom(
                  backgroundColor: TapTrackColors.nfcBlue,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.contactless_rounded, size: 28),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTab(NavTab tab, Color idleInk) {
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
            foregroundColor: selected ? _selectedInk : idleInk,
            overlayColor: selected ? _selectedInk : idleInk,
            shape: const RoundedRectangleBorder(borderRadius: _highlightRadius),
          ),
          icon: Icon(glyph, size: 22),
        ),
      ),
    );
  }
}
