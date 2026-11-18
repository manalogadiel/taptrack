import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

enum NavTab { home, schedule, settings }

class FloatingBottomNav extends StatelessWidget {
  const FloatingBottomNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.onScanTap,
  });

  final NavTab activeTab;
  final ValueChanged<NavTab> onSelectTab;
  final VoidCallback onScanTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Material(
                color: colors.dockSurface,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      for (final tab in NavTab.values)
                        Expanded(
                          child: _NavIcon(
                            tab: tab,
                            selected: tab == activeTab,
                            onPressed: () => onSelectTab(tab),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox.square(
          dimension: 54,
          child: IconButton.filled(
            key: const Key('nav_scan_btn'),
            tooltip: 'Start NFC Attendance Scan',
            onPressed: onScanTap,
            style: IconButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.contactless_rounded, size: 28),
          ),
        ),
      ],
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.tab,
    required this.selected,
    required this.onPressed,
  });
  final NavTab tab;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final (label, glyph) = switch (tab) {
      NavTab.home => ('Home', Icons.home_rounded),
      NavTab.schedule => ('Schedule', Icons.calendar_today_rounded),
      NavTab.settings => ('Settings', Icons.settings_rounded),
    };
    final colors = context.tt;
    return Semantics(
      selected: selected,
      child: SizedBox(
        height: 46,
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: selected
                ? colors.surfaceHighest
                : Colors.transparent,
            foregroundColor: selected
                ? colors.accentLight
                : colors.textSecondary,
          ),
          icon: Icon(glyph),
        ),
      ),
    );
  }
}
