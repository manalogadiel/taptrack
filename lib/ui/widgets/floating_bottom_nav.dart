import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

enum NavTab { home, schedule, pdfs, settings }

/// Unified frosted translucent bottom navigation dock with raised center NFC button.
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
    final tt = context.tt;
    return SizedBox(
      height: 68,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: tt.dockSurface,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4D000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _DockTabItem(
                      label: 'Home',
                      active: activeTab == NavTab.home,
                      onTap: () => onSelectTab(NavTab.home),
                    ),
                    _DockTabItem(
                      label: 'Schedule',
                      active: activeTab == NavTab.schedule,
                      onTap: () => onSelectTab(NavTab.schedule),
                    ),
                    const SizedBox(width: 68),
                    _DockTabItem(
                      label: 'PDFs',
                      active: activeTab == NavTab.pdfs,
                      onTap: () => onSelectTab(NavTab.pdfs),
                    ),
                    _DockTabItem(
                      label: 'Settings',
                      active: activeTab == NavTab.settings,
                      onTap: () => onSelectTab(NavTab.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: Semantics(
              button: true,
              label: 'Start NFC Attendance Scan',
              child: GestureDetector(
                key: const Key('nav_center_nfc_btn'),
                onTap: onScanTap,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF60A5FA),
                        Color(0xFF3B82F6),
                        Color(0xFF1D4ED8),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x663B82F6),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.contactless_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DockTabItem extends StatelessWidget {
  const _DockTabItem({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: -0.2,
              color: active ? tt.textPrimary : tt.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
