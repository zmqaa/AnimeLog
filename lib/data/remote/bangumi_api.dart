import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
import 'json_http.dart';

class BangumiApi {
  static const headers = {
    'User-Agent': 'zmqaa/AnimeLog/1.0.45 (https://github.com/zmqaa/AnimeLog)',
  };

  final JsonHttp transport;
  final Uri base;
  const BangumiApi(this.transport, this.base);

  Uri uri(String path, {Map<String, String>? query}) =>
      BangumiEndpointConfig.join(base, path.split('/'), queryParameters: query);

  Future<List> search(
    String title,
    RequestScope scope, {
    required int type,
    required int limit,
  }) async {
    final official = base.toString() == BangumiEndpointConfig.officialApiOrigin;
    final primary = RequestScope(budget: Duration(seconds: official ? 6 : 10));
    void cancelPrimary() => primary.cancel();
    scope.attach(cancelPrimary);
    try {
      final response = await transport.json(
        'POST',
        uri('/v0/search/subjects', query: {'limit': '$limit', 'offset': '0'}),
        primary,
        headers: headers,
        source: true,
        body: {
          'keyword': title,
          'sort': 'match',
          'filter': {
            'type': [type],
          },
        },
      );
      if (response is Map && response['data'] is List) {
        return response['data'] as List;
      }
      throw const NetworkFailure(NetworkFailureKind.source);
    } on NetworkFailure catch (failure) {
      // Never put titles into a relay URL or retry a denied/rate-limited request.
      scope.check();
      if (!official ||
          (failure.kind != NetworkFailureKind.timeout &&
              !const {404, 405}.contains(failure.statusCode))) {
        rethrow;
      }
    } finally {
      scope.detach(cancelPrimary);
      primary.cancel();
    }
    scope.check();
    final response = await transport.json(
      'GET',
      BangumiEndpointConfig.join(
        base,
        ['search', 'subject', title],
        queryParameters: {
          'type': '$type',
          'responseGroup': 'large',
          'max_results': '$limit',
        },
      ),
      scope,
      headers: headers,
      source: true,
    );
    if (response is Map) {
      final list = response['list'];
      if (list == null) return const [];
      if (list is List) return list;
    }
    throw const NetworkFailure(NetworkFailureKind.source);
  }
}
