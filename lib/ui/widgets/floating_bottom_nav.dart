import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

enum NavTab { home, schedule, myId, settings }

class FloatingBottomNav extends StatelessWidget {
  const FloatingBottomNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    this.onScanTap,
  });

  final NavTab activeTab;
  final ValueChanged<NavTab> onSelectTab;
  final VoidCallback? onScanTap;

  @override
  Widget build(BuildContext context) {
    final tabs = onScanTap == null
        ? const [NavTab.schedule, NavTab.myId, NavTab.settings]
        : const [NavTab.home, NavTab.schedule, NavTab.settings];
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: SlidingSelector(
                labels: [
                  for (final tab in tabs)
                    switch (tab) {
                      NavTab.home => 'Home',
                      NavTab.schedule => 'Schedule',
                      NavTab.myId => 'My ID',
                      NavTab.settings => 'Settings',
                    },
                ],
                icons: [
                  for (final tab in tabs)
                    switch (tab) {
                      NavTab.home => Icons.home_rounded,
                      NavTab.schedule => Icons.calendar_today_rounded,
                      NavTab.myId => Icons.badge_outlined,
                      NavTab.settings => Icons.settings_rounded,
                    },
                ],
                index: tabs.indexOf(activeTab),
                onSelect: (index) => onSelectTab(tabs[index]),
              ),
            ),
          ),
        ),
        if (onScanTap != null) ...[
          const SizedBox(width: 10),
          SizedBox.square(
            dimension: 54,
            child: IconButton.filled(
              key: const Key('nav_scan_btn'),
              tooltip: 'Scan attendance',
              onPressed: onScanTap,
              style: IconButton.styleFrom(
                backgroundColor: context.tt.accent,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.nfc_rounded),
            ),
          ),
        ],
      ],
    );
  }
}
