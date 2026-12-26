import 'dart:convert';

import 'package:animelog/core/api/ai_intake.dart';
import 'package:animelog/core/api/bangumi_endpoint.dart';
import 'package:animelog/data/remote/bangumi_api.dart';
import 'package:animelog/data/remote/json_http.dart';
import 'package:animelog/data/remote/manga_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('throttled manga details leave unique search hits usable', () async {
    var details = 0;
    final client = JsonHttp(
      createClient: () => MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'data': [
                {'type': 1, 'id': 1},
                for (final id in [3, 3, 1, 2, 4, 5])
                  {'id': id, 'type': 1, 'name': 'Book $id'},
              ],
            }),
            200,
          );
        }
        details++;
        return http.Response('', 429);
      }),
    );
    final scope = RequestScope();
    final results = await BangumiMangaSource(client).search('Book', scope);
    expect(results.map((entry) => entry.id), [3, 1, 2, 4, 5]);
    expect(results.every((entry) => !entry.detailLoaded), isTrue);
    expect(details, inInclusiveRange(1, 2));
    expect(scope.isCancelled, isFalse);
  });

  for (final type in [1, 2]) {
    for (final status in [401, 403, 429, 451]) {
      test('type $type stops after HTTP $status', () async {
        final calls = <String>[];
        final transport = JsonHttp(
          createClient: () => MockClient((request) async {
            calls.add(request.method);
            return http.Response('', status);
          }),
        );
        final api = BangumiApi(
          transport,
          const BangumiEndpointConfig().apiBaseUri,
        );
        await expectLater(
          api.search('title', RequestScope(), type: type, limit: 10),
          throwsA(
            isA<NetworkFailure>().having((e) => e.statusCode, 'status', status),
          ),
        );
        expect(calls, ['POST']);
      });
    }
  }

  test(
    'custom prefix survives and a missing route does not expose the title',
    () async {
      final urls = <Uri>[];
      final transport = JsonHttp(
        createClient: () => MockClient((request) async {
          urls.add(request.url);
          return http.Response('', 404);
        }),
      );
      const config = BangumiEndpointConfig(
        mirror: 'https://relay.example.org/bgm/',
      );
      final api = BangumiApi(transport, config.apiBaseUri);
      await expectLater(
        api.search('a/b', RequestScope(), type: 2, limit: 20),
        throwsA(isA<NetworkFailure>()),
      );
      expect(urls.single.path, '/bgm/v0/search/subjects');
      expect(config.mirrorImageHost, isNull);
    },
  );

  test('only ordinary official covers qualify for opt-in fallback', () {
    const defaults = BangumiEndpointConfig();
    final optedIn = defaults.copyWith(coverProxyFallback: true);
    final cover = Uri.parse('https://lain.bgm.tv/pic/cover/l/01/23/a.jpg');
    expect(defaults.coverCandidateUris(cover), [cover]);
    expect(optedIn.coverCandidateUris(cover).last.host, 'wsrv.nl');
    for (final uri in [
      cover.replace(host: '192.168.1.5'),
      cover.replace(query: 'token=private'),
      cover.replace(userInfo: 'user'),
      cover.replace(port: 8443),
      cover.replace(fragment: 'part'),
      cover.replace(path: '/other'),
    ]) {
      expect(optedIn.coverCandidateUris(uri), [uri]);
    }
  });

  test('custom port is removed from canonical cover', () {
    const config = BangumiEndpointConfig(
      mirror: 'https://api.example.org:8443',
    );
    expect(
      config.canonicalCoverUrl('https://lain.example.org:8443/pic/cover/a.jpg'),
      'https://lain.bgm.tv/pic/cover/a.jpg',
    );
  });
}
