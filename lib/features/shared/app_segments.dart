import 'package:flutter/material.dart';

/// A single-choice group. Size every slot from the widest label, including
/// its icon, so selecting a different option never moves the adjacent controls.
class AppSegments<T> extends StatelessWidget {
  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  const AppSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = segments.indexWhere((item) => item.value == selected);
    assert(segments.length >= 2 && index >= 0);
    final touch = MediaQuery.sizeOf(context).width < 600;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(9);
    return IntrinsicWidth(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: AlignmentDirectional(
                    -1 + 2 * index / (segments.length - 1),
                    0,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: 1 / segments.length,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: dark
                            ? colors.surfaceContainerHighest
                            : colors.surface,
                        borderRadius: radius,
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow.withValues(
                              alpha: dark ? .22 : .10,
                            ),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in segments)
                      Expanded(child: _option(context, item, touch, radius)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context,
    ButtonSegment<T> item,
    bool touch,
    BorderRadius radius,
  ) {
    final colors = Theme.of(context).colorScheme;
    final active = item.value == selected;
    final foreground = !item.enabled
        ? Theme.of(context).disabledColor
        : active
        ? colors.primary
        : colors.onSurfaceVariant;
    final button = Semantics(
      selected: active,
      inMutuallyExclusiveGroup: true,
      button: true,
      enabled: item.enabled,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          focusColor: colors.primary.withValues(alpha: .20),
          hoverColor: colors.primary.withValues(alpha: .09),
          highlightColor: colors.primary.withValues(alpha: .15),
          onTap: !item.enabled
              ? null
              : () {
                  if (!active) onChanged(item.value);
                },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 48,
              minHeight: touch ? 44 : 34,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (item.icon != null)
                    IconTheme(
                      data: IconThemeData(size: 17, color: foreground),
                      child: SizedBox.square(
                        dimension: 18,
                        child: Center(child: item.icon!),
                      ),
                    ),
                  if (item.icon != null && item.label != null)
                    const SizedBox(width: 6),
                  if (item.label != null)
                    Flexible(
                      child: DefaultTextStyle(
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: item.label!,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return item.tooltip == null
        ? button
        : Tooltip(message: item.tooltip!, child: button);
  }
}
