import 'dart:io';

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

      expect(dict.count, greaterThanOrEqualTo(3000));
      expect(dict.translate('genshin_impact'), '原神');
      expect(dict.translate('dance'), '舞蹈');
      expect(dict.translate('nonexistent_tag_xyz'), 'nonexistent_tag_xyz');

      final genshinResults = dict.searchLocal('原神');
      expect(genshinResults, isNotEmpty);
      expect(genshinResults.first.id, 'genshin_impact');

      final danceResults = dict.searchLocal('舞蹈');
      expect(danceResults, isNotEmpty);
      expect(danceResults.first.id, 'dance');

      expect(dict.translate('hu_tao'), '胡桃');
      expect(dict.searchLocal('hatsune miku').first.id, 'hatsune_miku');
      expect(dict.searchLocal('流螢').first.id, 'firefly');
      expect(dict.lookup('firefly')!.subGroup, 'game');
      expect(dict.lookup('firefly')!.group, 'character');
      expect(dict.lookup('firefly')!.rank, 3);
      final mikuResults = dict.searchLocal('miku');
      expect(mikuResults.first.id, 'hatsune_miku');
      final hot = dict.hotTags();
      expect(hot, hasLength(10));
      expect(hot.first.id, 'genshin_impact');
      final discover = dict.discoverTags();
      expect(discover, hasLength(10));
      expect(discover, dict.discoverTags());
      expect(discover, isNot(dict.discoverTags(seed: 1)));
      for (final tag in [...hot, ...discover]) {
        expect(tag.hidden, isFalse);
        expect(tag.alias, isNull);
        expect(tag.rank, greaterThanOrEqualTo(2));
      }
      final count = dict.count;
      dict.registerObservedTags(const [
        TagItem(id: 'new_video_tag', type: 'general', sensitive: true),
        TagItem(id: 'NEW_VIDEO_TAG', type: 'general'),
        TagItem(id: 'GENSHIN_IMPACT', type: 'general'),
      ]);
      expect(dict.count, count + 1);
      expect(dict.translate('genshin_impact'), '原神');
      expect(dict.lookup('new_video_tag')!.sensitive, isTrue);
    });

    test(
      'upgrades a smaller cached dictionary and drops stale slugs',
      () async {
        final dir = await Directory.systemTemp.createTemp('tags_upgrade');
        addTearDown(() => dir.delete(recursive: true));
        await File(
          '${dir.path}/tags_dict_cache.json',
        ).writeAsString('{"tags":{"hutao":{}}}');
        final dict = TagDictionaryService(
          cacheDirectoryProvider: () async => dir,
        );
        await dict.init();
        expect(dict.count, greaterThanOrEqualTo(3000));
        expect(dict.lookup('hutao'), isNull);
        expect(dict.translate('hu_tao'), '胡桃');
      },
    );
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
      expect(afterRemove.visible.map((v) => v.id).toList(), <String>[
        'ok',
        'bad_tag',
      ]);
    });
  });
}
