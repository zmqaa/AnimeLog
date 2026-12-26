import '../../core/api/bangumi_endpoint.dart';
import 'app_database.dart';

class SqliteBangumiSettingsStore {
  static const String _mirrorKey = 'bangumi_mirror';
  // The legacy switch defaulted to true, so it cannot establish opt-in.
  static const String _coverProxyKey = 'bangumi_cover_proxy_opt_in';

  final AppDatabase db;
  SqliteBangumiSettingsStore(this.db);

  Future<BangumiEndpointConfig> load() async {
    final mirrorRow = await (db.select(
      db.appSettings,
    )..where((t) => t.settingKey.equals(_mirrorKey))).getSingleOrNull();
    final proxyRow = await (db.select(
      db.appSettings,
    )..where((t) => t.settingKey.equals(_coverProxyKey))).getSingleOrNull();
    return BangumiEndpointConfig(
      mirror: mirrorRow?.value.trim() ?? '',
      coverProxyFallback: proxyRow?.value == 'true',
    );
  }

  Future<void> save(BangumiEndpointConfig config) async {
    await db.transaction(() async {
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              settingKey: _mirrorKey,
              value: config.normalizedMirror,
            ),
          );
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              settingKey: _coverProxyKey,
              value: config.coverProxyFallback ? 'true' : 'false',
            ),
          );
    });
  }
}
