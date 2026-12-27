import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shared/chart_tooltip.dart';

import '../../core/api/ai_intake.dart';
import '../../core/api/library_repository.dart';
import '../../core/domain/library_statistics.dart';
import '../../core/domain/quick_record_models.dart';
import '../library/library_controller.dart';
import '../shared/anime_cover.dart';
import '../shared/metric_strip.dart';
import '../shared/app_theme.dart';
import '../shared/app_segments.dart';
import '../shared/page_state.dart';

class OverviewPage extends StatefulWidget {
  final List<AnimeRecord> records;
  final List<WatchHistoryRecord> history;
  final bool historyLoading;
  final Object? historyError;
  final VoidCallback? onRetryHistory;
  final LibraryRepository repository;
  final CoverStore? covers;
  final bool loading;
  final Object? error;
  final VoidCallback? onRetry;
  final VoidCallback onAdd;
  final ValueChanged<String>? onIncrement;
  final Set<String> busy;
  final Widget Function(bool compact, int rows)? readingShelf;
  final void Function(AnimeRecord) onOpen;
  final void Function(AnimeStatus?) onLibrary;

  const OverviewPage({
    super.key,
    required this.records,
    required this.history,
    required this.historyLoading,
    this.historyError,
    this.onRetryHistory,
    required this.repository,
    required this.onAdd,
    this.onIncrement,
    this.busy = const {},
    this.readingShelf,
    required this.onOpen,
    required this.onLibrary,
    this.covers,
    this.loading = false,
    this.error,
    this.onRetry,
  });

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage>
    with WidgetsBindingObserver {
  List<WatchHistoryRecord> get history => widget.history;
  Object? get historyError => widget.historyError;
  bool get historyLoading => widget.historyLoading;
  bool showStatuses = false;
  ActivityRange range = ActivityRange.week;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _retry() => widget.onRetryHistory?.call();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const PageStatePanel(
        title: '正在整理观看总览',
        message: '正在读取本机收藏。',
        loading: true,
      );
    }
    if (widget.error != null) {
      return PageStatePanel(
        title: '暂时无法读取收藏',
        message: '重试后会重新整理观看总览。',
        details: widget.error.toString(),
        error: true,
        action: widget.onRetry == null
            ? null
            : FilledButton(onPressed: widget.onRetry, child: const Text('重试')),
      );
    }
    final stats = LibraryStatistics(widget.records);
    final recordIds = widget.records.map((a) => a.uuid).toSet();
    final events = history
        .where((h) => recordIds.contains(h.animeUuid))
        .toList();
    final activity = ActivityStatistics.fromHistory(
      events,
      range,
      DateTime.now(),
    );
    final watching =
        widget.records.where((a) => a.status == AnimeStatus.watching).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return LayoutBuilder(
      builder: (context, size) {
        final padding = size.maxHeight < 820
            ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
            : pageInsets(size.maxWidth);
        return CustomScrollView(
          primary: false,
          key: const PageStorageKey('overview-scroll'),
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: padding,
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: PageHeading(
                      title: '观看总览',
                      subtitle:
                          '在看 ${watching.length} 部 · 已看完 ${stats.countStatus(AnimeStatus.completed)} 部',
                      compact: true,
                      action: widget.records.isEmpty
                          ? null
                          : FilledButton.icon(
                              onPressed: widget.onAdd,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('添加动漫'),
                            ),
                    ),
                  ),
                  SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final scale = math.max(
                        1.0,
                        MediaQuery.textScalerOf(context).scale(14) / 14,
                      );
                      final height =
                          (constraints.viewportMainAxisExtent -
                              constraints.precedingScrollExtent -
                              padding.bottom) /
                          scale;
                      final width = constraints.crossAxisExtent / scale;
                      final wide = width >= 840;
                      final compact = height < 780 || !wide;
                      final quick = height < 670 || width < 810;
                      final hasReading = widget.readingShelf != null;
                      // Allow for both chart states (including non-empty bars),
                      // the summary strip and narrow-screen chart selector.
                      final chartHeight =
                          (compact ? 224 : 282) + (wide ? 0 : 66);
                      final shelfHeight =
                          height - chartHeight - (quick ? 48 : 134);
                      final paired =
                          hasReading && width >= 680 && shelfHeight < 325;
                      final readingRows = hasReading
                          ? 1 +
                                math.max<int>(
                                  0,
                                  ((shelfHeight - 590) / (compact ? 88 : 120))
                                      .floor(),
                                )
                          : 0;
                      final readingHeight = !hasReading || paired
                          ? 0
                          : (compact ? 140 : 180) +
                                (readingRows - 1) * (compact ? 88 : 120);
                      final watchingHeight = shelfHeight - readingHeight;
                      final watchingShelf = _continueWatching(
                        watching,
                        watchingHeight,
                      );
                      final reading = widget.readingShelf?.call(
                        compact,
                        readingRows,
                      );
                      final main = _activity(activity, compact);
                      final side = _statuses(stats, compact);
                      return SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.records.isEmpty) ...[
                              ?reading,
                              PageStatePanel(
                                title: '从第一部作品开始',
                                message: '添加记录后，这里会展示你的观看进度与统计。',
                                action: FilledButton(
                                  onPressed: widget.onAdd,
                                  child: const Text('添加动漫'),
                                ),
                              ),
                            ] else ...[
                              if (paired)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 3, child: watchingShelf),
                                    const SizedBox(width: 16),
                                    Expanded(flex: 2, child: reading!),
                                  ],
                                )
                              else ...[
                                watchingShelf,
                                ?reading,
                              ],
                              if (quick)
                                _quickSummary(stats, wide)
                              else
                                _summary(stats),
                              if (wide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 3, child: main),
                                    const SizedBox(width: 16),
                                    Expanded(flex: 2, child: side),
                                  ],
                                )
                              else ...[
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: AppSegments<bool>(
                                    selected: showStatuses,
                                    onChanged: (value) =>
                                        setState(() => showStatuses = value),
                                    segments: const [
                                      ButtonSegment(
                                        value: false,
                                        label: Text('观看趋势'),
                                      ),
                                      ButtonSegment(
                                        value: true,
                                        label: Text('观看状态'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                showStatuses ? side : main,
                              ],
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _quickSummary(LibraryStatistics stats, bool wide) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        RecordBadge(label: '收藏 ${widget.records.length} 条'),
        RecordBadge(label: '在看 ${stats.countStatus(AnimeStatus.watching)} 条'),
        RecordBadge(label: '累计 ${stats.episodes} 集'),
        if (wide) ...[
          RecordBadge(label: '重刷 ${stats.rewatchRecords} 条'),
          RecordBadge(
            label: '已知观看 ${(stats.knownMinutes / 60).toStringAsFixed(1)} 小时',
          ),
        ],
      ],
    ),
  );

  Widget _summary(LibraryStatistics stats) {
    final values = [
      (
        '收藏记录',
        '${widget.records.length}',
        '包含普通与重刷记录',
        Icons.video_library_outlined,
      ),
      (
        '已经看完',
        '${stats.countStatus(AnimeStatus.completed)}',
        '按看完状态统计',
        Icons.task_alt,
      ),
      ('重刷记录', '${stats.rewatchRecords}', '明确标记为二刷及以上', Icons.replay_rounded),
      ('累计进度', '${stats.episodes} 集', '全部记录的当前进度之和', Icons.play_circle_outline),
      (
        '已知观看时长',
        '${(stats.knownMinutes / 60).toStringAsFixed(1)} 小时',
        '${stats.unknownDurationEpisodes} 集缺少时长，未计入',
        Icons.schedule,
      ),
    ];
    return MetricStrip(values);
  }

  Widget _continueWatching(List<AnimeRecord> watching, double available) {
    final compact = available < 320;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '继续观看',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: () => widget.onLibrary(AnimeStatus.watching),
              child: const Text('查看全部在看'),
            ),
          ],
        ),
        SizedBox(height: compact ? 2 : 8),
        if (watching.isEmpty)
          PageStatePanel(
            title: '暂时没有在看的作品',
            message: '可以从想看的作品里挑一部。',
            compact: true,
            action: TextButton(
              onPressed: () => widget.onLibrary(AnimeStatus.planToWatch),
              child: const Text('查看想看'),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, size) {
              final scale = math.max(
                1.0,
                MediaQuery.textScalerOf(context).scale(14) / 14,
              );
              // Wide and short windows use horizontal cards. Otherwise preserve
              // the cover ratio after reserving the heading and progress controls.
              final target = compact
                  ? 270.0
                  : ((available - 164) * 5 / 7).clamp(108.0, 210.0);
              final count = math.max(
                1,
                ((size.maxWidth + 16) / (target * scale + 16)).round(),
              );
              final width = (size.maxWidth - (count - 1) * 16) / count;
              final posterWidth = math.min(width, target * scale);
              return Wrap(
                spacing: 16,
                children: [
                  for (final record in watching.take(count))
                    SizedBox(
                      width: width,
                      child: _watchingPoster(record, compact, posterWidth),
                    ),
                ],
              );
            },
          ),
        SizedBox(height: compact ? 10 : 16),
      ],
    );
  }

  Widget _watchingPoster(AnimeRecord record, bool compact, double posterWidth) {
    final theme = Theme.of(context);
    final total = record.metadata.totalEpisodes;
    final canAdd =
        !widget.busy.contains(record.uuid) &&
        (total == null || record.progress < total);
    final cover = AnimeCover(
      title: record.metadata.title,
      url: record.metadata.coverUrl,
      store: widget.covers,
      width: compact ? 42 : posterWidth,
      height: compact ? 60 : posterWidth * 1.4,
    );
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          record.metadata.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium,
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                '${record.progress} / ${total ?? '?'} 集',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (widget.onIncrement != null)
              IconButton.filledTonal(
                tooltip: '${record.metadata.title} · 看一集',
                onPressed: canAdd
                    ? () => widget.onIncrement!(record.uuid)
                    : null,
                icon: const Icon(Icons.add_rounded, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: total != null && total > 0
              ? (record.progress / total).clamp(0.0, 1.0)
              : 0,
          minHeight: 3,
        ),
      ],
    );
    return Material(
      key: ValueKey(record.uuid),
      color: compact ? theme.colorScheme.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.onOpen(record),
        child: compact
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    cover,
                    const SizedBox(width: 12),
                    Expanded(child: details),
                  ],
                ),
              )
            : Column(
                children: [
                  cover,
                  const SizedBox(height: 6),
                  SizedBox(width: posterWidth, child: details),
                ],
              ),
      ),
    );
  }

  Widget _chartCard({
    required String title,
    required String hint,
    required bool compact,
    required List<Widget> children,
    Widget? action,
  }) => Card(
    margin: EdgeInsets.zero,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 218 : 280),
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              spacing: 8,
              children: [
                Tooltip(
                  message: hint,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?action,
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 6),
              Text(hint, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    ),
  );

  Widget _activity(ActivityStatistics activity, bool compact) => _chartCard(
    title: '观看趋势',
    compact: compact,
    hint: '仅按已保存的单集观看历史统计，手动填写进度不会补出历史。',
    action: AppSegments<ActivityRange>(
      selected: range,
      onChanged: (value) => setState(() => range = value),
      segments: const [
        ButtonSegment(value: ActivityRange.week, label: Text('近 7 日')),
        ButtonSegment(value: ActivityRange.month, label: Text('近 30 日')),
        ButtonSegment(value: ActivityRange.year, label: Text('今年')),
      ],
    ),
    children: [
      if (historyLoading)
        const PageStatePanel(title: '正在读取观看趋势', loading: true, compact: true)
      else if (historyError != null) ...[
        PageStatePanel(
          title: '暂时无法读取观看历史',
          message: '重试后会重新统计观看趋势。',
          details: historyError.toString(),
          error: true,
          compact: true,
          action: OutlinedButton(onPressed: _retry, child: const Text('重试')),
        ),
      ] else ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            RecordBadge(label: '${activity.events} 次单集观看'),
            RecordBadge(label: '${activity.activeDays} 个活跃日'),
            RecordBadge(
              label:
                  '日均 ${(activity.events / activity.days).toStringAsFixed(1)} 集',
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (activity.events == 0)
          const PageStatePanel(
            title: '这段时间还没有观看历史',
            message: '使用进度 +1 或在详情补记后，这里会出现趋势。',
            compact: true,
          )
        else
          _BarChart(
            buckets: activity.buckets,
            unit: '集',
            barHeight: compact ? 56 : 88,
          ),
      ],
    ],
  );

  Widget _statuses(LibraryStatistics stats, bool compact) => _chartCard(
    compact: compact,
    title: '观看状态',

    hint: '点击状态，进入对应的动漫库筛选。',
    children: [
      _StatusPieChart(
        compact: compact,
        slices: [
          for (final entry in AnimeStatus.values.indexed)
            _StatusSlice(
              entry.$2,
              stats.countStatus(entry.$2),
              [
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.secondary,
                Theme.of(context).colorScheme.error,
                Theme.of(context).colorScheme.tertiary,
              ][entry.$1],
            ),
        ],
        total: widget.records.length,
        onSelected: widget.onLibrary,
      ),
    ],
  );
}

