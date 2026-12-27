import 'package:flutter/material.dart';

import '../../application/backup_service.dart';
import '../../core/backup/backup_document.dart';
import 'backup_controller.dart';
import 'settings_panel.dart';
import '../shared/app_theme.dart';

class BackupPanel extends StatefulWidget {
  final BackupService service;
  const BackupPanel({super.key, required this.service});
  @override
  State<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends State<BackupPanel> {
  late final c = BackupController(widget.service);
  final previewAnchor = GlobalKey();
  final noticeAnchor = GlobalKey();

  @override
  void initState() {
    super.initState();
    c.addListener(_focusResult);
  }

  void _focusResult() {
    if (c.busy) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || c.busy) return;
      final target = c.prepared != null
          ? previewAnchor.currentContext
          : noticeAnchor.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  @override
  void dispose() {
    c.removeListener(_focusResult);
    c.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final preview = c.prepared;
    if (preview == null) return;
    final replace = preview.preview.mode == ImportMode.replace;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(replace ? '确认完整恢复？' : '确认追加导入？'),
        content: Text(
          replace
              ? '将替换本机 ${preview.preview.replacedAnime} 条动漫、${preview.preview.replacedManga} 条漫画、${preview.preview.replacedHistory} 条历史和 ${preview.preview.replacedNotes} 条备注。恢复前的本机快照已保存。'
              : '将新增 ${preview.preview.newAnime} 条动漫、${preview.preview.newManga} 条漫画及其历史和备注，跳过 ${preview.preview.skippedAnime} 条已有动漫和 ${preview.preview.skippedManga} 条已有漫画。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('返回预览'),
          ),
          FilledButton(
            style: replace ? destructiveActionStyle(context) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(replace ? '确认替换并恢复' : '确认追加'),
          ),
        ],
      ),
    );
    if (accepted == true) await c.commit();
  }

  Future<void> _snapshots() async {
    try {
      final names = await widget.service.files.safetySnapshots();
      if (!mounted) return;
      final selected = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('恢复前的本机快照'),
          content: SizedBox(
            width: 500,
            child: names.isEmpty
                ? const Text('还没有恢复前快照。')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final name in names)
                        ListTile(
                          title: Text(
                            name
                                .replaceFirst('AnimeLog-before-restore-', '')
                                .split('Z-')
                                .first
                                .replaceFirst('T', ' '),
                          ),
                          subtitle: const Text('选择后预览完整恢复范围'),
                          onTap: () => Navigator.pop(context, name),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ],
        ),
      );
      if (selected != null) await c.loadSafetySnapshot(selected);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar(context, error: true, content: Text('快照读取失败：$error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => PopScope(
      canPop: !c.busy,
      child: SettingsPanel(
        icon: Icons.folder_open_outlined,
        title: '备份与迁移',
        subtitle: 'JSON 包含动漫、漫画、历史和备注，不包含 Key、设置或缓存。',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _operation(
              'export-backup',
              Icons.file_download_outlined,
              '导出全部数据',
              '保存完整收藏，不受当前筛选影响',
              c.exportAll,
            ),
            const Divider(height: 1),
            _operation(
              'append-backup',
              Icons.playlist_add_rounded,
              '追加导入 JSON',
              '保留本机数据，跳过已有记录及其历史和备注',
              () => c.pick(ImportMode.append),
            ),
            const Divider(height: 1),
            _operation(
              'restore-backup',
              Icons.restore_rounded,
              '从 JSON 完整恢复',
              '替换全部记录，确认前可预览并自动保存本机快照',
              () => c.pick(ImportMode.replace),
            ),
            const Divider(height: 1),
            _operation(
              'safety-snapshots',
              Icons.history_rounded,
              '恢复前的本机快照',
              '选择历史快照，预览可恢复的数据',
              _snapshots,
            ),
            const SizedBox(height: 10),
            Text(
              '支持 AnimeLog v1 和 AnimeTrack v5 · 单个文件最大 50 MiB',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (c.busy) const LinearProgressIndicator(),
            if (c.error != null || c.message != null)
              Padding(
                key: noticeAnchor,
                padding: const EdgeInsets.only(top: 16),
                child: FeedbackPanel(
                  message: c.error ?? c.message!,
                  error: c.error != null,
                ),
              ),
            if (c.prepared != null) _preview(),
          ],
        ),
      ),
    ),
  );

  Widget _operation(
    String id,
    IconData icon,
    String title,
    String detail,
    VoidCallback action,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = !c.busy && c.prepared == null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key(id),
        onTap: enabled ? action : null,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 21,
                color: enabled ? colors.primary : theme.disabledColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: enabled ? colors.onSurfaceVariant : theme.disabledColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final prepared = c.prepared!;
    final p = prepared.preview;
    return Card(
      key: previewAnchor,
      margin: const EdgeInsets.only(top: 24),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('导入预览', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(prepared.fileName),
            Text(
              '文件：${prepared.document.anime.length} 条动漫，${prepared.document.manga.length} 条漫画，${prepared.document.history.length} 条历史，${prepared.document.notes.length} 条备注',
            ),
            Text(
              '将新增：${p.newAnime} 条动漫，${p.newManga} 条漫画，${p.newHistory} 条历史，${p.newNotes} 条备注',
            ),
            Text('将跳过：${p.skippedAnime} 条已有动漫、${p.skippedManga} 条已有漫画及其整组数据'),
            if (p.filledCast > 0)
              Text('将补充：${p.filledCast} 条已有动漫的声优资料（只填入空字段）'),
            if (p.mode == ImportMode.replace)
              Text(
                '将替换本机：${p.replacedAnime} 条动漫，${p.replacedManga} 条漫画，${p.replacedHistory} 条历史，${p.replacedNotes} 条备注',
              ),
            if (prepared.document.repairedTags > 0)
              Text('已按明确刷次修正 ${prepared.document.repairedTags} 条记录的刷次标签。'),
            for (final warning in prepared.document.warnings)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(warning),
              ),
            if (prepared.safetySnapshot != null) ...[
              const SizedBox(height: 12),
              const Text('恢复前快照已保存，可通过“恢复前的本机快照”再次恢复。'),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: c.busy ? null : c.cancelPreview,
                  child: const Text('取消导入'),
                ),
                FilledButton(
                  key: const Key('confirm-backup'),
                  onPressed: c.busy ? null : _confirm,
                  child: const Text('确认导入'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
