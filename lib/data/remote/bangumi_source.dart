import '../../core/anime_log_core.dart';
import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
import 'json_http.dart';

class BangumiSourceProvider implements SourceProvider {
  final JsonHttp transport;
  final Uri? baseUrl;
  final BangumiEndpointConfig Function()? resolveEndpoint;
  final DateTime Function() now;
  BangumiSourceProvider(
    this.transport, {
    this.baseUrl,
    this.resolveEndpoint,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  static const headers = {
    'User-Agent':
        'AnimeLog/AnimeLog/1.0.3 (Android; Windows; local personal client)',
  };

  BangumiEndpointConfig get _endpoint =>
      resolveEndpoint?.call() ?? const BangumiEndpointConfig();

  Uri _endpointUri(String path, {Map<String, String>? queryParameters}) {
    final fixed = baseUrl;
    if (fixed != null) {
      return fixed.resolve(path).replace(queryParameters: queryParameters);
    }
    return _endpoint.apiUri(path, queryParameters: queryParameters);
  }

  Uri _endpointSegments(
    List<String> segments, {
    Map<String, String>? queryParameters,
  }) {
    final fixed = baseUrl;
    if (fixed != null) {
      final prefix = fixed.pathSegments.where((s) => s.isNotEmpty);
      return fixed.replace(
        pathSegments: [...prefix, ...segments],
        queryParameters: queryParameters,
      );
    }
    return _endpoint.apiPathSegments(
      segments,
      queryParameters: queryParameters,
    );
  }

  @override
  Future<List<AnimeTitleCandidate>> search(
    String title,
    RequestScope scope,
  ) async {
    scope.check();
    final primaryScope = RequestScope(budget: const Duration(seconds: 6));
    void cancelPrimary() => primaryScope.cancel();
    scope.attach(cancelPrimary);
    try {
      final response = await transport.json(
        'POST',
        _endpointUri(
          '/v0/search/subjects',
          queryParameters: const {'limit': '20', 'offset': '0'},
        ),
        primaryScope,
        headers: headers,
        source: true,
        limit: const Duration(seconds: 6),
        body: {
          'keyword': title,
          'sort': 'match',
          'filter': {
            'type': [2],
          },
        },
      );
      if (response is Map<String, dynamic> && response['data'] is List) {
        return _mapCandidates(response['data'] as List);
      }
    } on NetworkFailure catch (failure) {
      if (scope.isCancelled || failure.kind == NetworkFailureKind.cancelled) {
        scope.check();
      }
    } finally {
      scope.detach(cancelPrimary);
      primaryScope.cancel();
    }

    return _legacySearch(title, scope);
  }

  Future<List<AnimeTitleCandidate>> _legacySearch(
    String title,
    RequestScope scope,
  ) async {
    final response = await transport.json(
      'GET',
      _endpointSegments(
        ['search', 'subject', title],
        queryParameters: const {
          'type': '2',
          'responseGroup': 'large',
          'max_results': '20',
        },
      ),
      scope,
      headers: headers,
      source: true,
      limit: const Duration(seconds: 12),
    );
    if (response is! Map<String, dynamic>) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    final list = response['list'];
    if (list == null) return const [];
    if (list is! List) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    return _mapCandidates(list);
  }

  List<AnimeTitleCandidate> _mapCandidates(List raw) {
    final result = <AnimeTitleCandidate>[];
    for (final item in raw.take(20)) {
      if (item is! Map<String, dynamic> ||
          item['type'] != 2 ||
          item['id'] is! int ||
          item['id'] <= 0) {
        continue;
      }
      final metadata = mapSubject(item);
      result.add(
        AnimeTitleCandidate(
          id: item['id'],
          title: metadata.title,
          originalTitle: metadata.originalTitle,
          season: metadata.season,
          entryType: metadata.entryType,
          premiereDate: metadata.premiereDate,
          totalEpisodes: metadata.totalEpisodes,
        ),
      );
    }
    return result;
  }

  @override
  Future<AnimeMetadata> details(int id, RequestScope scope) async {
    final subjectFuture = transport.json(
      'GET',
      _endpointUri('/v0/subjects/$id'),
      scope,
      headers: headers,
      source: true,
    );
    final castFuture = _fetchCast(id, scope);
    final response = await subjectFuture;
    if (response is! Map<String, dynamic> ||
        response['id'] != id ||
        response['type'] != 2) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    final cast = await castFuture;
    return mapSubject(response, cast: cast);
  }

  Future<List<String>> _fetchCast(int id, RequestScope scope) async {
    final castScope = RequestScope(budget: const Duration(seconds: 6));
    void cancelCast() => castScope.cancel();
    scope.attach(cancelCast);
    try {
      final response = await transport.json(
        'GET',
        _endpointUri('/v0/subjects/$id/characters'),
        castScope,
        headers: headers,
        source: true,
        limit: const Duration(seconds: 6),
      );
      return _extractCast(response);
    } catch (_) {
      return const <String>[];
    } finally {
      scope.detach(cancelCast);
      castScope.cancel();
    }
  }

  AnimeMetadata mapSubject(
    Map<String, dynamic> subject, {
    List<String> cast = const <String>[],
  }) {
    final original = _text(subject['name']);
    final title = _text(subject['name_cn']) ?? original;
    if (title == null || title.length > 200) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    final info = <String, String>{};
    if (subject['infobox'] is List) {
      for (final item in subject['infobox'] as List) {
        if (item is Map && item['key'] is String && item['value'] is String) {
          info[item['key']] = item['value'];
        }
      }
    }
    final end = _date(info['播放结束'] ?? info['放送終了']);
    final today = now().toIso8601String().substring(0, 10);
    final images = subject['images'];
    final cover = images is Map
        ? _text(images['common']) ?? _text(images['medium'])
        : null;
    final duration = RegExp(
      r'^\s*(\d+)\s*(?:分钟|分鐘|分|minutes?|mins?)\s*$',
      caseSensitive: false,
    ).firstMatch(info['片长'] ?? info['单集片长'] ?? info['毎話時間'] ?? '');
    return AnimeMetadata(
      title: title,
      originalTitle: original,
      sourceProvider: 'bangumi',
      sourceId: subject['id'].toString(),
      season: extractSeasonNumber(title) ?? extractSeasonNumber(original),
      entryType: switch (_text(subject['platform'])?.toLowerCase()) {
        'tv' => AnimeEntryType.tv,
        '剧场版' || '劇場版' || 'movie' => AnimeEntryType.movie,
        'ova' || 'oad' => AnimeEntryType.ova,
        'ona' || 'web' => AnimeEntryType.ona,
        'special' || 'sp' || '特别篇' || '特別篇' => AnimeEntryType.special,
        _ => null,
      },
      // total_episodes counts database chapters, including specials. eps is
      // the source's declared main episode count. Never use candidate order.
      totalEpisodes: _positive(subject['eps'] ?? subject['eps_count']),
      durationMinutes: duration == null
          ? null
          : _positive(int.tryParse(duration.group(1)!)),
      summary: _text(subject['summary']),
      coverUrl: _endpoint.canonicalCoverUrl(_httpUrl(cover)),
      premiereDate: _date(subject['date'] ?? subject['air_date']),
      isFinished: end == null ? null : end.compareTo(today) <= 0,
      cast: cast,
      tags: _extractTags(subject['tags']),
    );
  }
}

List<String> _extractTags(Object? value) {
  if (value is! List) return const <String>[];
  final tags = <({String name, int count})>[];
  for (final item in value.whereType<Map>()) {
    final name = _text(item['name']);
    if (name == null) continue;
    tags.add((name: name, count: _positive(item['count']) ?? 0));
  }
  tags.sort((a, b) => b.count.compareTo(a.count));
  final seen = <String>{};
  final result = <String>[];
  for (final tag in tags) {
    if (seen.add(tag.name)) {
      result.add(tag.name);
      if (result.length >= 12) break;
    }
  }
  return result;
}

List<String> _extractCast(Object? value) {
  if (value is! List) return const <String>[];
  final seen = <String>{};
  final result = <String>[];
  for (final character in value.whereType<Map>()) {
    final actors = character['actors'];
    if (actors is! List) continue;
    for (final actor in actors.whereType<Map>()) {
      final name = _text(actor['name']);
      if (name == null) continue;
      if (seen.add(name)) {
        result.add(name);
        if (result.length >= 10) return result;
      }
    }
  }
  return result;
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
int? _positive(Object? value) => value is int && value > 0 ? value : null;
String? _httpUrl(String? value) {
  final uri = Uri.tryParse(value ?? '');
  return uri != null &&
          uri.host.isNotEmpty &&
          ['https', 'http'].contains(uri.scheme)
      ? value
      : null;
}

String? _date(Object? value) {
  final text = _text(value);
  if (text == null) return null;
  final direct = normalizeDateString(text);
  if (direct != null) return direct;
  final match = RegExp(r'^(\d{4})年(\d{1,2})月(\d{1,2})日$').firstMatch(text);
  if (match == null) return null;
  return normalizeDateString(
    '${match.group(1)}-${match.group(2)!.padLeft(2, '0')}-${match.group(3)!.padLeft(2, '0')}',
  );
}
