import 'package:flutter/material.dart';

import '../../application/ai_settings.dart';
import '../../application/backup_service.dart';
import '../../application/bangumi_settings.dart';
import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
import '../../core/ai/ai_provider_presets.dart';
import '../shared/app_theme.dart';
import '../shared/appearance_controls.dart';
import 'ai_settings_page.dart';
import 'backup_page.dart';
import 'settings_panel.dart';

class SettingsPage extends StatefulWidget {
  final int animeCount;
  final AiSettings? ai;
  final BackupService? backups;
  final BangumiSettings? bangumi;
  const SettingsPage({
    super.key,
    required this.animeCount,
    this.ai,
    this.backups,
    this.bangumi,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AiConfiguration? configuration;
  bool loading = true;
  bool loadFailed = false;

  late final TextEditingController bangumiMirror;
  bool coverProxyFallback = false;
  bool bangumiBusy = false;
  bool bangumiTesting = false;
  String? bangumiMessage;
  bool bangumiMessageIsError = false;
  RequestScope? bangumiScope;

  @override
  void initState() {
    super.initState();
    final initialBangumi =
        widget.bangumi?.config ?? const BangumiEndpointConfig();
    bangumiMirror = TextEditingController(text: initialBangumi.mirror);
    coverProxyFallback = initialBangumi.coverProxyFallback;
    _loadConfiguration();
  }

  @override
  void dispose() {
    bangumiScope?.cancel();
    bangumiMirror.dispose();
    super.dispose();
  }

  Future<void> _loadConfiguration() async {
    try {
      final value = await widget.ai?.configurations.load();
      if (mounted) {
        setState(() {
          configuration = value;
          loadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => loadFailed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _openAi() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => AiSettingsPage(service: widget.ai!)),
    );
    if (mounted) await _loadConfiguration();
  }

  void _openBackups() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        allowSnapshotting: false,
        builder: (_) => BackupPage(service: widget.backups!),
      ),
    );
  }

  BangumiEndpointConfig get _draftBangumi => BangumiEndpointConfig(
    mirror: bangumiMirror.text,
    coverProxyFallback: coverProxyFallback,
  );

  Future<void> _saveBangumi() async {
    final service = widget.bangumi;
    if (service == null || bangumiBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      bangumiBusy = true;
      bangumiTesting = false;
      bangumiMessage = null;
      bangumiMessageIsError = false;
    });
    try {
      await service.save(_draftBangumi);
      if (mounted) {
        bangumiMirror.text = service.config.mirror;
        setState(() {
          bangumiMessage = service.config.hasCustomMirror
              ? '已保存，当前使用 ${service.config.apiBaseUri}'
              : '已保存，当前使用官方 api.bgm.tv';
        });
      }
    } on FormatException catch (failure) {
      if (mounted) {
        setState(() {
          bangumiMessage = failure.message;
          bangumiMessageIsError = true;
        });
      }
    } catch (failure) {
      if (mounted) {
        setState(() {
          bangumiMessage = '保存失败：$failure';
          bangumiMessageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => bangumiBusy = false);
    }
  }

  Future<void> _testBangumi() async {
    final service = widget.bangumi;
    if (service == null || bangumiBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      bangumiBusy = true;
      bangumiTesting = true;
      bangumiMessage = null;
      bangumiMessageIsError = false;
    });
    final scope = bangumiScope = RequestScope(
      budget: const Duration(seconds: 12),
    );
    try {
      final candidate = _draftBangumi;
      final resolved = candidate.validateAndResolveApiBase();
      await service.testConnection(candidate, scope);
      if (mounted) {
        setState(() {
          bangumiMessage = '连接成功（$resolved），记得点击保存。';
        });
      }
    } on FormatException catch (failure) {
      if (mounted) {
        setState(() {
          bangumiMessage = failure.message;
          bangumiMessageIsError = true;
        });
      }
    } on NetworkFailure catch (failure) {
      if (mounted && failure.kind != NetworkFailureKind.cancelled) {
        setState(() {
          bangumiMessage = switch (failure.kind) {
            NetworkFailureKind.offline => '无法连接该地址，请检查网络或更换镜像域名。',
            NetworkFailureKind.timeout => '连接超时，该地址当前可能不可达。',
            NetworkFailureKind.rateLimited => '该地址暂时触发限流，请稍后再试。',
            _ => '该地址未返回有效的 Bangumi API 响应。',
          };
          bangumiMessageIsError = true;
        });
      }
    } catch (failure) {
      if (mounted) {
        setState(() {
          bangumiMessage = '连接测试失败：$failure';
          bangumiMessageIsError = true;
        });
      }
    } finally {
      if (identical(bangumiScope, scope)) bangumiScope = null;
      if (mounted) {
        setState(() {
          bangumiBusy = false;
          bangumiTesting = false;
        });
      }
    }
  }

  Future<void> _resetBangumi() async {
    final service = widget.bangumi;
    if (service == null || bangumiBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      bangumiMirror.clear();
      coverProxyFallback = false;
    });
    await _saveBangumi();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: ListView(
          primary: false,
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 18 : 28,
          ),
          children: [
            const PageHeading(
              title: '设置',
              subtitle: '按你的习惯，调整外观与录入方式。',
              compact: true,
            ),
            const SettingsPanel(
              icon: Icons.palette_outlined,
              title: '外观',
              child: AppearanceControls(expanded: true),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, size) {
                final panels = [
                  if (widget.ai != null) _aiPanel(context),
                  if (widget.backups != null) _backupPanel(),
                ];
                if (panels.length == 2 && size.maxWidth >= 680) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: panels[0]),
                      const SizedBox(width: 18),
                      Expanded(child: panels[1]),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final panel in panels) ...[
                      panel,
                      const SizedBox(height: 18),
                    ],
                  ],
                );
              },
            ),
            if (widget.bangumi != null) ...[
              const SizedBox(height: 18),
              _bangumiPanel(context),
            ],
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.devices_outlined,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '收藏保存在本机 · ${widget.animeCount} 部动漫',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aiPanel(BuildContext context) {
    final configured = configuration != null;
    final status = loading
        ? '读取中'
        : loadFailed
        ? '读取失败'
        : configured
        ? '已保存配置'
        : '未配置';
    return SettingsPanel(
      icon: Icons.auto_awesome_outlined,
      title: 'AI 录入',
      subtitle: 'DeepSeek / Qwen / 自定义',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            configured
                ? '${AiProvider.fromConfiguration(configuration).label} · ${configuration!.model}'
                : '选服务和模型，填 Key 即可。',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(status, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 20),
          FilledButton.tonalIcon(
            key: const Key('open-ai-settings'),
            onPressed: _openAi,
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('AI 设置'),
          ),
        ],
      ),
    );
  }

  Widget _bangumiPanel(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final draft = _draftBangumi;
    String preview;
    bool previewError = false;
    try {
      final api = draft.validateAndResolveApiBase();
      final imgHost = draft.mirrorImageHost;
      preview = imgHost != null ? 'API：$api · 封面优先走 $imgHost' : 'API：$api';
    } on FormatException catch (failure) {
      preview = failure.message;
      previewError = true;
    }
    final isDefault = bangumiMirror.text.trim().isEmpty && !coverProxyFallback;

    return SettingsPanel(
      icon: Icons.public_outlined,
      title: 'Bangumi 数据源',
      subtitle: '默认使用官方 API。自定义服务可看到搜索词和条目 ID，请仅填写自用或获授权的地址。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('bangumi-mirror-field'),
            controller: bangumiMirror,
            enabled: !bangumiBusy,
            keyboardType: TextInputType.url,
            autocorrect: false,
            onChanged: (_) => setState(() {
              bangumiMessage = null;
              bangumiMessageIsError = false;
            }),
            decoration: InputDecoration(
              labelText: '镜像域名或 API 地址（选填）',
              hintText: '留空使用官方 api.bgm.tv',
              helperText: preview,
              helperMaxLines: 2,
              helperStyle: previewError
                  ? theme.textTheme.bodySmall?.copyWith(color: colors.error)
                  : theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            key: const Key('bangumi-cover-proxy-switch'),
            contentPadding: EdgeInsets.zero,
            value: coverProxyFallback,
            onChanged: bangumiBusy
                ? null
                : (value) => setState(() {
                    coverProxyFallback = value;
                    bangumiMessage = null;
                    bangumiMessageIsError = false;
                  }),
            title: const Text('封面直连失败时使用公共图片代理兜底'),
            subtitle: const Text(
              '默认关闭。开启后会将部分 Bangumi 封面地址交给第三方 wsrv.nl 获取，请先确认有权使用。',
            ),
          ),
          if (bangumiMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              bangumiMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: bangumiMessageIsError ? colors.error : colors.primary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                key: const Key('save-bangumi-settings'),
                onPressed: bangumiBusy ? null : _saveBangumi,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('保存'),
              ),
              OutlinedButton.icon(
                key: const Key('test-bangumi-settings'),
                onPressed: bangumiBusy ? null : _testBangumi,
                icon: bangumiTesting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check_outlined, size: 18),
                label: Text(bangumiTesting ? '测试中…' : '测试连通'),
              ),
              if (!isDefault)
                TextButton(
                  key: const Key('reset-bangumi-settings'),
                  onPressed: bangumiBusy ? null : _resetBangumi,
                  child: const Text('恢复默认'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _backupPanel() => SettingsPanel(
    icon: Icons.cloud_download_outlined,
    title: '备份与迁移',
    subtitle: 'JSON 导入与导出',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('备份收藏，或迁移到另一台设备。'),
        const SizedBox(height: 8),
        Text('动漫、漫画与历史记录', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 20),
        FilledButton.tonalIcon(
          key: const Key('open-backups'),
          onPressed: _openBackups,
          icon: const Icon(Icons.folder_open_outlined, size: 18),
          label: const Text('备份与迁移'),
        ),
      ],
    ),
  );
}
