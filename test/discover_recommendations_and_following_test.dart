import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/discover/discover_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemBlockStore implements BlockRuleStore {
  @override
  Future<void> delete(String id) async {}

  @override
  Future<List<BlockRule>> loadAll() async => const <BlockRule>[];

  @override
  Future<void> upsert(BlockRule rule) async {}
}

class _FeedClient extends IwaraApiClient {
  _FeedClient(SettingsStore settings) : super(settings: settings, dio: Dio());
  final calls =
      <
        ({
          int page,
          VideoSort sort,
          String? author,
          bool subscribed,
          int limit,
          List<String> tags,
        })
      >[];
  var latest = DateTime.now().subtract(const Duration(minutes: 20));
  var related = 0, active = 0, peak = 0;
  @override
  Future<PageResult<VideoItem>> fetchVideos({
    int page = 0,
    int limit = 24,
    VideoSort sort = VideoSort.trending,
    ContentRating rating = ContentRating.all,
    List<String> tags = const [],
    String? date,
    String? userId,
    String? excludeVideoId,
    bool subscribed = false,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    calls.add((
      page: page,
      sort: sort,
      author: userId,
      subscribed: subscribed,
      limit: limit,
      tags: tags,
    ));
    active++;
    if (active > peak) peak = active;
    await Future<void>.value();
    active--;
    final author = userId ?? 'creator';
    final dateTime = author == 'a'
        ? latest.subtract(const Duration(hours: 1))
        : latest;
    return PageResult(
      page: page,
      limit: limit,
      count: 240,
      results: [
        if (subscribed || userId != null) ...[
          VideoItem(
            id: author,
            createdAt: dateTime,
            user: IwaraUser(id: author, name: 'Painter $author'),
          ),
          VideoItem(
            id: 'old',
            createdAt: latest.subtract(const Duration(days: 4)),
          ),
        ] else ...[
          const VideoItem(id: 'creator', title: 'Cold start'),
          VideoItem(id: '${sort.name}-$page', title: 'Batch $page'),
          VideoItem(id: '${sort.name}-$page'),
        ],
      ],
    );
  }

  @override
  Future<PageResult<VideoItem>> fetchRelatedVideos(
    String videoId, {
    int page = 0,
    int limit = 12,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    related++;
    return const PageResult(
      page: 0,
      limit: 12,
      count: 1,
      results: [VideoItem(id: 'related')],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingsStore settings;
  late _FeedClient api;
  late UserLibraryService library;
  late AuthService auth;
  late BlocklistService blocks;
  late DiscoverController feed;
  Future<void> setup({
    bool cloud = false,
    List<String> authors = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    settings = await SettingsStore.create();
    api = _FeedClient(settings);
    library = UserLibraryService(InMemoryUserLibraryStore());
    await library.init();
    await library.mergeFollowedAuthors([
      for (final id in authors) IwaraUser(id: id),
    ], IwaraSite.main);
    await library.mergeFollowedAuthors([
      const IwaraUser(id: 'other'),
    ], IwaraSite.ai);
    auth = AuthService(apiClient: api, settings: settings);
    if (cloud) {
      await settings.setAuthAccessToken('access');
      await settings.setAuthUserJson('{"id":"account"}');
    }
    await auth.init();
    blocks = BlocklistService(_MemBlockStore());
    feed = DiscoverController(
      apiClient: api,
      settings: settings,
      blocklist: blocks,
      userLibrary: library,
      authService: auth,
    );
    addTearDown(() {
      feed.dispose();
      auth.dispose();
      api.dispose();
    });
  }

  test(
    'recommended starts with trending then rotates, deduplicates and blends relevant history',
    () async {
      await setup();
      await library.recordWatch(const VideoItem(id: 'seed'), IwaraSite.main);
      await feed.loadInitial();
      expect(feed.feedTab, DiscoverFeedTab.recommended);
      expect(api.calls.single.page, 0);
      expect(api.calls.single.sort, VideoSort.trending);
      expect(api.calls.single.limit, 24);
      expect(api.related, 0);
      expect(feed.items.map((v) => v.id), ['creator', 'trending-0']);
      await feed.refreshRecommended();
      expect(feed.items.map((v) => v.id), ['trending-1', 'related']);
      expect(feed.lastRefreshHint, contains('2 个新视频'));
      await feed.loadMore();
      expect(feed.items.map((v) => v.id), [
        'trending-1',
        'related',
        'trending-2',
      ]);
      await feed.refreshRecommended();
      expect(feed.items.map((v) => v.id), ['popularity-2']);
      await feed.selectCategory(IwaraConstants.sidebarCategories[2]);
      await feed.refreshRecommended();
      expect(api.calls.last.tags, ['hmv']);
      expect(api.related, 2);
      expect(feed.hasActiveFilters, isTrue);
      await feed.clearCategory();
      expect(feed.hasActiveFilters, isFalse);
    },
  );
  test('scrolling before refresh skips previously visited pages', () async {
    await setup();
    await feed.loadInitial();
    await feed.loadMore();
    await feed.loadMore();
    await feed.refreshRecommended();
    expect(api.calls.map((call) => call.page), [0, 1, 2, 3]);
    expect(feed.items.single.id, 'trending-3');
    await feed.selectCategory(IwaraConstants.sidebarCategories.first);
    await feed.refreshRecommended();
    expect(api.calls.last.page, 1);
  });
  test(
    'cloud follows use subscribed, throttle checks, persist read time and reset dismissed banner',
    () async {
      await setup(cloud: true);
      await feed.checkFollowingUpdates();
      await feed.checkFollowingUpdates();
      expect(api.calls.single.subscribed, isTrue);
      expect(api.calls.single.sort, VideoSort.date);
      expect(feed.unreadFollowingCount, 1);
      await feed.dismissFollowingBanner();
      expect(feed.followingBannerDismissed, isTrue);
      expect(settings.lastSeenFollowingAt, api.latest.millisecondsSinceEpoch);
      await feed.checkFollowingUpdates(force: true);
      expect(feed.unreadFollowingCount, 0);
      api.latest = api.latest.add(const Duration(minutes: 1));
      await feed.checkFollowingUpdates(force: true);
      expect(feed.followingBannerDismissed, isFalse);
      expect(feed.unreadFollowingCount, 1);
      await feed.setFeedTab(DiscoverFeedTab.following);
      expect(feed.isUsingCloudFollowing, isTrue);
      expect(api.calls.last.subscribed, isTrue);
      expect(feed.unreadFollowingCount, 0);
      expect(settings.lastSeenFollowingAt, api.latest.millisecondsSinceEpoch);
      await feed.loadMore();
      expect(api.calls.last.page, 1);
    },
  );
  test(
    'local follows aggregate 12 same-site authors in batches of three and apply block rules',
    () async {
      await setup(authors: ['a', 'b', for (var i = 0; i < 12; i++) 'x$i']);
      await blocks.addRule(BlockRuleType.author, 'b');
      await feed.setFeedTab(DiscoverFeedTab.following);
      expect(api.calls, hasLength(12));
      expect(api.peak, 3);
      expect(
        api.calls.every(
          (r) =>
              !r.subscribed &&
              r.limit == 6 &&
              r.author != 'other' &&
              r.sort == VideoSort.date,
        ),
        isTrue,
      );
      expect(feed.hiddenCount, 1);
      expect(feed.items, hasLength(12));
      expect(feed.items.last.id, 'old');
      expect(feed.items[10].id, 'a');
      expect(feed.hasMore, isFalse);
    },
  );
  test(
    'image block rules cover author name, username, tag, title and body',
    () async {
      await setup();
      await blocks.addRule(BlockRuleType.author, 'creator');
      await blocks.addRule(BlockRuleType.keyword, 'skip');
      await blocks.addRule(BlockRuleType.tag, 'hmv');
      final filtered = blocks.filterImages(const [
        ImagePostItem(
          id: 'a',
          user: IwaraUser(id: '1', name: 'Creator'),
        ),
        ImagePostItem(
          id: 'b',
          user: IwaraUser(id: '2', username: 'Creator'),
        ),
        ImagePostItem(
          id: 'c',
          tags: [TagItem(id: 'hmv', type: 'category')],
        ),
        ImagePostItem(id: 'd', body: 'SKIP me'),
        ImagePostItem(id: 'e', title: 'skip'),
        ImagePostItem(id: 'kept'),
      ]);
      expect(filtered.hiddenCount, 5);
      expect(filtered.visible.single.id, 'kept');
    },
  );
  testWidgets(
    'home banner and badge show recent work and clear after viewing',
    (tester) async {
      await setup(authors: ['creator']);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: feed,
          child: MaterialApp(
            home: Scaffold(
              body: DiscoverPage(
                onJumpToSearch: () {},
                onJumpToSettings: () {},
                onJumpToSearchTag: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('你关注的创作者更新了 1 个新视频'), findsOneWidget);
      expect(find.text('关注更新'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.text('立即查看'));
      await tester.pumpAndSettle();
      expect(feed.feedTab, DiscoverFeedTab.following);
      expect(feed.unreadFollowingCount, 0);
      expect(find.text('立即查看'), findsNothing);
      expect(find.text('登录同步'), findsOneWidget);
    },
  );
}