class _BarChart extends StatelessWidget {
  final List<StatisticBucket> buckets;
  final String unit;
  final double barHeight;
  const _BarChart({
    required this.buckets,
    required this.unit,
    required this.barHeight,
  });

  @override
  Widget build(BuildContext context) {
    final peak = buckets.fold<int>(1, (n, b) => math.max(n, b.count));
    final colors = Theme.of(context).colorScheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, size) {
        final width = math.max(
          size.maxWidth,
          buckets.length * 46.0 * textScale,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final bucket in buckets)
                  Expanded(
                    child: ChartHoverRegion(
                      key: ValueKey(bucket.periodLabel ?? bucket.label),
                      message: statisticTooltip(bucket, unit: unit),
                      child: Semantics(
                        label: statisticTooltip(bucket, unit: unit),
                        excludeSemantics: true,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${bucket.count}',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: barHeight,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    height: bucket.count == 0
                                        ? 2
                                        : math.max(
                                            5,
                                            bucket.count / peak * barHeight,
                                          ),
                                    width: 22,
                                    decoration: BoxDecoration(
                                      color: bucket.count == 0
                                          ? colors.outlineVariant
                                          : colors.primary,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(5),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                bucket.label,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusSlice {
  final AnimeStatus status;
  final int count;
  final Color color;

  const _StatusSlice(this.status, this.count, this.color);
}

class _StatusPieChart extends StatefulWidget {
  final List<_StatusSlice> slices;
  final int total;
  final ValueChanged<AnimeStatus> onSelected;

  final bool compact;
  const _StatusPieChart({
    required this.compact,
    required this.slices,
    required this.total,
    required this.onSelected,
  });

  @override
  State<_StatusPieChart> createState() => _StatusPieChartState();
}

class _StatusPieChartState extends State<_StatusPieChart> {
  AnimeStatus? hovered;
  List<_StatusSlice> get slices => widget.slices;
  int get total => widget.total;

  void _hover(AnimeStatus? status) {
    if (hovered != status) setState(() => hovered = status);
  }

  String _sliceTooltip(_StatusSlice slice) =>
      '${statusLabel(slice.status)}\n${slice.count} 条记录 · ${total == 0 ? 0 : (slice.count / total * 100).round()}%';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final chartSize = math.min(
        widget.compact ? 156.0 : 190.0,
        math.max(116.0, size.maxWidth * .46),
      );
      final activeSlice = slices
          .where((slice) => slice.status == hovered)
          .firstOrNull;
      final chart = SizedBox(
        width: chartSize,
        height: chartSize,
        child: ChartHoverRegion(
          message: activeSlice == null ? '' : _sliceTooltip(activeSlice),
          highlight: false,
          cursor: hovered == null
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          onPositionChanged: (point) =>
              _hover(point == null ? null : _sliceAt(point, chartSize)),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final status = _sliceAt(details.localPosition, chartSize);
              if (status != null) widget.onSelected(status);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _StatusPiePainter(
                    slices: slices,
                    total: total,
                    background: Theme.of(context).colorScheme.surface,
                    hovered: hovered,
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${activeSlice?.count ?? total}',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        activeSlice == null
                            ? '部作品'
                            : statusLabel(activeSlice.status),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final legend = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final slice in slices)
            ChartHoverRegion(
              message: _sliceTooltip(slice),
              highlight: false,
              cursor: SystemMouseCursors.click,
              child: InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(8),
                onTap: () => widget.onSelected(slice.status),
                onHover: (active) => _hover(active ? slice.status : null),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: slice.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(statusLabel(slice.status))),
                      Text('${slice.count} 条'),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
      if (size.maxWidth < 260 * MediaQuery.textScalerOf(context).scale(1)) {
        return Column(children: [chart, const SizedBox(height: 12), legend]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          chart,
          const SizedBox(width: 18),
          Expanded(child: legend),
        ],
      );
    },
  );

  AnimeStatus? _sliceAt(Offset point, double size) {
    final center = Offset(size / 2, size / 2);
    final delta = point - center;
    if (total == 0 ||
        delta.distance < size * .23 ||
        delta.distance > size * .47) {
      return null;
    }
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    final target = angle / (math.pi * 2) * total;
    var cursor = 0;
    for (final slice in slices) {
      cursor += slice.count;
      if (slice.count > 0 && target < cursor) {
        return slice.status;
      }
    }
    return null;
  }
}

class _StatusPiePainter extends CustomPainter {
  final List<_StatusSlice> slices;
  final int total;
  final Color background;
  final AnimeStatus? hovered;

  const _StatusPiePainter({
    required this.slices,
    required this.total,
    required this.background,
    this.hovered,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * .34;
    final strokeWidth = size.shortestSide * .22;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..color = background.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, track);
    if (total == 0) return;
    var start = -math.pi / 2;
    for (final slice in slices) {
      if (slice.count == 0) continue;
      final sweep = math.pi * 2 * slice.count / total;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = hovered == slice.status
            ? strokeWidth * 1.12
            : strokeWidth;
      canvas.drawArc(
        rect,
        start + .015,
        math.max(0, sweep - .03),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _StatusPiePainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.slices != slices ||
      oldDelegate.hovered != hovered ||
      oldDelegate.background != background;
}
