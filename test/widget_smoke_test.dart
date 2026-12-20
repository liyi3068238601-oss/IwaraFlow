import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/app.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/comment.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/app_update_service.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemDownloadStore implements DownloadTaskStore {
  @override
  Future<void> delete(String id) async {}

  @override
  Future<List<DownloadTask>> loadAll() async => const <DownloadTask>[];

  @override
  Future<void> upsert(DownloadTask task) async {}
}

class _MemBlockStore implements BlockRuleStore {
  final List<BlockRule> _rules = <BlockRule>[];

  @override
  Future<void> delete(String id) async =>
      _rules.removeWhere((r) => r.id == id);

  @override
  Future<List<BlockRule>> loadAll() async => List<BlockRule>.from(_rules);

  @override
  Future<void> upsert(BlockRule rule) async => _rules.add(rule);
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

class _FakeIwaraApiClient extends IwaraApiClient {
  _FakeIwaraApiClient(SettingsStore settings)
      : super(settings: settings, dio: Dio());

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
    if (tags.contains('genshin_impact')) {
      return const PageResult<VideoItem>(
        page: 0,
        limit: 24,
        count: 1,
        results: <VideoItem>[
          VideoItem(
            id: 'genshin_1',
            title: 'Furina MMD Showcase',
            numViews: 9500,
            numLikes: 420,
            user: IwaraUser(id: 'u1', name: 'Creator Genshin', username: 'cg'),
            tags: <TagItem>[TagItem(id: 'genshin_impact', type: 'general')],
          ),
        ],
      );
    }

    return const PageResult<VideoItem>(
      page: 0,
      limit: 24,
      count: 2,
      results: <VideoItem>[
        VideoItem(
          id: 'v_visible',
          title: 'Miku Smooth Dance',
          numViews: 12000,
          numLikes: 560,
          user: IwaraUser(id: 'u1', name: 'Creator One', username: 'creator1'),
          tags: <TagItem>[TagItem(id: 'mmd', type: 'general')],
        ),
        VideoItem(
          id: 'v_blocked',
          title: 'Contains blocked_keyword here',
          numViews: 300,
          numLikes: 5,
          user: IwaraUser(id: 'u2', name: 'Creator Two', username: 'creator2'),
        ),
      ],
    );
  }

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
    if (query.contains('流萤')) {
      return const PageResult<VideoItem>(
        page: 0,
        limit: 24,
        count: 1,
        results: <VideoItem>[
          VideoItem(
            id: 'firefly_1',
            title: 'Firefly Star Rail MMD',
            numViews: 6600,
            numLikes: 320,
            user: IwaraUser(id: 'u3', name: 'Creator Firefly', username: 'cf'),
            tags: <TagItem>[TagItem(id: 'firefly', type: 'general')],
          ),
        ],
      );
    }
    return const PageResult<VideoItem>(
      page: 0,
      limit: 24,
      count: 0,
      results: <VideoItem>[],
    );
  }

  @override
  Future<PageResult<TagItem>> fetchTags({
    String filter = '',
    int page = 0,
    int limit = 20,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    return const PageResult<TagItem>(
      page: 0,
      limit: 20,
      count: 0,
      results: <TagItem>[],
    );
  }

  @override
  Future<PageResult<CommentItem>> fetchVideoComments(
    String videoId, {
    String? parentId,
    int page = 0,
    int limit = 20,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    return const PageResult<CommentItem>(
      page: 0,
      limit: 20,
      count: 0,
      results: <CommentItem>[],
    );
  }
}

void main() {
  testWidgets(
      'IwaraFlowApp renders 4 tabs, filters blocklist, and suggests CN/EN tags',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    late SettingsStore settings;
    late _FakeIwaraApiClient apiClient;
    late TagDictionaryService dict;
    late BlocklistService blocklist;
    late DownloadManager downloadManager;
    late _MemSearchHistoryStore historyStore;

    await tester.runAsync(() async {
      final tempDir =
          await Directory.systemTemp.createTemp('iwara_flow_widget_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      settings = await SettingsStore.create();
      apiClient = _FakeIwaraApiClient(settings);
      dict = TagDictionaryService(
        settings: settings,
        assetLoader: () async =>
            File('assets/data/tags_zh_en.json').readAsStringSync(),
        cacheDirectoryProvider: () async => tempDir,
      );
      blocklist = BlocklistService(_MemBlockStore());
      downloadManager = DownloadManager(
        store: _MemDownloadStore(),
        settings: settings,
        apiClient: apiClient,
        downloadsDirectoryProvider: () async => tempDir,
      );
      historyStore = _MemSearchHistoryStore();

      await dict.init();
      await blocklist.init();
      await blocklist.addRule(BlockRuleType.keyword, 'blocked_keyword');
      await downloadManager.init();
    });

    var checks = 0;
    final github = Dio();
    github.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
      checks++;
      expect(request.uri.host, 'api.github.com');
      handler.resolve(Response(
        requestOptions: request,
        statusCode: 200,
        data: {'tag_name': 'v1.0.1', 'body': '更新说明'},
      ));
    }));
    await tester.pumpWidget(
      IwaraFlowApp(
        updateService: AppUpdateService(settings: settings, dio: github),
        enableAutoUpdateCheck: true,
        settingsStore: settings,
        apiClient: apiClient,
        tagDictionary: dict,
        blocklist: blocklist,
        downloadManager: downloadManager,
        searchHistoryStore: historyStore,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('发现新版本'), findsOneWidget);
    await tester.tap(find.text('暂不更新'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(checks, 1);

    // 验证底部 4 个主导航 Tab
    expect(find.text('发现'), findsOneWidget);
    expect(find.text('搜索'), findsOneWidget);
    expect(find.text('下载'), findsOneWidget);
    expect(find.text('榜单'), findsOneWidget);

    // 发现页渲染可见视频且隐藏命中屏蔽词的视频
    expect(find.text('Miku Smooth Dance'), findsOneWidget);
    expect(find.text('Contains blocked_keyword here'), findsNothing);
    expect(find.text('已屏蔽 1 条'), findsOneWidget);

    // 切换到搜索 Tab，先验证关键词搜索流程（仅展示 SearchSort 选项与命中标签切换条）
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '流萤');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Firefly Star Rail MMD'), findsOneWidget);
    expect(find.text('相关度'), findsOneWidget);
    expect(find.text('最新'), findsOneWidget);
    expect(find.text('高赞'), findsOneWidget);
    expect(find.text('播放量'), findsOneWidget);
    expect(find.text('热门'), findsNothing);
    expect(find.text('人气'), findsNothing);
    expect(find.text('# 流萤 (firefly)'), findsOneWidget);

    // 清空关键词后验证纯标签筛选流程（恢复展示 VideoSort 选项）
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '原神');
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('标签筛选建议（点击添加标签条件）'), findsOneWidget);
    expect(find.text('原神 (genshin_impact)'), findsAtLeastNWidgets(1));

    // 点击标签建议芯片执行纯标签筛选搜索
    await tester.tap(find.text('原神 (genshin_impact)').first);
    await tester.pumpAndSettle();

    expect(find.text('Furina MMD Showcase'), findsOneWidget);
    expect(find.text('热门'), findsOneWidget);
    expect(find.text('人气'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 20)));
}
