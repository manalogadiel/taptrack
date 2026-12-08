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
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;
  final Color? indicatorColor;
  final Color? selectedForeground;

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
    return Material(
      color: colors.surface.withValues(alpha: .92),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SizedBox(
          height: 34,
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
                      height: 34,
                      decoration: BoxDecoration(
                        color: widget.indicatorColor ?? colors.surfaceHighest,
                        borderRadius: BorderRadius.circular(17),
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
                              borderRadius: BorderRadius.circular(17),
                              onTap: () => widget.onSelect(i),
                              child: Center(
                                child: Text(
                                  widget.labels[i],
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: widget.index == i
                                            ? widget.selectedForeground ??
                                                  colors.textPrimary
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
    );
  }
}
