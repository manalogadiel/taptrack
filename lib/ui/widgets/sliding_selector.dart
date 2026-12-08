import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:taptrack/core/theme/app_theme.dart';

class SlidingSelector extends StatefulWidget {
  const SlidingSelector({
    super.key,
    required this.labels,
    required this.index,
    required this.onSelect,
    this.indicatorColor,
    this.selectedForeground,
    this.height = 40,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;
  final Color? indicatorColor;
  final Color? selectedForeground;
  final double height;

  @override
  State<SlidingSelector> createState() => _SlidingSelectorState();
}

class _SlidingSelectorState extends State<SlidingSelector>
    with SingleTickerProviderStateMixin {
  late final _indicator = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 480,
    damping: 42,
  );

  @override
  void didUpdateWidget(SlidingSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index) return;
    final target = widget.index.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _indicator.value = target;
      return;
    }
    _indicator.animateWith(
      SpringSimulation(_spring, _indicator.value, target, _indicator.velocity),
    );
  }

  @override
  void dispose() {
    _indicator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outerRadius = (widget.height / 2) + 4;
    final innerRadius = widget.height / 2;
    final fill =
        widget.indicatorColor ??
        (isDark ? colors.surfaceHighest : colors.surface);
    final activeFg = widget.selectedForeground ?? colors.textPrimary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(outerRadius),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(outerRadius),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: SizedBox(
            height: widget.height,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / widget.labels.length;
                final rtl = Directionality.of(context) == TextDirection.rtl;
                return Stack(
                  children: [
                    AnimatedBuilder(
                      animation: _indicator,
                      child: Container(
                        width: width,
                        height: widget.height,
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(innerRadius),
                          boxShadow: isDark
                              ? null
                              : const [
                                  BoxShadow(
                                    color: Color(0x14181614),
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                        ),
                      ),
                      builder: (context, child) => Transform.translate(
                        offset: Offset(
                          width *
                              (rtl
                                  ? widget.labels.length - 1 - _indicator.value
                                  : _indicator.value),
                          0,
                        ),
                        child: child,
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < widget.labels.length; i++)
                          Expanded(
                            child: Semantics(
                              selected: widget.index == i,
                              button: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  innerRadius,
                                ),
                                onTap: () => widget.onSelect(i),
                                child: Center(
                                  child: Text(
                                    widget.labels[i],
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          fontFamily: widget.index == i
                                              ? AppTheme.displayFamily
                                              : AppTheme.fontFamily,
                                          fontWeight: widget.index == i
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: widget.index == i
                                              ? activeFg
                                              : colors.textSecondary,
                                        ),
                                  ),
                                ),
                              ),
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
    );
  }
}
