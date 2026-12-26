import '../../core/anime_log_core.dart';
import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
import '../../core/api/manga_intake.dart';
import 'bangumi_api.dart';
import 'json_http.dart';

class BangumiMangaSource implements MangaMetadataSource {
  final JsonHttp transport;
  final Uri? baseUrl;
  final BangumiEndpointConfig Function()? resolveEndpoint;

  BangumiMangaSource(this.transport, {this.baseUrl, this.resolveEndpoint});

  BangumiEndpointConfig get _endpoint =>
      resolveEndpoint?.call() ?? const BangumiEndpointConfig();

  BangumiApi get _api => BangumiApi(transport, baseUrl ?? _endpoint.apiBaseUri);

  @override
  Future<List<MangaMetadataCandidate>> search(
    String title,
    RequestScope scope,
  ) async {
    final api = _api;
    final rawList = await api.search(title, scope, type: 1, limit: 10);
    // Keep usable search results even when optional details are unavailable.
    final candidates = <MangaMetadataCandidate>[];
    final ids = <int>{};
    for (final item in rawList) {
      if (item is! Map<String, dynamic> || item['type'] != 1) continue;
      try {
        final candidate = mapSubject(item, detailLoaded: false);
        if (ids.add(candidate.id)) candidates.add(candidate);
        if (candidates.length == 10) break;
      } on NetworkFailure {
        // A malformed hit should not hide the other matches.
      }
    }
    scope.check();
    if (candidates.isEmpty) return const [];

    final details = RequestScope(budget: const Duration(seconds: 6));
    void stop() => details.cancel();
    scope.attach(stop);
    var next = 0;
    Future<void> enrich() async {
      while (!details.isCancelled && next < candidates.length && next < 5) {
        final index = next++;
        try {
          scope.check();
          final subject = await _details(api, candidates[index].id, details);
          candidates[index] = mapSubject(subject, detailLoaded: true);
        } on NetworkFailure catch (failure) {
          if (failure.stopsFallback) stop();
        }
      }
    }

    try {
      await Future.wait([enrich(), enrich()]);
      scope.check();
      return candidates;
    } finally {
      scope.detach(stop);
      stop();
    }
  }

  Future<Map<String, dynamic>> _details(
    BangumiApi api,
    int id,
    RequestScope scope,
  ) async {
    final response = await transport.json(
      'GET',
      api.uri('/v0/subjects/$id'),
      scope,
      headers: BangumiApi.headers,
      source: true,
    );
    if (response is! Map<String, dynamic> ||
        response['id'] != id ||
        response['type'] != 1) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }
    return response;
  }

  MangaMetadataCandidate mapSubject(
    Map<String, dynamic> subject, {
    required bool detailLoaded,
  }) {
    final original = _text(subject['name']);
    final title = _text(subject['name_cn']) ?? original;
    final id = subject['id'];
    if (title == null || title.length > 500 || id is! int || id <= 0) {
      throw const NetworkFailure(NetworkFailureKind.source);
    }

    final startValue = _firstInfoboxValue(subject, RegExp(r'^(?:开始|连载开始)$'));
    final endValue = _firstInfoboxValue(subject, RegExp(r'^(?:结束|连载结束)$'));
    final publicationValue = _firstInfoboxValue(
      subject,
      RegExp(r'^(?:状态|连载状态)$'),
    );
    final volumeValue = _firstInfoboxValue(subject, RegExp(r'^(?:册数|卷数)$'));
    final chapterValue = _firstInfoboxValue(subject, RegExp(r'^(?:话数|章节数)$'));
    final finished =
        endValue != null ||
        (publicationValue != null &&
            RegExp(r'完结|終了', caseSensitive: false).hasMatch(publicationValue));
    final ongoing =
        publicationValue != null &&
        RegExp(
          r'连载中|連載中|ongoing',
          caseSensitive: false,
        ).hasMatch(publicationValue);
    final images = subject['images'];
    final cover = images is Map
        ? _text(images['large']) ??
              _text(images['common']) ??
              _text(images['medium'])
        : null;

    return MangaMetadataCandidate(
      id: id,
      title: title,
      originalTitle: original == title ? null : original,
      aliases: _infoboxValues(subject, RegExp(r'^(?:别名|又名)$')),
      authors: _infoboxValues(subject, RegExp(r'^(?:作者|原作)$')),
      illustrators: _infoboxValues(subject, RegExp(r'^(?:作画|插画)$')),
      publishers: _infoboxValues(subject, RegExp(r'^(?:出版社)$')),
      serializations: _infoboxValues(subject, RegExp(r'^(?:连载杂志|连载平台)$')),
      releaseDate: _date(subject['date'] ?? subject['air_date']),
      startDate: _date(startValue),
      endDate: _date(endValue),
      volumeCount: _positive(subject['volumes']) ?? _positive(volumeValue),
      chapterCount: _positive(subject['eps']) ?? _positive(chapterValue),
      isFinished: finished
          ? true
          : ongoing
          ? false
          : null,
      coverUrl: _endpoint.canonicalCoverUrl(_httpUrl(cover)),
      summary: _text(subject['summary']),
      tags: _tags(subject['tags']),
      detailLoaded: detailLoaded,
    );
  }
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

int? _positive(Object? value) {
  if (value is int && value > 0) return value;
  if (value is num &&
      value.isFinite &&
      value > 0 &&
      value == value.roundToDouble()) {
    return value.toInt();
  }
  final match = RegExp(r'\d+').firstMatch('$value');
  final parsed = match == null ? null : int.tryParse(match.group(0)!);
  return parsed != null && parsed > 0 ? parsed : null;
}

List<String> _infoboxValues(Map<String, dynamic> subject, RegExp keys) {
  final infobox = subject['infobox'];
  if (infobox is! List) return const [];
  return uniqueStrings(
    infobox
        .whereType<Map>()
        .where((item) {
          final key = item['key'];
          return key is String && keys.hasMatch(key.trim());
        })
        .expand((item) => _flatten(item['value'])),
  );
}

String? _firstInfoboxValue(Map<String, dynamic> subject, RegExp keys) {
  final values = _infoboxValues(subject, keys);
  return values.isEmpty ? null : values.first;
}

Iterable<String> _flatten(Object? value) sync* {
  if (value is String || value is num) {
    final text = '$value'.trim();
    if (text.isNotEmpty) yield text;
    return;
  }
  if (value is List) {
    for (final item in value) {
      yield* _flatten(item);
    }
    return;
  }
  if (value is Map) {
    if (value['v'] is String || value['v'] is num) {
      yield* _flatten(value['v']);
      return;
    }
    for (final item in value.values) {
      yield* _flatten(item);
    }
  }
}

List<String> _tags(Object? value) {
  if (value is! List) return const [];
  final tags = <({String name, int count})>[];
  for (final item in value.whereType<Map>()) {
    final name = _text(item['name']);
    if (name == null) continue;
    tags.add((name: name, count: _positive(item['count']) ?? 0));
  }
  tags.sort((a, b) => b.count.compareTo(a.count));
  return uniqueStrings(tags.take(12).map((tag) => tag.name));
}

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
  final embedded = RegExp(r'(\d{4})[-年/.](\d{1,2})[-月/.](\d{1,2})')
      .firstMatch(text);
  final found = match ?? embedded;
  if (found == null) return null;
  return normalizeDateString(
    '${found.group(1)}-${found.group(2)!.padLeft(2, '0')}-${found.group(3)!.padLeft(2, '0')}',
  );
}
