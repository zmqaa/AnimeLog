import 'package:animelog/application/ai_intake.dart';
import 'package:animelog/application/ai_settings.dart';
import 'package:animelog/application/manga_intake.dart';
import 'package:animelog/core/api/ai_intake.dart';
import 'package:animelog/core/api/manga_intake.dart';
import 'package:animelog/core/domain/manga_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ai_fixtures.dart';

class _MangaSource implements MangaMetadataSource {
  @override
  Future<List<MangaMetadataCandidate>> search(
    String title,
    RequestScope scope,
  ) async => [
    MangaMetadataCandidate(id: 1, title: '$title 上'),
    MangaMetadataCandidate(id: 2, title: '$title 下'),
  ];
}

void main() {
  test(
    'direct anime search and details work without AI configuration',
    () async {
      final ai = FixtureAi([]);
      final source = FixtureSource();
      final service = AiIntake(
        AiSettings(MemoryConfigurations(null), MemoryKeys(null), ai),
        source,
      );
      final result = await service.searchBangumi(' 星际牛仔 ', RequestScope());
      expect(source.searches, ['星际牛仔']);
      expect(source.detailCalls, 0);
      final details = await service.details(
        result.candidates.single,
        RequestScope(),
      );
      expect(details.sourceId, '253');
      expect(ai.calls, isEmpty);
    },
  );

  test('ambiguous manga matches skip AI even when configured', () async {
    final ai = FixtureAi([]);
    final service = MangaIntake(
      AiSettings(MemoryConfigurations(), MemoryKeys(), ai),
      _MangaSource(),
    );
    final result = await service.lookup('漫画', RequestScope());
    expect(result.candidates, hasLength(2));
    expect(result.warning, isNull);
    expect(ai.calls, isEmpty);
  });
}
