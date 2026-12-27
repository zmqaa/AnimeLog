import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/ai_intake.dart';
import 'anime_cover.dart';
import 'app_appearance.dart';
import 'app_segments.dart';
import 'app_theme.dart';
import 'pagination.dart';

EdgeInsets collectionInsets(BoxConstraints size) =>
    size.maxHeight < 820 || size.maxWidth < 1000
    ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
    : pageInsets(size.maxWidth);

/// Measure after the heading and filters, including any lines they wrapped onto.
/// Offsets refer to items, so changing the grid keeps the anchor on screen.
class CollectionPageSliver extends StatelessWidget {
  final CollectionView view;
  final int total;
  final int offset;
  final ValueChanged<int> onOffsetChanged;
  final IndexedWidgetBuilder itemBuilder;

  const CollectionPageSliver({
    super.key,
    required this.view,
    required this.total,
    required this.offset,
    required this.onOffsetChanged,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final scale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(14) / 14,
      );
      final remaining =
          constraints.viewportMainAxisExtent -
          constraints.precedingScrollExtent;
      final available =
          remaining - PaginationControls.reservedHeight(width, scale);
      final posters = view == CollectionView.posters;
      final size = posters
          ? AppearanceScope.maybeOf(context)?.coverSize ??
                LibraryCoverSize.large
          : LibraryCoverSize.large;
      final narrow = width < 600;
      final gap = width < 600 ? 10.0 : 16.0;
      final rowGap = posters ? 12.0 : 6.0;
      final minHeight = posters
          ? (width < 600 ? 232.0 : 222.0) * scale
          : CollectionListCard.rowHeight(width, scale);
      final fittingRows = math.max(
        1,
        ((available + rowGap) / (minHeight + rowGap)).floor(),
      );
      // Keep two compact rows available on shorter windows. Require room
      // for the preferred artwork size before adding more rows.
      final preferredHeight = switch (size) {
        LibraryCoverSize.small => 222.0,
        LibraryCoverSize.medium => narrow ? 232.0 : 300.0,
        LibraryCoverSize.large => narrow ? 232.0 : 330.0,
        LibraryCoverSize.extraLarge => 400.0,
      };
      final rows = posters && fittingRows > 2
          ? math.max(
              2,
              ((available + rowGap) / (preferredHeight * scale + rowGap))
                  .floor(),
            )
          : fittingRows;
      final height = math.max(minHeight, (available + rowGap) / rows - rowGap);
      // Width controls columns independently, so a taller window never
      // drops a column just because more height became available.
      final minWidth = (width < 600 ? 142 : 156) * scale;
      final targetWidth =
          switch (size) {
            LibraryCoverSize.small => narrow ? 142.0 : 176.0,
            LibraryCoverSize.medium => narrow ? 148.0 : 190.0,
            LibraryCoverSize.large => narrow ? 152.0 : 176.0,
            LibraryCoverSize.extraLarge => narrow ? 220.0 : 280.0,
          } *
          scale;
      final fittingColumns = posters
          ? math.max(
              1,
              math.min(
                ((width + gap) / (minWidth + gap)).floor(),
                ((width + gap) / (targetWidth + gap)).round(),
              ),
            )
          : 1;
      // Preserve the original five-column layout at the default size.
      final (baseColumns, extraWidth) = switch (size) {
        LibraryCoverSize.small => (0, 0.0),
        LibraryCoverSize.medium => (5, 216.0),
        LibraryCoverSize.large => (5, 246.0),
        LibraryCoverSize.extraLarge => (4, 300.0),
      };
      final columns = !narrow && baseColumns > 0 && fittingColumns > baseColumns
          ? math.max(
              baseColumns,
              ((width + gap) / (extraWidth * scale + gap)).floor(),
            )
          : fittingColumns;
      final tileWidth = (width - (columns - 1) * gap) / columns;
      if (usesMobileLayout(context)) {
        return MobilePageSliver(
          total: total,
          offset: offset,
          pageSize: 24,
          onOffsetChanged: onOffsetChanged,
          buildSliver: (start, count) {
            if (!posters) {
              return SliverList.separated(
                itemCount: count,
                itemBuilder: (context, index) =>
                    itemBuilder(context, start + index),
                separatorBuilder: (_, _) => SizedBox(height: rowGap),
              );
            }
            // Natural row heights let long progress labels and large type wrap.
            return SliverList.builder(
              itemCount: (count + columns - 1) ~/ columns,
              itemBuilder: (context, row) => Padding(
                padding: EdgeInsets.only(bottom: rowGap),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: gap,
                  children: [
                    for (int col = 0; col < columns; col++)
                      Expanded(
                        child: row * columns + col < count
                            ? itemBuilder(context, start + row * columns + col)
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      }
      final pageSize = rows * columns;
      final page = boundedPage(offset ~/ pageSize, total, pageSize);
      final start = page * pageSize;
      final count = math.min(pageSize, total - start);
      final maxCoverWidth = switch (size) {
        LibraryCoverSize.small => (narrow ? 110.0 : 144.0) * scale,
        LibraryCoverSize.medium => (narrow ? 136.0 : 194.0) * scale,
        _ => tileWidth,
      };
      final tileHeight = math.max(
        minHeight,
        math.min(
          height,
          math.min(tileWidth, maxCoverWidth) * 1.4 + 118 * scale,
        ),
      );
      final captionWidth = size == LibraryCoverSize.extraLarge
          ? tileWidth
          : math.min(
              tileWidth,
              math.max(minWidth, (tileHeight - 100 * scale) * 5 / 7),
            );
      return SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0, remaining)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  for (int i = 0; i < count; i += columns) ...[
                    if (i != 0) SizedBox(height: rowGap),
                    if (!posters)
                      itemBuilder(context, start + i)
                    else
                      Row(
                        children: [
                          for (int j = 0; j < columns; j++) ...[
                            if (j > 0) SizedBox(width: gap),
                            Expanded(
                              child: i + j >= count
                                  ? const SizedBox.shrink()
                                  : Center(
                                      child: SizedBox(
                                        height: tileHeight,
                                        width: captionWidth,
                                        child: itemBuilder(
                                          context,
                                          start + i + j,
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ],
              ),
              PaginationControls(
                total: total,
                page: page,
                pageSize: pageSize,
                compact: true,
                alignEnd: true,
                onChanged: (value) => onOffsetChanged(value * pageSize),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class CollectionFilters extends StatelessWidget {
  final Widget search;
  final Widget filters;

  const CollectionFilters({
    super.key,
    required this.search,
    required this.filters,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      if (usesMobileLayout(context)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            search,
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: filters,
            ),
          ],
        );
      }
      if (size.maxWidth >= 760 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.3) {
        return Row(
          children: [
            SizedBox(
              width: (size.maxWidth - 575).clamp(210.0, 380.0),
              child: search,
            ),
            const SizedBox(width: 16),
            Expanded(child: filters),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [search, const SizedBox(height: 12), filters],
      );
    },
  );
}

double collectionActionHeight(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 600 ? 44 : 36;

enum CollectionView { posters, list }

class CollectionViewPicker extends StatelessWidget {
  final CollectionView selected;
  final ValueChanged<CollectionView> onChanged;
  const CollectionViewPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => usesMobileLayout(context)
      ? IconButton(
          tooltip: selected == CollectionView.posters ? '切换为列表' : '切换为封面',
          icon: Icon(
            selected == CollectionView.posters
                ? Icons.view_list_rounded
                : Icons.grid_view_rounded,
          ),
          onPressed: () => onChanged(
            selected == CollectionView.posters
                ? CollectionView.list
                : CollectionView.posters,
          ),
        )
      : AppSegments<CollectionView>(
          selected: selected,

          segments: const [
            ButtonSegment(
              value: CollectionView.posters,
              icon: Icon(Icons.grid_view_rounded, size: 16),
              label: Text('封面'),
              tooltip: '封面卡片',
            ),
            ButtonSegment(
              value: CollectionView.list,
              icon: Icon(Icons.view_list_rounded, size: 18),
              label: Text('列表'),
              tooltip: '紧凑列表',
            ),
          ],
          onChanged: onChanged,
        );
}

class CollectionListCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? coverUrl;
  final CoverStore? covers;
  final VoidCallback onTap;
  final Key? tapKey;
  final List<Widget> badges;
  final Widget footer;
  const CollectionListCard({
    super.key,
    required this.title,
    required this.onTap,
    required this.badges,
    required this.footer,
    this.subtitle,
    this.coverUrl,
    this.covers,
    this.tapKey,
  });

  static bool _inline(double width, double scale) => width >= 620 * scale;

  static double rowHeight(double width, double scale) =>
      (_inline(width, scale) ? 88.0 : 120.0) * scale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = math.max(
        1.0,
        MediaQuery.textScalerOf(context).scale(14) / 14,
      );
      final inline = _inline(constraints.maxWidth, scale);
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: [title, ?subtitle].join('\n'),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      );
      return Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          key: tapKey,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: rowHeight(constraints.maxWidth, scale),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  AnimeCover(
                    title: title,
                    url: coverUrl,
                    store: covers,
                    width: 54,
                    height: 76,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(child: info),
                            const SizedBox(width: 8),
                            ...badges,
                          ],
                        ),
                        if (!inline) ...[const SizedBox(height: 4), footer],
                      ],
                    ),
                  ),
                  if (inline) ...[
                    const SizedBox(width: 20),
                    SizedBox(
                      width: math.min(400 * scale, constraints.maxWidth * .4),
                      child: footer,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class CollectionCard extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? summary;
  final String? coverUrl;
  final CoverStore? covers;
  final VoidCallback onTap;
  final Widget progress;
  final Widget actions;
  final Key? tapKey;

  const CollectionCard({
    super.key,
    required this.title,
    required this.onTap,
    required this.progress,
    required this.actions,
    this.subtitle,
    this.summary,
    this.coverUrl,
    this.covers,
    this.tapKey,
  });

  @override
  State<CollectionCard> createState() => _CollectionCardState();
}

class _CollectionCardState extends State<CollectionCard> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = widget.title;
    final original = widget.subtitle?.trim();
    final description = widget.summary?.trim().replaceAll(RegExp(r'\s+'), ' ');
    final details = [
      title,
      if (original != null && original.isNotEmpty && original != title)
        original,
      if (description != null && description.isNotEmpty)
        description.characters.take(101).length > 100
            ? '${description.characters.take(100)}…'
            : description,
    ].join('\n');

    final poster = AspectRatio(
      aspectRatio: 5 / 7,
      child: LayoutBuilder(
        builder: (context, size) => AnimeCover(
          title: title,
          url: widget.coverUrl,
          store: widget.covers,
          backgroundColor: Colors.transparent,
          width: size.maxWidth,
          height: size.maxHeight,
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = constraints.hasBoundedHeight;
        // Free up vertical space for taller artwork on extra-wide tiles.
        final inlineActions =
            fitted &&
            AppearanceScope.maybeOf(context)?.coverSize ==
                LibraryCoverSize.extraLarge &&
            constraints.maxWidth >= MediaQuery.textScalerOf(context).scale(310);
        return Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: widget.tapKey,
            onTap: widget.onTap,
            onHover: (value) => setState(() => hovered = value),
            borderRadius: BorderRadius.circular(12),
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (fitted)
                  Expanded(child: Center(child: poster))
                else
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: switch (AppearanceScope.maybeOf(context)
                            ?.coverSize) {
                          LibraryCoverSize.small => 110,
                          LibraryCoverSize.medium => 136,
                          LibraryCoverSize.extraLarge => 280,
                          _ => 190,
                        },
                      ),
                      child: poster,
                    ),
                  ),
                SizedBox(height: fitted ? 6 : 10),
                Tooltip(
                  message: details,
                  waitDuration: const Duration(milliseconds: 450),
                  constraints: const BoxConstraints(maxWidth: 340),
                  textStyle: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onInverseSurface,
                    height: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.inverseSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: hovered
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(height: fitted ? 2 : 4),
                if (inlineActions)
                  Row(
                    children: [
                      Expanded(child: widget.progress),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: MediaQuery.textScalerOf(context).scale(134),
                        child: widget.actions,
                      ),
                    ],
                  )
                else ...[
                  widget.progress,
                  SizedBox(height: fitted ? 6 : 10),
                  widget.actions,
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class CollectionProgress extends StatelessWidget {
  final String label;
  final String value;
  final double? fraction;
  const CollectionProgress({
    super.key,
    required this.label,
    required this.value,
    this.fraction,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: value,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (usesMobileLayout(context)) ...[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: fraction?.clamp(0.0, 1.0) ?? 0,
          minHeight: 2,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .72),
          backgroundColor: Theme.of(context).colorScheme.onSurface
              .withValues(alpha: .08),
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    ),
  );
}
