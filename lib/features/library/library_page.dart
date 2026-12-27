import 'dart:async';

import 'package:flutter/material.dart';

import '../../application/manual_library.dart';
import '../../application/backup_service.dart';
import '../../application/manga_intake.dart';
import '../../core/anime_log_core.dart';
import '../../core/api/library_repository.dart';
import '../../core/api/library_insights.dart';
import '../../core/api/manga_repository.dart';
import '../../core/domain/library_statistics.dart';
import '../detail/detail_page.dart';
import '../intake/editor_controller.dart';
import '../intake/editor_page.dart';
import 'library_controller.dart';
import '../../application/ai_intake.dart';
import '../../application/bangumi_settings.dart';
import '../../core/api/ai_intake.dart';
import '../intake/intake_controller.dart';
import '../intake/intake_page.dart';
import '../settings/settings_page.dart';
import '../shared/app_theme.dart';
import '../shared/sort_button.dart';
import '../shared/collection_card.dart';
import '../shared/collection_sidebar.dart';
import '../shared/page_state.dart';
import '../shared/app_navigation.dart';
import '../overview/overview_page.dart';
import '../../application/metadata_completion.dart';
import '../manga/manga_page.dart';
import '../management/data_management_page.dart';
import '../timeline/timeline_page.dart';

