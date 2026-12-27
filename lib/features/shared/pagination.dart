import 'package:flutter/material.dart';

int pageCount(int total, int pageSize) =>
    total == 0 ? 1 : (total / pageSize).ceil();

int boundedPage(int page, int total, int pageSize) =>
    page.clamp(0, pageCount(total, pageSize) - 1);

/// Mobile pages scroll independently of the space occupied by the toolbar.
class MobilePageSliver extends StatelessWidget {
  final int total;
  final int offset;
  final int pageSize;
  final ValueChanged<int> onOffsetChanged;
  final Widget Function(int start, int count) buildSliver;

  const MobilePageSliver({
    super.key,
    required this.total,
    required this.offset,
    this.pageSize = 30,
    required this.onOffsetChanged,
    required this.buildSliver,
  });

  @override
  Widget build(BuildContext context) {
    final page = boundedPage(offset ~/ pageSize, total, pageSize);
    final start = page * pageSize;
    return SliverMainAxisGroup(
      slivers: [
        buildSliver(start, (total - start).clamp(0, pageSize)),
        if (total > pageSize)
          SliverToBoxAdapter(
            child: PaginationControls(
              total: total,
              page: page,
              pageSize: pageSize,
              compact: true,
              onChanged: (next) => onOffsetChanged(next * pageSize),
            ),
          ),
      ],
    );
  }
}

class PaginationControls extends StatelessWidget {
  final int total;
  final int page;
  final int pageSize;

  /// Zero-based offsets for pages with variable numbers of rows.
  final List<int>? pageStarts;
  final ValueChanged<int> onChanged;
  final bool alignEnd;
  final bool compact;
  static const compactExtent = 64.0;

  // A narrow pager wraps its range summary above the navigation buttons.
  static double reservedHeight(double width, double scale) =>
      (width < 340 * scale ? compactExtent + 32 : compactExtent) * scale;

  const PaginationControls({
    super.key,
    required this.total,
    required this.page,
    required this.onChanged,
    int? pageSize,
    this.pageStarts,
    this.alignEnd = false,
    this.compact = false,
  }) : assert(pageSize != null || pageStarts != null),
       pageSize = pageSize ?? 1;

  @override
  Widget build(BuildContext context) {
    final starts = pageStarts;
    final count = starts?.length ?? pageCount(total, pageSize);
    final current = page.clamp(0, count - 1);
    final start = starts?[current] ?? current * pageSize;
    final end = current + 1 == count
        ? total
        : starts?[current + 1] ?? start + pageSize;
    final summary = Text(
      total == 0 ? '共 0 条' : '${start + 1}–$end 条，共 $total 条',
      style: Theme.of(context).textTheme.bodySmall,
    );
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(10);
    final actions = Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: radius,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '上一页',
            onPressed: current == 0 ? null : () => onChanged(current - 1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Flexible(
            child: PopupMenuButton<int>(
              tooltip: '跳转页码',
              borderRadius: radius,
              initialValue: current,
              onSelected: onChanged,
              itemBuilder: (_) => [
                for (var index = 0; index < count; index++)
                  CheckedPopupMenuItem(
                    value: index,
                    checked: index == current,
                    child: Text('第 ${index + 1} 页'),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        '${current + 1} / $count',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.expand_more_rounded, size: 16),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '下一页',
            onPressed: current + 1 == count
                ? null
                : () => onChanged(current + 1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 6 : 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (alignEnd && constraints.maxWidth >= 460) {
            return Row(
              children: [
                Expanded(child: summary),
                actions,
              ],
            );
          }
          return Wrap(
            alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [summary, actions],
          );
        },
      ),
    );
  }
}
