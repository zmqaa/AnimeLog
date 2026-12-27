import 'package:flutter/material.dart';

class SortButton<T> extends StatelessWidget {
  final T selected;
  final List<T> values;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  const SortButton({
    super.key,
    required this.selected,
    required this.values,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(10);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: radius,
      child: PopupMenuButton<T>(
        tooltip: '选择排序方式',
        position: PopupMenuPosition.under,
        borderRadius: radius,
        initialValue: selected,
        onSelected: onChanged,
        itemBuilder: (_) => [
          for (final value in values)
            CheckedPopupMenuItem(
              checked: selected == value,
              value: value,
              child: Text(label(value)),
            ),
        ],
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.sizeOf(context).width < 600 ? 48 : 40,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sort_rounded, size: 18),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label(selected),
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                const SizedBox(width: 5),
                const Icon(Icons.expand_more_rounded, size: 17),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