class LibraryPage extends StatefulWidget {
  final ManualLibrary useCases;
  final IntakeDraftStore drafts;
  final BackupService? backups;
  final AiIntake? aiIntake;
  final CoverStore? covers;
  final MetadataCompletionService? metadataCompletion;
  final MangaRepository? mangaRepository;
  final MangaIntake? mangaIntake;
  final BangumiSettings? bangumiSettings;
  const LibraryPage({
    super.key,
    required this.useCases,
    required this.drafts,
    this.backups,
    this.aiIntake,
    this.covers,
    this.metadataCompletion,
    this.mangaRepository,
    this.mangaIntake,
    this.bangumiSettings,
  });
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late final c = LibraryController(widget.useCases.records);
  StreamSubscription<List<WatchHistoryRecord>>? historySubscription;
  List<WatchHistoryRecord> history = [];
  bool historyLoading = true;
  Object? historyError;
  final reading = ValueNotifier<List<MangaRecord>>(const []);
  int destination = 0;
  final navigationHistory = <int>[];
  bool opening = false;
  CollectionView collectionView = CollectionView.posters;
  bool? statsVisible;
  final search = TextEditingController();
  final libraryScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _listenHistory();
  }

  void _listenHistory() {
    final repository = widget.useCases.records;
    if (repository is! LibraryInsightsRepository) {
      historyLoading = false;
      historyError = '当前数据源未提供全部观看历史';
      return;
    }
    _subscribeHistory(repository as LibraryInsightsRepository);
  }

  void _subscribeHistory(LibraryInsightsRepository repository) {
    historySubscription = repository.watchAllHistory().listen(
      (value) {
        if (!mounted) return;
        setState(() {
          history = value;
          historyLoading = false;
          historyError = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          historyLoading = false;
          historyError = error;
        });
      },
    );
  }

  Future<void> _retryHistory() async {
    if (historyLoading) return;
    final repository = widget.useCases.records;
    if (repository is! LibraryInsightsRepository) {
      setState(() {
        historyLoading = false;
        historyError = '当前数据源未提供全部观看历史';
      });
      return;
    }
    setState(() {
      historyLoading = true;
      historyError = null;
    });
    await historySubscription?.cancel();
    if (mounted) _subscribeHistory(repository as LibraryInsightsRepository);
  }

  @override
  void dispose() {
    historySubscription?.cancel();
    search.dispose();
    libraryScroll.dispose();
    reading.dispose();
    c.dispose();
    super.dispose();
  }

  void _failure(Object error) => ScaffoldMessenger.of(context).showSnackBar(
    appSnackBar(context, error: true, content: Text('操作未完成：$error')),
  );

  void _navigateTo(int nextDestination) {
    if (nextDestination == destination) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      navigationHistory.add(destination);
      destination = nextDestination;
    });
  }

  void _returnToPreviousDestination() {
    if (navigationHistory.isEmpty || !mounted) return;
    final previousDestination = navigationHistory.removeLast();
    setState(() => destination = previousDestination);
  }

  Future<void> _add() async {
    if (opening) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => opening = true);
    try {
      var restored = await widget.drafts.load();
      if (!mounted) return;
      if (restored != null) {
        final choice = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('发现未提交草稿'),
            content: const Text('可以继续填写，也可以丢弃后添加另一部作品。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'discard'),
                child: const Text('丢弃草稿'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, 'continue'),
                child: const Text('继续填写'),
              ),
            ],
          ),
        );
        if (choice == null) return;
        if (choice == 'discard') {
          await widget.drafts.clear();
          restored = null;
        }
      }
      if (!mounted) return;
      final recognize =
          widget.aiIntake != null &&
          (restored == null || restored['intakeMode'] == 'recognition');
      final uuid = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          allowSnapshotting: false,
          builder: (_) => recognize
              ? IntakePage(
                  controller: IntakeController(
                    widget.aiIntake!,
                    widget.drafts,
                    restored: restored,
                  ),
                  useCases: widget.useCases,
                  covers: widget.covers,
                )
              : EditorPage(
                  controller: EditorController(
                    useCases: widget.useCases,
                    store: widget.drafts,
                    restored: restored,
                  ),
                  covers: widget.covers,
                ),
        ),
      );
      if (uuid != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar(context, content: Text('记录已保存')));
      }
    } catch (error) {
      if (mounted) _failure(error);
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Future<void> _increment(String uuid) async {
    try {
      final receipt = await c.increment(uuid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(
          context,
          duration: const Duration(seconds: 6),
          content: const Text('已看一集 · 已记录今天'),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () async {
              try {
                await c.repository.undoIncrement(receipt);
              } catch (error) {
                if (mounted) _failure(error);
              }
            },
          ),
        ),
      );
    } catch (error) {
      if (mounted) _failure(error);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth >= 840;
        return PopScope<void>(
          canPop: wide || navigationHistory.isEmpty,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && !wide) _returnToPreviousDestination();
          },
          child: Scaffold(
            bottomNavigationBar:
                wide || MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : AppBottomBar(selected: destination, onSelect: _navigateTo),
            body: SafeArea(
              child: Row(
                children: [
                  if (wide)
                    AppSidebar(selected: destination, onSelect: _navigateTo),
                  Expanded(
                    child: IndexedStack(
                      index: destination,
                      children: [
                        ValueListenableBuilder(
                          valueListenable: reading,
                          builder: (context, recent, _) => OverviewPage(
                            records: c.records,
                            history: history,
                            historyLoading: historyLoading,
                            historyError: historyError,
                            onRetryHistory: _retryHistory,
                            repository: c.repository,
                            covers: widget.covers,
                            loading: c.loading,
                            error: c.error,
                            onRetry: c.retry,
                            onAdd: _add,
                            busy: c.busy,
                            onIncrement: _increment,
                            readingShelf:
                                widget.mangaRepository == null || recent.isEmpty
                                ? null
                                : (compact, rows) => ReadingShelf(
                                    records: recent,
                                    compact: compact,
                                    rows: rows,
                                    repository: widget.mangaRepository!,
                                    covers: widget.covers,
                                    onLibrary: () => _navigateTo(2),
                                  ),
                            onOpen: _openRecord,
                            onLibrary: (status) {
                              search.clear();
                              c.resetFilters();
                              c.selectStatus(status);
                              if (libraryScroll.hasClients) {
                                libraryScroll.jumpTo(0);
                              }
                              _navigateTo(1);
                            },
                          ),
                        ),
                        _library(),
                        widget.mangaRepository == null
                            ? const _MangaUnavailable()
                            : MangaPage(
                                repository: widget.mangaRepository!,
                                covers: widget.covers,
                                intake: widget.mangaIntake,
                                onReadingChanged: (items) =>
                                    reading.value = items,
                              ),
                        TimelinePage(
                          records: c.records,
                          history: history,
                          historyLoading: historyLoading,
                          historyError: historyError,
                          onRetryHistory: _retryHistory,
                          repository: c.repository,
                          covers: widget.covers,
                          loading: c.loading,
                          error: c.error,
                          onRetry: c.retry,
                          onOpen: _openRecord,
                        ),
                        DataManagementPage(
                          useCases: widget.useCases,
                          records: c.records,
                          recordsLoading: c.loading,
                          recordsError: c.error,
                          onRetryRecords: c.retry,
                          history: history,
                          historyLoading: historyLoading,
                          historyError: historyError,
                          onRetryHistory: _retryHistory,
                          onLibrary: () => _navigateTo(1),
                          covers: widget.covers,
                          metadataCompletion: widget.metadataCompletion,
                        ),
                        SettingsPage(
                          animeCount: c.records.length,
                          // Drop unsubmitted credentials and import previews on exit.
                          ai: destination == 5
                              ? widget.aiIntake?.settings
                              : null,
                          backups: destination == 5 ? widget.backups : null,
                          bangumi: widget.bangumiSettings,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  void _selectLibraryPage(int offset) {
    c.selectOffset(offset);
    if (libraryScroll.hasClients) libraryScroll.jumpTo(0);
  }

  Future<void> _decrement(AnimeRecord record) async {
    if (c.busy.contains(record.uuid)) return;
    try {
      await c.decrement(record.uuid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(
          context,
          content: const Text('进度 −1 · 已清理高于新进度的历史'),
          action: SnackBarAction(
            label: '管理历史',
            onPressed: () => _openRecord(record),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _failure(error);
    }
  }

  Widget _progressActions(AnimeRecord record, bool canAdd) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      Tooltip(
        message: '进度减一',
        child: TextButton(
          key: Key('decrement-${record.uuid}'),
          onPressed: record.progress > 0 && !c.busy.contains(record.uuid)
              ? () => _decrement(record)
              : null,
          style: TextButton.styleFrom(
            minimumSize: const Size(40, 40),
            padding: const EdgeInsets.all(8),
          ),
          child: const Text('−1'),
        ),
      ),
      Tooltip(
        message: '进度加一',
        child: TextButton(
          key: Key('increment-${record.uuid}'),
          onPressed: canAdd ? () => _increment(record.uuid) : null,
          style: TextButton.styleFrom(
            minimumSize: const Size(40, 40),
            padding: const EdgeInsets.all(8),
          ),
          child: const Text('+1'),
        ),
      ),
    ],
  );

  Widget _posterProgressActions(AnimeRecord record, bool canAdd) {
    final total = record.metadata.totalEpisodes;
    final finished = total != null && record.progress >= total;
    final colors = Theme.of(context).colorScheme;
    final busy = c.busy.contains(record.uuid);
    final height = collectionActionHeight(context);
    final style = TextButton.styleFrom(
      minimumSize: Size(height, height),
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: Theme.of(context).textTheme.labelMedium
          ?.copyWith(fontWeight: FontWeight.w600),
    );
    if (finished && !busy) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: TextButton.icon(
              onPressed: () => _openRecord(record),
              style: style.copyWith(
                foregroundColor: WidgetStatePropertyAll(
                  colors.onSurfaceVariant,
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: const Text('已看完'),
            ),
          ),
          SizedBox.square(
            dimension: height,
            child: PopupMenuButton<String>(
              tooltip: '记录操作',
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (value) {
                if (value == 'decrement') _decrement(record);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'decrement', child: Text('进度减一')),
              ],
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Tooltip(
          message: '进度减一',
          child: TextButton(
            key: Key('decrement-${record.uuid}'),
            onPressed: record.progress > 0 && !busy
                ? () => _decrement(record)
                : null,
            style: style.copyWith(
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? Theme.of(context).disabledColor
                    : colors.onSurfaceVariant,
              ),
            ),
            child: const Text('−1'),
          ),
        ),
        Flexible(
          child: TextButton.icon(
            key: Key('increment-${record.uuid}'),
            onPressed: canAdd ? () => _increment(record.uuid) : null,
            style: style,
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(
              busy ? '保存中…' : '看一集',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  Widget _librarySidebar(LibraryStatistics stats) {
    final knownHours = (stats.knownMinutes / 60).toStringAsFixed(1);
    return CollectionSidebar(
      key: const Key('anime-library-sidebar'),
      primaryStats: [
        CollectionSidebarStat('收藏记录', '${c.records.length}', '条'),
        CollectionSidebarStat(
          '已经看完',
          '${stats.countStatus(AnimeStatus.completed)}',
          '条',
        ),
      ],
      details: [
        CollectionSidebarStat(
          '在看',
          '${stats.countStatus(AnimeStatus.watching)}',
          '条',
        ),
        CollectionSidebarStat(
          '想看',
          '${stats.countStatus(AnimeStatus.planToWatch)}',
          '条',
        ),
        CollectionSidebarStat(
          '弃番',
          '${stats.countStatus(AnimeStatus.dropped)}',
          '条',
        ),
        CollectionSidebarStat('累计进度', '${stats.episodes}', '集'),
        CollectionSidebarStat('重刷记录', '${stats.rewatchRecords}', '条'),
        CollectionSidebarStat('已知时长', knownHours, '小时'),
      ],
      tags: [
        for (final tag in stats.allTags)
          CollectionSidebarTag(tag.label, tag.count),
      ],
      people: [
        for (final person in buildCollectionTagStats(
          c.records.map((record) => record.metadata.cast),
        ).take(10))
          CollectionSidebarTag(person.label, person.count),
      ],
      selectedTag: c.tagFilter,
      onTagSelected: c.selectTag,
      selectedPerson: c.castFilter,
      onPersonSelected: c.selectCast,
    );
  }

  Widget _library() => LayoutBuilder(
    builder: (context, size) {
      final docked =
          size.maxWidth >= 1180 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.4;
      final showStats = statsVisible ?? docked;
      final showSidebar = docked && showStats;
      final padding = collectionInsets(size);
      final inset = padding.left;
      final stats = LibraryStatistics(c.records);
      final visible = c.visible;
      final contentWidth = size.maxWidth - (showSidebar ? 360 : 0) - inset * 2;
      final wideHeader =
          contentWidth >= 1000 &&
          MediaQuery.textScalerOf(context).scale(14) <= 15;
      final mobile = usesMobileLayout(context);
      final addButton = mobile
          ? IconButton.filled(
              key: const Key('add-anime'),
              tooltip: '添加动漫',
              icon: const Icon(Icons.add_rounded),
              onPressed: opening ? null : _add,
            )
          : FilledButton.icon(
              key: const Key('add-anime'),
              onPressed: opening ? null : _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('添加动漫'),
            );
      final toolbar = Wrap(
        spacing: mobile ? 4 : 20,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!mobile)
            Text(
              c.query.isEmpty &&
                      c.filter == null &&
                      c.tagFilter == null &&
                      c.castFilter == null
                  ? '全部作品'
                  : '找到 ${visible.length} 部作品',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          SortButton<LibrarySort>(
            selected: c.sort,
            values: LibrarySort.values,
            label: sortLabel,
            onChanged: c.selectSort,
          ),
          CollectionViewPicker(
            key: const Key('library-view'),
            selected: collectionView,
            onChanged: (value) => setState(() => collectionView = value),
          ),
          IconButton(
            tooltip: showStats ? '收起统计与标签' : '统计与标签筛选',
            isSelected: showStats,
            icon: const Icon(Icons.tune_rounded),
            selectedIcon: Icon(
              Icons.tune_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () => setState(() => statsVisible = !showStats),
          ),
        ],
      );
      final content = CustomScrollView(
        primary: false,
        key: const Key('library-scroll'),
        controller: libraryScroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (mobile)
                    MobileHeading(
                      title: '动漫库',
                      subtitle:
                          '${visible.length} 部 · 累计 ${stats.episodes} 集 · 重刷 ${stats.rewatchRecords} 条',
                      action: addButton,
                    )
                  else
                    PageHeading(
                      compact: true,
                      title: '我的动漫库',
                      subtitle:
                          '累计 ${stats.episodes} 集 · 重刷 ${stats.rewatchRecords} 条',
                      action: wideHeader
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                toolbar,
                                const SizedBox(width: 24),
                                addButton,
                              ],
                            )
                          : addButton,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CollectionFilters(
                      search: TextField(
                        key: const Key('library-search'),
                        controller: search,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded),
                          hintText: '搜索标题、原名、声优或标签',
                          suffixIcon: c.query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: '清空搜索',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    search.clear();
                                    c.search('');
                                  },
                                ),
                        ),
                        onChanged: c.search,
                        onSubmitted: c.search,
                        textInputAction: TextInputAction.search,
                      ),
                      filters: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            mouseCursor: WidgetStateMouseCursor.clickable,
                            label: Text('全部 ${c.records.length}'),
                            selected: c.filter == null,
                            onSelected: (_) => c.selectStatus(null),
                          ),
                          for (final status in AnimeStatus.values)
                            ChoiceChip(
                              mouseCursor: WidgetStateMouseCursor.clickable,
                              label: Text(
                                '${statusLabel(status)} ${stats.countStatus(status)}',
                              ),
                              selected: c.filter == status,
                              onSelected: (_) => c.selectStatus(status),
                            ),
                          if (c.tagFilter != null)
                            FilterChip(
                              mouseCursor: WidgetStateMouseCursor.clickable,
                              label: Text('#${c.tagFilter}'),
                              selected: true,
                              showCheckmark: false,
                              onSelected: (_) => c.selectTag(null),
                            ),
                          if (c.castFilter != null)
                            FilterChip(
                              mouseCursor: WidgetStateMouseCursor.clickable,
                              label: Text('声优：${c.castFilter}'),
                              selected: true,
                              showCheckmark: false,
                              onSelected: (_) => c.selectCast(null),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!wideHeader) ...[
                    if (!mobile) const SizedBox(height: 8),
                    toolbar,
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (showStats && !docked)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              sliver: SliverToBoxAdapter(child: _librarySidebar(stats)),
            ),
          if (c.loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: PageStatePanel(
                title: '正在读取收藏',
                message: '你的本机记录即将显示。',
                loading: true,
              ),
            )
          else if (c.error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: PageStatePanel(
                title: '暂时无法读取收藏',
                message: '可以重试读取本机记录。',
                details: c.error.toString(),
                error: true,
                action: FilledButton(
                  onPressed: c.retry,
                  child: const Text('重试'),
                ),
              ),
            )
          else if (visible.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: PageStatePanel(
                title: c.records.isEmpty ? '故事，从第一部开始' : '没有符合条件的记录',
                message: c.records.isEmpty
                    ? '点击右上角的添加按钮，留下你的观看记录。'
                    : '试试其他关键词或观看状态。',
                action: c.records.isEmpty
                    ? FilledButton(
                        onPressed: opening ? null : _add,
                        child: const Text('添加第一部动漫'),
                      )
                    : OutlinedButton(
                        onPressed: () {
                          search.clear();
                          c.resetFilters();
                        },
                        child: const Text('清除搜索与筛选'),
                      ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              sliver: CollectionPageSliver(
                view: collectionView,
                total: visible.length,
                offset: c.pageOffset,
                onOffsetChanged: _selectLibraryPage,
                itemBuilder: (context, index) =>
                    collectionView == CollectionView.list
                    ? _listRecordCard(visible[index])
                    : _recordCard(visible[index]),
              ),
            ),
        ],
      );
      final noScrollbars = ScrollConfiguration.of(context)
          .copyWith(scrollbars: false);
      if (!showSidebar) {
        return ScrollConfiguration(
          behavior: noScrollbars,
          child: ScrollToTop(child: content),
        );
      }
      return ScrollConfiguration(
        behavior: noScrollbars,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: content),
            const SizedBox(width: 20),
            SizedBox(
              width: 340,
              child: SingleChildScrollView(
                padding: padding.copyWith(left: 0),
                child: _librarySidebar(stats),
              ),
            ),
          ],
        ),
      );
    },
  );

  void _openRecord(AnimeRecord a) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.push(
      context,
      MaterialPageRoute(
        allowSnapshotting: false,
        builder: (_) => DetailPage(
          uuid: a.uuid,
          useCases: widget.useCases,
          covers: widget.covers,
          metadataCompletion: widget.metadataCompletion,
        ),
      ),
    );
  }

  Widget _recordCard(AnimeRecord a) {
    final total = a.metadata.totalEpisodes;
    final canAdd =
        (total == null || a.progress < total) && !c.busy.contains(a.uuid);
    return CollectionCard(
      key: ValueKey(a.uuid),
      tapKey: Key('anime-${a.uuid}'),
      title: a.metadata.title,
      subtitle: a.metadata.originalTitle,
      summary: a.metadata.summary,
      coverUrl: a.metadata.coverUrl,
      covers: widget.covers,
      onTap: () => _openRecord(a),
      progress: CollectionProgress(
        label: [
          statusLabel(a.status),
          if (a.metadata.isFinished != null)
            a.metadata.isFinished! ? '已完结' : '未完结',
        ].join(' · '),
        value: '${a.progress} / ${total ?? '?'} 集',
        fraction: total != null && total > 0 ? a.progress / total : null,
      ),
      actions: _posterProgressActions(a, canAdd),
    );
  }

  Widget _listRecordCard(AnimeRecord a) {
    final total = a.metadata.totalEpisodes;
    final canAdd =
        (total == null || a.progress < total) && !c.busy.contains(a.uuid);
    final metadata = [
      if (a.metadata.entryType != null)
        a.metadata.entryType!.name.toUpperCase(),
      if (a.metadata.season != null) '第 ${a.metadata.season} 季',
      ...a.tags.map((tag) => '#$tag'),
    ].join(' · ');
    return CollectionListCard(
      key: ValueKey(a.uuid),
      tapKey: Key('anime-${a.uuid}'),
      title: a.metadata.title,
      subtitle: metadata.isEmpty ? a.metadata.originalTitle : metadata,
      coverUrl: a.metadata.coverUrl,
      covers: widget.covers,
      onTap: () => _openRecord(a),
      badges: [RecordBadge(label: statusLabel(a.status))],
      footer: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${a.progress} / ${total ?? '?'} 集',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: '观看进度',
                  value: '${a.progress} / ${total ?? '未知'} 集',
                  child: LinearProgressIndicator(
                    value: total != null && total > 0
                        ? (a.progress / total).clamp(0.0, 1.0)
                        : 0,
                    minHeight: 3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _progressActions(a, canAdd),
        ],
      ),
    );
  }
}

class _MangaUnavailable extends StatelessWidget {
  const _MangaUnavailable();

  @override
  Widget build(BuildContext context) => const Center(child: Text('漫画模块未连接'));
}
