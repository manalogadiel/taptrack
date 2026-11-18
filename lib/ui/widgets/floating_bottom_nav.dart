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

  static const _selectedFill = Color(0xFFFDFEED);
  static const _selectedInk = Color(0xFF181818);
  static const _darkIdleFill = Color(0xFF404040);
  static const _darkIdleInk = Color(0xFFB5B6AF);
  static const _disc = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final idleFill = dark ? _darkIdleFill : colors.surfaceHighest;
    final idleInk = dark ? _darkIdleInk : colors.textSecondary;
    final reverse = Directionality.of(context) == TextDirection.rtl;
    final index = reverse
        ? NavTab.values.length - 1 - activeTab.index
        : activeTab.index;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);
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
                  child: SizedBox(
                    height: 46,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cell =
                            constraints.maxWidth / NavTab.values.length;
                        final disc = cell.clamp(0.0, _disc);
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Row(
                                  children: [
                                    for (final _ in NavTab.values)
                                      Expanded(
                                        child: Center(
                                          child: _NavDisc(
                                            size: disc,
                                            color: idleFill,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(end: index.toDouble()),
                                    duration: duration,
                                    curve: const Cubic(.23, 1, .32, 1),
                                    child: _NavDisc(
                                      size: disc,
                                      color: _selectedFill,
                                    ),
                                    builder: (_, position, child) =>
                                        Transform.translate(
                                          offset: Offset(
                                            (position + .5) * cell - disc / 2,
                                            0,
                                          ),
                                          child: child,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (final tab in NavTab.values)
                                  Expanded(
                                    child: _NavIcon(
                                      tab: tab,
                                      selected: tab == activeTab,
                                      foreground: tab == activeTab
                                          ? _selectedInk
                                          : idleInk,
                                      onPressed: () => onSelectTab(tab),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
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
              foregroundColor: scheme.onPrimary,
            ),
            icon: const Icon(Icons.contactless_rounded, size: 28),
          ),
        ),
      ],
    );
  }
}

class _NavDisc extends StatelessWidget {
  const _NavDisc({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.tab,
    required this.selected,
    required this.foreground,
    required this.onPressed,
  });
  final NavTab tab;
  final bool selected;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final (label, glyph) = switch (tab) {
      NavTab.home => ('Home', Icons.home_rounded),
      NavTab.schedule => ('Schedule', Icons.calendar_month_rounded),
      NavTab.settings => ('Settings', Icons.settings_rounded),
    };
    return Semantics(
      selected: selected,
      child: SizedBox(
        height: 46,
        child: Center(
          child: IconButton(
            tooltip: label,
            onPressed: onPressed,
            style: IconButton.styleFrom(
              foregroundColor: foreground,
              overlayColor: selected ? Colors.black : foreground,
              shape: const CircleBorder(),
            ),
            icon: Icon(glyph, size: 22),
          ),
        ),
      ),
    );
  }
}
