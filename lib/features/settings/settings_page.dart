import 'package:flutter/material.dart';

import '../../application/ai_settings.dart';
import '../../application/backup_service.dart';
import '../../application/bangumi_settings.dart';
import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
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
  // Keep form and import state when resizing across the column breakpoint.
  final _backupKey = GlobalKey();
  final _aiKey = GlobalKey();
  final _sourceKey = GlobalKey();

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
  }

  @override
  void dispose() {
    bangumiScope?.cancel();
    bangumiMirror.dispose();
    super.dispose();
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
    return LayoutBuilder(
      builder: (context, size) {
        final insets = pageInsets(size.maxWidth);
        final width = size.maxWidth - insets.horizontal;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final wide = width >= 880 * scale.clamp(1, 2);
        const appearance = SettingsPanel(
          icon: Icons.palette_outlined,
          title: '外观',
          subtitle: '更改即时生效，仅保存在本机',
          child: AppearanceControls(expanded: true),
        );
        final backup = widget.backups == null
            ? null
            : BackupPanel(key: _backupKey, service: widget.backups!);
        final ai = widget.ai == null
            ? null
            : AiSettingsPage(key: _aiKey, service: widget.ai!, embedded: true);
        final source = widget.bangumi == null ? null : _bangumiPanel(context);
        Widget stack(List<Widget> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: items,
        );
        return SingleChildScrollView(
          primary: false,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: insets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeading(
                title: '设置',
                subtitle: '本机保存了 ${widget.animeCount} 条动漫记录 · 设备之间不会自动同步',
                compact: true,
              ),
              if (wide && (ai != null || source != null))
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: stack([appearance, ?backup])),
                    const SizedBox(width: 16),
                    Expanded(child: stack([?ai, ?source])),
                  ],
                )
              else
                stack([appearance, ?backup, ?ai, ?source]),
            ],
          ),
        );
      },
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
      key: _sourceKey,
      icon: Icons.public_outlined,
      title: 'Bangumi 数据源',
      subtitle: '自定义服务可看到搜索词和条目 ID，请仅填写自用或获授权的地址。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
          const SizedBox(height: 20),
          Material(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              key: const Key('bangumi-cover-proxy-switch'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              value: coverProxyFallback,
              onChanged: bangumiBusy
                  ? null
                  : (value) => setState(() {
                      coverProxyFallback = value;
                      bangumiMessage = null;
                      bangumiMessageIsError = false;
                    }),
              title: Text('封面直连失败时使用图片代理', style: theme.textTheme.titleSmall),
              subtitle: Text(
                '默认关闭。开启后，第三方 wsrv.nl 会收到部分封面地址，请确认有权使用。',
                style: theme.textTheme.bodySmall,
              ),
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
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                key: const Key('save-bangumi-settings'),
                onPressed: bangumiBusy ? null : _saveBangumi,
                icon: const Icon(Icons.check, size: 18),
                label: const Text('保存设置'),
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
                label: Text(bangumiTesting ? '测试中…' : '测试连接'),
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
}
