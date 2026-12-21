import 'package:flutter/foundation.dart';

import '../core/api/ai_intake.dart';
import '../core/api/bangumi_endpoint.dart';
import '../data/remote/bangumi_source.dart';
import '../data/remote/json_http.dart';

class BangumiSettings extends ChangeNotifier {
  BangumiEndpointConfig _current;
  final Future<void> Function(BangumiEndpointConfig config)? persist;
  final JsonHttp? transport;

  BangumiSettings({
    BangumiEndpointConfig config = const BangumiEndpointConfig(),
    this.persist,
    this.transport,
  }) : _current = config;

  BangumiEndpointConfig get config => _current;

  Future<void> save(BangumiEndpointConfig next) async {
    next.validateAndResolveApiBase();
    final normalized = BangumiEndpointConfig(
      mirror: next.normalizedMirror,
      coverProxyFallback: next.coverProxyFallback,
    );
    await persist?.call(normalized);
    _current = normalized;
    notifyListeners();
  }

  Future<void> testConnection(
    BangumiEndpointConfig candidate,
    RequestScope scope,
  ) async {
    candidate.validateAndResolveApiBase();
    final client = transport;
    if (client == null) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    final response = await client.json(
      'GET',
      candidate.apiUri('/v0/subjects/1'),
      scope,
      headers: BangumiSourceProvider.headers,
      source: true,
      limit: const Duration(seconds: 12),
    );
    if (response is! Map<String, dynamic> || response['id'] != 1) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
  }
}
