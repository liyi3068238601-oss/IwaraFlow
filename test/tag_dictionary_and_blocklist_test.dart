import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';

class _InMemoryBlockRuleStore implements BlockRuleStore {
  final List<BlockRule> _items = <BlockRule>[];

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((r) => r.id == id);
  }

  @override
  Future<List<BlockRule>> loadAll() async => List<BlockRule>.from(_items);

  @override
  Future<void> upsert(BlockRule rule) async {
    _items.removeWhere((r) => r.id == rule.id);
    _items.insert(0, rule);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TagDictionaryService', () {
    test('loads bundled tags_zh_en.json and searches CN/EN tags', () async {
      final dict = TagDictionaryService();
      await dict.init();

      expect(dict.count, greaterThanOrEqualTo(100));
      expect(dict.translate('genshin_impact'), '原神');
      expect(dict.translate('dance'), '舞蹈');
      expect(dict.translate('nonexistent_tag_xyz'), 'nonexistent_tag_xyz');

      final genshinResults = dict.searchLocal('原神');
      expect(genshinResults, isNotEmpty);
      expect(genshinResults.first.id, 'genshin_impact');

      final danceResults = dict.searchLocal('舞蹈');
      expect(danceResults, isNotEmpty);
      expect(danceResults.first.id, 'dance');

      final mikuResults = dict.searchLocal('miku');
      expect(mikuResults.any((e) => e.id == 'hatsune_miku'), isTrue);
    });
  });

  group('BlocklistService', () {
    test('filters videos by keyword, tag, and author', () async {
      final service = BlocklistService(_InMemoryBlockRuleStore());
      await service.init();

      await service.addRule(BlockRuleType.keyword, 'spam_word');
      await service.addRule(BlockRuleType.tag, 'ai_generated');
      await service.addRule(BlockRuleType.author, 'bad_creator');

      final videos = <VideoItem>[
        const VideoItem(
          id: 'ok',
          title: 'Clean MMD Video',
          user: IwaraUser(id: 'u1', name: 'Good Author', username: 'good'),
          tags: <TagItem>[TagItem(id: 'mmd', type: 'general')],
        ),
        const VideoItem(
          id: 'bad_kw',
          title: 'Contains SPAM_WORD inside',
          user: IwaraUser(id: 'u2', name: 'Author 2', username: 'a2'),
        ),
        const VideoItem(
          id: 'bad_tag',
          title: 'Normal Title',
          tags: <TagItem>[TagItem(id: 'ai_generated', type: 'general')],
        ),
        const VideoItem(
          id: 'bad_author',
          title: 'Another Title',
          user: IwaraUser(id: 'u3', name: 'Bad', username: 'bad_creator'),
        ),
      ];

      final filtered = service.filterVideos(videos);
      expect(filtered.hiddenCount, 3);
      expect(filtered.visible.map((v) => v.id).toList(), <String>['ok']);

      final aiRule = service.rules.firstWhere((r) => r.value == 'ai_generated');
      await service.removeRule(aiRule.id);

      final afterRemove = service.filterVideos(videos);
      expect(afterRemove.hiddenCount, 2);
      expect(
        afterRemove.visible.map((v) => v.id).toList(),
        <String>['ok', 'bad_tag'],
      );
    });
  });
}
