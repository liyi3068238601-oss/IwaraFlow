import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _MemBlockStore implements BlockRuleStore {
  @override
  Future<void> delete(String id) async {}

  @override
  Future<List<BlockRule>> loadAll() async => const <BlockRule>[];

  @override
  Future<void> upsert(BlockRule rule) async {}
}

class _MemSearchHistoryStore implements SearchHistoryStore {
  final List<String> _queries = <String>[];

  @override
  Future<void> clear() async => _queries.clear();

  @override
  Future<List<String>> loadAll({int limit = 20}) async =>
      List<String>.from(_queries);

  @override
  Future<void> record(String query) async {
    _queries.remove(query);
    _queries.insert(0, query);
  }
}

class _StubSearchApiClient extends IwaraApiClient {
  _StubSearchApiClient(SettingsStore settings)
    : super(settings: settings, dio: Dio());

  final List<
    ({
      String query,
      int page,
      SearchSort sort,
      List<String> tags,
      ContentRating rating,
      TimelineFilter? timeline,
    })
  >
  searchCalls =
      <
        ({
          String query,
          int page,
          SearchSort sort,
          List<String> tags,
          ContentRating rating,
          TimelineFilter? timeline,
        })
      >[];

  final List<
    ({
      int page,
      VideoSort sort,
      List<String> tags,
      ContentRating rating,
      String? date,
    })
  >
  fetchCalls =
      <
        ({
          int page,
          VideoSort sort,
          List<String> tags,
          ContentRating rating,
          String? date,
        })
      >[];

  final tagCalls = <({String filter, int page, int limit})>[];

