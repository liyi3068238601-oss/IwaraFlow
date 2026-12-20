import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/comment.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/player/video_comments_controller.dart';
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

class _StubCommentsAndDiscoverClient extends IwaraApiClient {
  _StubCommentsAndDiscoverClient(SettingsStore settings)
      : super(settings: settings, dio: Dio());

  final List<({String videoId, String? parentId, int page, int limit})>
      commentCalls =
      <({String videoId, String? parentId, int page, int limit})>[];
  final List<({int page, VideoSort sort, ContentRating rating, String? date})>
      videoCalls =
      <({int page, VideoSort sort, ContentRating rating, String? date})>[];

  Object? nextCommentError;
  PageResult<CommentItem> Function(String videoId, String? parentId, int page)?
      onFetchComments;

  @override
  Future<PageResult<CommentItem>> fetchVideoComments(
    String videoId, {
    String? parentId,
    int page = 0,
    int limit = 20,
    IwaraSite? site,
    CancelToken? cancelToken,
  }) async {
    commentCalls.add((
      videoId: videoId,
      parentId: parentId,
      page: page,
      limit: limit,
    ));
    if (nextCommentError != null) {
      final err = nextCommentError!;
      nextCommentError = null;
      throw err;
    }
    if (onFetchComments != null) {
      return onFetchComments!(videoId, parentId, page);
    }
    return const PageResult<CommentItem>(
      page: 0,
      limit: 20,
      count: 0,
      results: <CommentItem>[],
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
    videoCalls.add((page: page, sort: sort, rating: rating, date: date));
    return PageResult<VideoItem>(
      page: page,
      limit: limit,
      count: 1,
      results: <VideoItem>[
        VideoItem(
          id: 'd_${date ?? 'all'}',
          title: 'Discover ${date ?? 'all'}',
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommentItem.fromJson', () {
    test('parses comment fields, nested parent map, parent string, and isEdited',
        () {
      final created = DateTime.utc(2025, 3, 1, 10, 0, 0);
      final editedAt = DateTime.utc(2025, 3, 1, 10, 5, 0);
      final item = CommentItem.fromJson(<String, dynamic>{
        'id': 'c1',
        'body': '  Great choreography!  ',
        'numReplies': 2,
        'approved': true,
        'videoId': 'v1',
        'createdAt': created.toIso8601String(),
        'updatedAt': editedAt.toIso8601String(),
        'user': <String, dynamic>{
          'id': 'u1',
          'name': 'Alice',
          'username': 'alice',
        },
        'parent': <String, dynamic>{
          'id': 'p0',
          'body': 'Parent text',
        },
      });

      expect(item.id, 'c1');
      expect(item.displayBody, 'Great choreography!');
      expect(item.numReplies, 2);
      expect(item.hasReplies, isTrue);
      expect(item.approved, isTrue);
      expect(item.isEdited, isTrue);
      expect(item.user?.displayName, 'Alice');
      expect(item.parent?.id, 'p0');
      expect(item.parentId, 'p0');

      final stringParent = CommentItem.fromJson(<String, dynamic>{
        'id': 'c2',
        'body': 'Reply',
        'parent': 'p_str',
        'createdAt': created.toIso8601String(),
        'updatedAt': created.toIso8601String(),
      });
      expect(stringParent.parent, isNull);
      expect(stringParent.parentId, 'p_str');
      expect(stringParent.user, isNull);
      expect(stringParent.isEdited, isFalse);
    });
  });

  group('TimelineFilter & FormatUtils.formatTimelineDate', () {
    test('handles all, year, year-month, and range filters accurately', () {
      const all = TimelineFilter.all();
      expect(all.isActive, isFalse);
      expect(all.videosApiDateParam, isNull);
      expect(all.searchQueryBlock, isNull);
      expect(all.shortLabel, '不限');

      const y2024 = TimelineFilter.year(2024);
      expect(y2024.isActive, isTrue);
      expect(y2024.isCustomRange, isFalse);
      expect(y2024.videosApiDateParam, '2024');
      expect(y2024.shortLabel, '2024年');
      expect(y2024.startDateLabel, '2024年1月1日');
      expect(y2024.endDateLabel, '2024年12月31日');

      final y2024Range = y2024.epochRangeSeconds!;
      expect(
        y2024Range.start,
        DateTime.utc(2024, 1, 1).millisecondsSinceEpoch ~/ 1000,
      );
      expect(
        y2024Range.end,
        DateTime.utc(2025, 1, 1).millisecondsSinceEpoch ~/ 1000 - 1,
      );
      expect(
        y2024.searchQueryBlock,
        '{date: [${y2024Range.start}..${y2024Range.end}]}',
      );
      expect(
        y2024.matchesVideo(
          VideoItem(id: '1', createdAt: DateTime.utc(2024, 12, 31, 23, 59)),
        ),
        isTrue,
      );
      expect(
        y2024.matchesVideo(
          VideoItem(id: '2', createdAt: DateTime.utc(2025, 1, 1, 0, 0)),
        ),
        isFalse,
      );

      const ym = TimelineFilter.year(2024, month: 2);
      expect(ym.videosApiDateParam, '2024-2');
      expect(ym.shortLabel, '2024年2月');
      expect(ym.endDateLabel, '2024年2月29日');

      final swapped = TimelineFilter.range(
        start: DateTime.utc(2023, 10, 15),
        end: DateTime.utc(2023, 10, 1),
      );
      expect(swapped.isCustomRange, isTrue);
      expect(swapped.videosApiDateParam, isNull);
      expect(swapped.shortLabel, '2023.10.1-2023.10.15');

      final years = TimelineFilter.availableYears(nowYear: 2026);
      expect(years.first, 2026);
      expect(years.last, 2010);
      expect(years.length, 17);
    });

    test('FormatUtils.formatTimelineDate omits current year and preserves past years',
        () {
      final ref = DateTime(2026, 12, 17);
      expect(
        FormatUtils.formatTimelineDate(DateTime(2026, 4, 25), now: ref),
        '4月25日',
      );
      expect(
        FormatUtils.formatTimelineDate(DateTime(2023, 8, 9), now: ref),
        '2023-08-09',
      );
      expect(FormatUtils.formatTimelineDate(null, now: ref), '');
    });
  });

  group('IwaraApiClient.fetchVideoComments', () {
    late SettingsStore settings;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
    });

    test('fetches top-level comments and nested replies with parent param',
        () async {
      final dio = Dio();
      final adapter = _RecordingAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode(<String, dynamic>{
            'page': 0,
            'limit': 20,
            'count': 1,
            'results': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'c1',
                'body': 'Nice motion!',
                'numReplies': 1,
                'user': <String, dynamic>{'id': 'u1', 'name': 'User One'},
              },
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

      final topPage = await client.fetchVideoComments('vid123');
      expect(topPage.results.single.id, 'c1');
      expect(adapter.requests.first.uri.path, '/video/vid123/comments');
      expect(adapter.requests.first.uri.queryParameters['page'], '0');
      expect(adapter.requests.first.uri.queryParameters['limit'], '20');
      expect(
        adapter.requests.first.uri.queryParameters.containsKey('parent'),
        isFalse,
      );

      await client.fetchVideoComments('vid123', parentId: 'c1', page: 1);
      expect(adapter.requests.last.uri.queryParameters['parent'], 'c1');
      expect(adapter.requests.last.uri.queryParameters['page'], '1');
    });

    test('throws IwaraApiException on malformed payload and CloudflareChallengeException on challenge',
        () async {
      final dio = Dio();
      dio.httpClientAdapter = _RecordingAdapter((_) async {
        return ResponseBody.fromString(
          '[]',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });
      final client = IwaraApiClient(settings: settings, dio: dio);
      await expectLater(
        client.fetchVideoComments('vid123'),
        throwsA(isA<IwaraApiException>()),
      );

      dio.httpClientAdapter = _RecordingAdapter((_) async {
        return ResponseBody.fromString(
          'Just a moment...',
          403,
          headers: <String, List<String>>{
            'cf-mitigated': <String>['challenge'],
          },
        );
      });
      await expectLater(
        client.fetchVideoComments('vid123'),
        throwsA(isA<CloudflareChallengeException>()),
      );
    });
  });

  group('VideoCommentsController & DiscoverController', () {
    late SettingsStore settings;
    late _StubCommentsAndDiscoverClient client;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
      client = _StubCommentsAndDiscoverClient(settings);
    });

    test('loads comments, paginates, toggles cached replies, and handles errors',
        () async {
      client.onFetchComments = (videoId, parentId, page) {
        if (parentId == null) {
          if (page == 0) {
            return const PageResult<CommentItem>(
              page: 0,
              limit: 20,
              count: 25,
              results: <CommentItem>[
                CommentItem(id: 'c1', body: 'First', numReplies: 22),
              ],
            );
          }
          return const PageResult<CommentItem>(
            page: 1,
            limit: 20,
            count: 25,
            results: <CommentItem>[
              CommentItem(id: 'c2', body: 'Second', numReplies: 0),
            ],
          );
        }
        return PageResult<CommentItem>(
          page: page,
          limit: 20,
          count: 22,
          results: <CommentItem>[
            CommentItem(id: 'r_$page', body: 'Reply page $page', parentId: 'c1'),
          ],
        );
      };

      final controller = VideoCommentsController(
        videoId: 'v1',
        site: IwaraSite.main,
        apiClient: client,
        autoPrefetchPreviews: false,
      );
      addTearDown(controller.dispose);

      await controller.loadInitial();
      expect(controller.comments.map((c) => c.id), <String>['c1']);
      expect(controller.totalCount, 25);
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      expect(controller.comments.map((c) => c.id), <String>['c1', 'c2']);
      expect(controller.hasMore, isFalse);

      // 首次展开回复 -> 发起请求；收起再展开 -> 复用缓存不重复请求
      await controller.toggleReplies(controller.comments.first);
      expect(controller.repliesFor('c1')?.isExpanded, isTrue);
      expect(controller.repliesFor('c1')?.items.single.id, 'r_0');
      expect(controller.repliesFor('c1')?.hasMore, isTrue);

      final callsAfterFirstExpand = client.commentCalls.length;
      await controller.toggleReplies(controller.comments.first);
      expect(controller.repliesFor('c1')?.isExpanded, isFalse);
      await controller.toggleReplies(controller.comments.first);
      expect(controller.repliesFor('c1')?.isExpanded, isTrue);
      expect(client.commentCalls.length, callsAfterFirstExpand);

      await controller.loadMoreReplies('c1');
      expect(
        controller.repliesFor('c1')?.items.map((r) => r.id),
        <String>['r_0', 'r_1'],
      );
      expect(controller.repliesFor('c1')?.hasMore, isFalse);

      // 错误分类校验
      client.nextCommentError =
          CloudflareChallengeException(Uri.parse('https://apiq.iwara.tv'));
      await controller.loadInitial();
      expect(controller.isCloudflareError, isTrue);

      client.nextCommentError = IwaraApiException('服务器内部错误 (500)', statusCode: 500);
      await controller.loadInitial();
      expect(controller.isCloudflareError, isFalse);
      expect(controller.errorMessage, '服务器内部错误 (500)');
    });

    test('DiscoverController passes date parameter for year timeline and clears on reset',
        () async {
      final blocklist = BlocklistService(_MemBlockStore());
      await blocklist.init();
      final discover = DiscoverController(
        apiClient: client,
        settings: settings,
        blocklist: blocklist,
      );
      addTearDown(discover.dispose);

      await discover.setTimeline(const TimelineFilter.year(2024));
      expect(client.videoCalls.last.date, '2024');
      expect(discover.hasActiveFilters, isTrue);

      await discover.setTimeline(const TimelineFilter.year(2024, month: 7));
      expect(client.videoCalls.last.date, '2024-7');

      await discover.resetFilters();
      expect(discover.timeline, const TimelineFilter.all());
      expect(client.videoCalls.last.date, isNull);
    });

    test('VideoCommentsController prefetches reply previews without auto-expanding',
        () async {
      client.onFetchComments = (videoId, parentId, page) {
        if (parentId == null) {
          return const PageResult<CommentItem>(
            page: 0,
            limit: 20,
            count: 1,
            results: <CommentItem>[
              CommentItem(id: 'c_pre', body: 'Parent', numReplies: 3),
            ],
          );
        }
        return const PageResult<CommentItem>(
          page: 0,
          limit: 20,
          count: 3,
          results: <CommentItem>[
            CommentItem(id: 'rp_1', body: 'Reply 1', parentId: 'c_pre'),
            CommentItem(id: 'rp_2', body: 'Reply 2', parentId: 'c_pre'),
            CommentItem(id: 'rp_3', body: 'Reply 3', parentId: 'c_pre'),
          ],
        );
      };

      final controller = VideoCommentsController(
        videoId: 'v2',
        site: IwaraSite.main,
        apiClient: client,
        autoPrefetchPreviews: true,
      );
      addTearDown(controller.dispose);

      await controller.loadInitial();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final prefetched = controller.repliesFor('c_pre');
      expect(prefetched, isNotNull);
      expect(prefetched!.isExpanded, isFalse);
      expect(prefetched.hasLoaded, isTrue);
      expect(prefetched.items.length, 3);

      final callsBeforeTap = client.commentCalls.length;
      await controller.toggleReplies(controller.comments.first);
      expect(controller.repliesFor('c_pre')?.isExpanded, isTrue);
      expect(client.commentCalls.length, callsBeforeTap);
    });
  });

  group('UserLibraryService', () {
    test('records watch history with dedupe, toggles favorites and follows',
        () async {
      final service = UserLibraryService(InMemoryUserLibraryStore());
      await service.init();

      const author = IwaraUser(
        id: 'up_1',
        name: 'Sakura Creator',
        username: 'sakura',
      );
      const video1 = VideoItem(id: 'v1', title: 'First Video', user: author);
      const video2 = VideoItem(id: 'v2', title: 'Second Video', user: author);

      await service.recordWatch(video1, IwaraSite.main);
      await service.recordWatch(video2, IwaraSite.main);
      await service.recordWatch(video1, IwaraSite.main);
      expect(service.history.map((e) => e.videoId), <String>['v1', 'v2']);

      await service.removeHistory('v2');
      expect(service.history.map((e) => e.videoId), <String>['v1']);

      await service.clearHistory();
      expect(service.history, isEmpty);

      final favAdded = await service.toggleFavorite(video1, IwaraSite.main);
      expect(favAdded, isTrue);
      expect(service.isFavorite('v1'), isTrue);
      final favRemoved = await service.toggleFavorite(video1, IwaraSite.main);
      expect(favRemoved, isFalse);
      expect(service.isFavorite('v1'), isFalse);

      final followed = await service.toggleFollow(author, IwaraSite.main);
      expect(followed, isTrue);
      expect(service.isFollowing('up_1'), isTrue);
      final unfollowed = await service.toggleFollow(author, IwaraSite.main);
      expect(unfollowed, isFalse);
      expect(service.isFollowing('up_1'), isFalse);
    });
  });
}
