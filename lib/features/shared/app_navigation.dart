import 'package:flutter/material.dart';

import 'appearance_controls.dart';

const _pages = [
  ('总览', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded),
  ('动漫库', Icons.movie_outlined, Icons.movie_rounded),
  ('漫画库', Icons.auto_stories_outlined, Icons.auto_stories_rounded),
  ('时间轴', Icons.history_rounded, Icons.history_rounded),
  ('数据管理', Icons.storage_outlined, Icons.storage_rounded),
  ('设置', Icons.settings_outlined, Icons.settings_rounded),
];

class AppBottomBar extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const AppBottomBar({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selected < 4 ? selected : 4,
    labelBehavior:
        MediaQuery.sizeOf(context).width < 330 ||
            MediaQuery.textScalerOf(context).scale(12) > 17
        ? NavigationDestinationLabelBehavior.alwaysHide
        : NavigationDestinationLabelBehavior.alwaysShow,
    onDestinationSelected: (index) async {
      if (index < 4) return onSelect(index);
      final target = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            children: [
              for (var i = 4; i < _pages.length; i++)
                ListTile(
                  selected: selected == i,
                  leading: Icon(_pages[i].$2),
                  title: Text(_pages[i].$1),
                  onTap: () => Navigator.pop(context, i),
                ),
            ],
          ),
        ),
      );
      if (context.mounted && target != null) onSelect(target);
    },
    destinations: [
      for (var i = 0; i < 4; i++)
        NavigationDestination(
          key: Key('mobile-primary-tab-$i'),
          icon: Icon(_pages[i].$2),
          selectedIcon: Icon(_pages[i].$3),
          label: _pages[i].$1,
        ),
      NavigationDestination(
        key: const Key('page-navigation-menu'),
        icon: const Icon(Icons.more_horiz_rounded),
        selectedIcon: Icon(
          selected < 4 ? Icons.more_horiz_rounded : _pages[selected].$3,
        ),
        label: '更多',
      ),
    ],
  );
}

class AppSidebar extends StatefulWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const AppSidebar({super.key, required this.selected, required this.onSelect});

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  bool? collapsed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact =
        collapsed ??
        (MediaQuery.sizeOf(context).width < 1080 ||
            MediaQuery.textScalerOf(context).scale(14) > 19);
    return Material(
      color: colors.surface,
      child: SizedBox(
        width: compact ? 76 : 204,
        child: CustomScrollView(
          primary: false,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      if (!compact) ...[
                        const SizedBox(width: 10),
                        Icon(Icons.bookmarks_rounded, color: colors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'AnimeLog',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 18,
                              letterSpacing: -.6,
                            ),
                          ),
                        ),
                      ],
                      IconButton(
                        tooltip: compact ? '展开导航' : '收起导航',
                        icon: Icon(
                          compact
                              ? Icons.menu_rounded
                              : Icons.menu_open_rounded,
                        ),
                        onPressed: () => setState(() => collapsed = !compact),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  for (final (i, page) in _pages.indexed) ...[
                    if (i == 4)
                      const Divider(height: 36, indent: 10, endIndent: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Tooltip(
                        message: compact ? page.$1 : '',
                        child: Semantics(
                          selected: i == widget.selected,
                          button: true,
                          label: compact ? page.$1 : null,
                          child: Ink(
                            decoration: BoxDecoration(
                              color: i == widget.selected
                                  ? colors.primaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => widget.onSelect(i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      i == widget.selected ? page.$3 : page.$2,
                                      color: i == widget.selected
                                          ? colors.onPrimaryContainer
                                          : colors.onSurfaceVariant,
                                    ),
                                    if (!compact) ...[
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          page.$1,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: i == widget.selected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: i == widget.selected
                                                    ? colors.onPrimaryContainer
                                                    : colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!compact)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 28, 16, 24),
                    child: AppearanceControls(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