  @override
  Future<PageResult<TagItem>> fetchTags({
    String filter = '',
    int page = 0,
    int limit = 20,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    tagCalls.add((filter: filter, page: page, limit: limit));
    return PageResult(
      page: page,
      limit: limit,
      count: 31,
      results: [
        const TagItem(id: 'HATSUNE_MIKU', type: 'general'),
        TagItem(id: 'remote_$page', type: 'general'),
      ],
    );
  }

  Object? nextError;
  int nextCount = 24;

  @override
  Future<PageResult<VideoItem>> searchVideos({
    required String query,
    int page = 0,
    int limit = 24,
    SearchSort sort = SearchSort.relevance,
    List<String> tags = const <String>[],
    ContentRating rating = ContentRating.all,
    TimelineFilter? timeline,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    searchCalls.add((
      query: query,
      page: page,
      sort: sort,
      tags: List<String>.from(tags),
      rating: rating,
      timeline: timeline,
    ));
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
    return PageResult<VideoItem>(
      page: page,
      limit: limit,
      count: nextCount,
      results: <VideoItem>[
        VideoItem(
          id: 's_${page}_${sort.name}',
          title: '$query Result Page $page',
          rating: 'ecchi',
          createdAt: DateTime.utc(2024, 6, 15),
          tags: const <TagItem>[TagItem(id: 'firefly', type: 'general')],
        ),
      ],
    );
  }

  @override
  Future<PageResult<VideoItem>> fetchVideos({
    bool subscribed = false,
    int page = 0,
    int limit = 24,
    VideoSort sort = VideoSort.trending,
    ContentRating rating = ContentRating.all,
    List<String> tags = const <String>[],
    String? date,
    String? userId,
    String? excludeVideoId,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    fetchCalls.add((
      page: page,
      sort: sort,
      tags: List<String>.from(tags),
      rating: rating,
      date: date,
    ));
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
    return PageResult<VideoItem>(
      page: page,
      limit: limit,
      count: 1,
      results: <VideoItem>[
        VideoItem(
          id: 't_${page}_${sort.name}',
          title: 'Tag Browse Result',
          rating: 'ecchi',
          tags: tags.map((t) => TagItem(id: t, type: 'general')).toList(),
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IwaraApiClient.buildSearchQuery', () {
    test('builds keyword query with tags and rating filters in valid order', () {
      expect(IwaraApiClient.buildSearchQuery('  流萤  '), '流萤');
      expect(
        IwaraApiClient.buildSearchQuery(
          '流萤',
          tags: const <String>['dance', '60fps'],
        ),
        '流萤 {tags:[dance]} {tags:[60fps]}',
      );
      expect(
        IwaraApiClient.buildSearchQuery('流萤', rating: ContentRating.ecchi),
        '流萤 {rating=ecchi}',
      );
      expect(
        IwaraApiClient.buildSearchQuery(
          '流萤',
          tags: const <String>[' da nce,[{60}] '],
        ),
        '流萤 {tags:[dance60]}',
      );
      expect(
        IwaraApiClient.buildSearchQuery(
          '流萤 {rating=general}',
          rating: ContentRating.ecchi,
        ),
        '流萤 {rating=general}',
      );

      const yearTimeline = TimelineFilter.year(2024);
      final yearRange = yearTimeline.epochRangeSeconds!;
      expect(
        IwaraApiClient.buildSearchQuery(
          '流萤',
          tags: const <String>['dance'],
          rating: ContentRating.ecchi,
          timeline: yearTimeline,
        ),
        '流萤 {tags:[dance]} {rating=ecchi} {date: [${yearRange.start}..${yearRange.end}]}',
      );

      final customTimeline = TimelineFilter.range(
        start: DateTime.utc(2023, 5, 1),
        end: DateTime.utc(2023, 5, 10),
      );
      final customRange = customTimeline.epochRangeSeconds!;
      expect(
        IwaraApiClient.buildSearchQuery('', timeline: customTimeline),
        '{date: [${customRange.start}..${customRange.end}]}',
      );
      expect(
        IwaraApiClient.buildSearchQuery(
          '流萤 {date: [1..2]}',
          timeline: yearTimeline,
        ),
        '流萤 {date: [1..2]}',
      );
    });
  });

  group('IwaraApiClient.searchVideos', () {
    late SettingsStore settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
    });

    test(
      'sends type=videos, valid search sort, headers, and serialized query',
      () async {
        final dio = Dio();
        final adapter = _RecordingAdapter((options) async {
          return ResponseBody.fromString(
            jsonEncode(<String, dynamic>{
              'page': 0,
              'limit': 24,
              'count': 1,
              'results': <Map<String, dynamic>>[
                <String, dynamic>{'id': 'v1', 'title': 'Firefly Dance'},
              ],
            }),
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        });
        dio.httpClientAdapter = adapter;
        final client = IwaraApiClient(settings: settings, dio: dio);

        final defaultSortResult = await client.searchVideos(
          query: '流萤',
          tags: const <String>['dance'],
          rating: ContentRating.ecchi,
        );
        expect(defaultSortResult.results.single.id, 'v1');

        final firstReq = adapter.requests.first;
        expect(firstReq.uri.path, '/search');
        expect(firstReq.uri.queryParameters['type'], 'videos');
        expect(firstReq.uri.queryParameters['sort'], 'relevance');
        expect(
          firstReq.uri.queryParameters['query'],
          '流萤 {tags:[dance]} {rating=ecchi}',
        );
        expect(firstReq.uri.queryParameters['page'], '0');
        expect(firstReq.uri.queryParameters['limit'], '24');
        expect(firstReq.headers['x-site'], 'www.iwara.tv');

        await client.searchVideos(query: '流萤', sort: SearchSort.views);
        expect(adapter.requests.last.uri.queryParameters['sort'], 'views');
      },
    );

    test(
      'localizes HTTP 500 errors.serverError into friendly IwaraApiException',
      () async {
        final dio = Dio();
        dio.httpClientAdapter = _RecordingAdapter((_) async {
          return ResponseBody.fromString(
            jsonEncode(<String, dynamic>{'message': 'errors.serverError'}),
            500,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        });
        final client = IwaraApiClient(settings: settings, dio: dio);

        await expectLater(
          client.searchVideos(query: '流萤'),
          throwsA(
            isA<IwaraApiException>()
                .having((e) => e.statusCode, 'statusCode', 500)
                .having((e) => e.message, 'message', contains('服务器内部错误 (500)')),
          ),
        );
      },
    );
  });

  group('IwaraSearchController', () {
    late SettingsStore settings;
    late _StubSearchApiClient apiClient;
    late TagDictionaryService dict;
    late BlocklistService blocklist;
    late _MemSearchHistoryStore history;
    late Directory tempDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
      apiClient = _StubSearchApiClient(settings);
      tempDir = await Directory.systemTemp.createTemp('iwara_search_test_');
      dict = TagDictionaryService(
        settings: settings,
        assetLoader: () async =>
            File('assets/data/tags_zh_en.json').readAsStringSync(),
        cacheDirectoryProvider: () async => tempDir,
      );
      blocklist = BlocklistService(_MemBlockStore());
      history = _MemSearchHistoryStore();
      await dict.init();
      await blocklist.init();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'exclusive tag browsing sends only the selected ID to /videos sorted by date',
      () async {
        final adapter = _RecordingAdapter(
          (_) async => ResponseBody.fromString(
            '{"page":0,"count":0,"limit":24,"results":[]}',
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        final client = IwaraApiClient(
          settings: settings,
          dio: Dio()..httpClientAdapter = adapter,
        );
        final controller = IwaraSearchController(
          apiClient: client,
          settings: settings,
          tagDictionary: dict,
          blocklist: blocklist,
          historyStore: history,
        );
        addTearDown(controller.dispose);
        await controller.addTagFilter('dance');
        await controller.executeSearch(overrideQuery: '旧关键词');
        await controller.openTagExclusively('firefly');
        final request = adapter.requests.last.uri;
        expect(request.path, '/videos');
        expect(request.queryParameters, {
          'tags': 'firefly',
          'page': '0',
          'limit': '24',
          'sort': 'date',
        });
      },
    );

    test(
      'separates keyword sort from tag browse, preserves activeQuery on loadMore, and cleanly handles errors',
      () async {
        final controller = IwaraSearchController(
          apiClient: apiClient,
          settings: settings,
          tagDictionary: dict,
          blocklist: blocklist,
          historyStore: history,
        );
        addTearDown(controller.dispose);

        // 1. 关键词搜索默认走 relevance 并匹配精确标签 firefly
        apiClient.nextCount = 48;
        await controller.executeSearch(overrideQuery: '流萤');
        expect(controller.isKeywordSearch, isTrue);
        expect(controller.activeQuery, '流萤');
        expect(apiClient.searchCalls.last.query, '流萤');
        expect(apiClient.searchCalls.last.sort, SearchSort.relevance);
        expect(
          controller.matchedQueryTags.map((e) => e.id),
          contains('firefly'),
        );

        // 2. 切换搜索排序为 views 并重新请求
        apiClient.nextCount = 48;
        await controller.setSearchSort(SearchSort.views);
        expect(apiClient.searchCalls.last.sort, SearchSort.views);

        // 3. 输入框草稿变化不影响已有结果集翻页
        controller.onInputChanged('other');
        await controller.loadMore();
        expect(apiClient.searchCalls.last.query, '流萤');
        expect(apiClient.searchCalls.last.page, 1);
        expect(apiClient.searchCalls.last.sort, SearchSort.views);

        // 4. 切换到标签浏览后走 fetchVideos + VideoSort.date
        await controller.switchToTagFilter('firefly');
        expect(controller.isKeywordSearch, isFalse);
        expect(controller.activeQuery, isEmpty);
        expect(controller.selectedTags, <String>['firefly']);
        expect(apiClient.fetchCalls.last.tags, <String>['firefly']);
        expect(apiClient.fetchCalls.last.sort, VideoSort.date);

        // 5. CloudflareChallengeException 与 IwaraApiException 分别正确归类
        apiClient.nextError = CloudflareChallengeException(
          Uri.parse('https://apiq.iwara.tv/search'),
        );
        await controller.executeSearch(overrideQuery: '流萤');
        expect(controller.isCloudflareError, isTrue);
        expect(controller.errorMessage, contains('Cloudflare'));

        apiClient.nextError = IwaraApiException(
          '服务器内部错误 (500)',
          statusCode: 500,
        );
        await controller.executeSearch(overrideQuery: '流萤');
        expect(controller.isCloudflareError, isFalse);
        expect(controller.errorMessage, '服务器内部错误 (500)');
        expect(
          controller.errorMessage,
          isNot(startsWith('IwaraApiException(')),
        );
      },
    );

    test(
      'opening one tag resets keywords, previously selected tags, date and sort',
      () async {
        final controller = IwaraSearchController(
          apiClient: apiClient,
          settings: settings,
          tagDictionary: dict,
          blocklist: blocklist,
          historyStore: history,
        );
        addTearDown(controller.dispose);
        await controller.setSort(VideoSort.likes);
        await controller.addTagFilter('dance');
        await controller.setTimeline(const TimelineFilter.year(2024));
        await controller.executeSearch(overrideQuery: '流萤');
        controller.onInputChanged('原神');
        await controller.openTagExclusively('hu_tao');
        expect(controller.query, isEmpty);
        expect(controller.activeQuery, isEmpty);
        expect(controller.tagSuggestions, isEmpty);
        expect(controller.selectedTags, ['hu_tao']);
        expect(apiClient.fetchCalls.last.tags, ['hu_tao']);
        expect(apiClient.fetchCalls.last.sort, VideoSort.date);
        expect(apiClient.fetchCalls.last.date, isNull);
        expect(controller.items.single.id, 't_0_date');
      },
    );

    test(
      'normalizes suggestions and paginates tags after deduplicated local hits',
      () async {
        final controller = IwaraSearchController(
          apiClient: apiClient,
          settings: settings,
          tagDictionary: dict,
          blocklist: blocklist,
          historyStore: history,
        );
        addTearDown(controller.dispose);
        controller.onInputChanged('  Hatsune  Miku ');
        await Future<void>.delayed(const Duration(milliseconds: 320));
        expect(apiClient.tagCalls.single, (
          filter: 'hatsune_miku',
          page: 0,
          limit: 24,
        ));
        await controller.searchAllTags('hatsune miku');
        expect(apiClient.tagCalls.last, (
          filter: 'hatsune_miku',
          page: 0,
          limit: 30,
        ));
        expect(controller.tagBrowserItems.first.id, 'hatsune_miku');
        expect(controller.tagBrowserItems.first.zhCn, '初音未来');
        expect(controller.tagBrowserHasMore, isTrue);
        await controller.loadMoreAllTags();
        expect(apiClient.tagCalls.last.page, 1);
        expect(controller.tagBrowserHasMore, isFalse);
        final ids = controller.tagBrowserItems.map((e) => e.id.toLowerCase());
        expect(
          ids,
          containsAllInOrder(['hatsune_miku', 'remote_0', 'remote_1']),
        );
        expect(ids.toSet().length, ids.length);
        await controller.searchAllTags('');
        expect(controller.tagBrowserItems.first.id, 'genshin_impact');
        expect(apiClient.tagCalls.last.filter, isEmpty);
      },
    );

    test(
      'supports timeline year, year-month, and custom range routing',
      () async {
        final controller = IwaraSearchController(
          apiClient: apiClient,
          settings: settings,
          tagDictionary: dict,
          blocklist: blocklist,
          historyStore: history,
        );
        addTearDown(controller.dispose);

        // 1. 仅按年份浏览（无关键词）：走 fetchVideos + date='2024'
        await controller.setTimeline(const TimelineFilter.year(2024));
        expect(controller.hasSearched, isTrue);
        expect(controller.usesSearchEndpoint, isFalse);
        expect(apiClient.fetchCalls.last.date, '2024');
        expect(apiClient.fetchCalls.last.sort, VideoSort.date);

        // 2. 年份 + 月份 + 标签：走 fetchVideos + date='2024-7'
        await controller.addTagFilter('mmd');
        await controller.setTimeline(const TimelineFilter.year(2024, month: 7));
        expect(apiClient.fetchCalls.last.date, '2024-7');
        expect(apiClient.fetchCalls.last.tags, <String>['mmd']);

        // 3. 关键词 + 年份：走 searchVideos 并携带 timeline
        await controller.executeSearch(overrideQuery: '流萤');
        expect(controller.usesSearchEndpoint, isTrue);
        expect(apiClient.searchCalls.last.query, '流萤');
        expect(
          apiClient.searchCalls.last.timeline,
          const TimelineFilter.year(2024, month: 7),
        );

        // 4. 自定义日期区间（无关键词）：自动切换至 /search 端点
        await controller.clearSearch();
        final range = TimelineFilter.range(
          start: DateTime.utc(2024, 1, 1),
          end: DateTime.utc(2024, 12, 31),
        );
        await controller.setTimeline(range);
        expect(controller.hasSearched, isTrue);
        expect(controller.usesSearchEndpoint, isTrue);
        expect(apiClient.searchCalls.last.query, isEmpty);
        expect(apiClient.searchCalls.last.timeline, range);
      },
    );
  });
}
