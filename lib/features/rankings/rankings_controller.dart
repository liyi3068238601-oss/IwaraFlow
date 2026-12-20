import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';

/// 榜单周期：日榜 / 周榜 / 月榜 / 年榜 / 总榜。
enum RankingPeriod { day, week, month, year, allTime }

extension RankingPeriodX on RankingPeriod {
  String get label {
    switch (this) {
      case RankingPeriod.day:
        return '日榜';
      case RankingPeriod.week:
        return '周榜';
      case RankingPeriod.month:
        return '月榜';
      case RankingPeriod.year:
        return '年榜';
      case RankingPeriod.allTime:
        return '总榜';
    }
  }

  String get subtitle {
    switch (this) {
      case RankingPeriod.day:
        return '近 24 小时';
      case RankingPeriod.week:
        return '近 7 天';
      case RankingPeriod.month:
        return '近 30 天';
      case RankingPeriod.year:
        return '今年热门';
      case RankingPeriod.allTime:
        return '全站历史';
    }
  }

  Duration? get rollingDuration {
    switch (this) {
      case RankingPeriod.day:
        return const Duration(hours: 24);
      case RankingPeriod.week:
        return const Duration(days: 7);
      case RankingPeriod.month:
        return const Duration(days: 30);
      case RankingPeriod.year:
      case RankingPeriod.allTime:
        return null;
    }
  }
}

/// 榜单排序维度：综合热度 / 播放量 / 高赞榜。
enum RankingSort { heat, views, likes }

extension RankingSortX on RankingSort {
  String get label {
    switch (this) {
      case RankingSort.heat:
        return '综合热度';
      case RankingSort.views:
        return '播放量';
      case RankingSort.likes:
        return '高赞榜';
    }
  }

  String labelFor(MediaContentType type) {
    if (this == RankingSort.views && type == MediaContentType.images) {
      return '浏览量';
    }
    return label;
  }
}

/// 排行榜页状态控制器：支持视频与图片双榜 × 五档周期 × 综合热度/浏览/高赞。
class RankingsController extends ChangeNotifier {
  RankingsController({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    required BlocklistService blocklist,
    this.tagDictionary,
    DateTime Function()? clock,
  }) : _apiClient = apiClient,
       _settings = settings,
       _blocklist = blocklist,
       _clock = clock ?? DateTime.now,
       _rating = settings.defaultRating,
       _lastSite = settings.site {
    _settings.addListener(_onSettingsChanged);
    _blocklist.addListener(_onBlocklistChanged);
  }

  final IwaraApiClient _apiClient;
  final SettingsStore _settings;
  final BlocklistService _blocklist;
  final TagDictionaryService? tagDictionary;
  final DateTime Function() _clock;

  MediaContentType _mediaType = MediaContentType.videos;
  RankingPeriod _period = RankingPeriod.day;
  RankingSort _sort = RankingSort.heat;
  ContentRating _rating;
  IwaraSite _lastSite;

  final List<VideoItem> _rawItems = <VideoItem>[];
  List<VideoItem> _visibleItems = const <VideoItem>[];
  final List<ImagePostItem> _rawImages = <ImagePostItem>[];
  List<ImagePostItem> _visibleImages = const <ImagePostItem>[];
  int _hiddenCount = 0;
  int _currentPage = 0;
  bool _hasMore = true;
  bool _initialized = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _isCloudflareError = false;
  TimelineFilter? _activeWindow;
  CancelToken? _cancelToken;

  MediaContentType get mediaType => _mediaType;
  RankingPeriod get period => _period;
  RankingSort get sort => _sort;
  ContentRating get rating => _rating;
  IwaraSite get site => _settings.site;
  List<VideoItem> get items => _visibleItems;
  List<ImagePostItem> get imageItems => _visibleImages;
  int get hiddenCount => _hiddenCount;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get isCloudflareError => _isCloudflareError;

  static int computeHeatScore(VideoItem video) {
    return video.numViews + video.numLikes * 25 + video.numComments * 60;
  }

  static int computeImageHeatScore(ImagePostItem post) {
    return post.numViews + post.numLikes * 25 + post.numComments * 60;
  }

  static TimelineFilter? buildWindowForPeriod(
    RankingPeriod period, {
    DateTime? now,
  }) {
    final duration = period.rollingDuration;
    if (duration == null) return null;
    final utcNow = (now ?? DateTime.now()).toUtc();
    return TimelineFilter.exactRange(
      start: utcNow.subtract(duration),
      end: utcNow,
    );
  }

  void _onSettingsChanged() {
    if (_settings.site != _lastSite) {
      _lastSite = _settings.site;
      if (_initialized) {
        loadInitial();
      }
    }
  }

  void _onBlocklistChanged() {
    _applyBlocklist();
    notifyListeners();
  }

  void _applyBlocklist() {
    if (_mediaType == MediaContentType.images) {
      final filtered = _blocklist.filterImages(_rawImages);
      _visibleImages = filtered.visible;
      _hiddenCount = filtered.hiddenCount;
      return;
    }
    final filtered = _blocklist.filterVideos(_rawItems);
    _visibleItems = filtered.visible;
    _hiddenCount = filtered.hiddenCount;
  }

  Future<void> ensureLoaded() async {
    final empty = _mediaType == MediaContentType.images
        ? _rawImages.isEmpty
        : _rawItems.isEmpty;
    if (_initialized || _isLoading || !empty) return;
    await loadInitial();
  }

  Future<void> setMediaType(MediaContentType next) async {
    if (_mediaType == next) return;
    _mediaType = next;
    _applyBlocklist();
    await loadInitial();
  }

  Future<void> setPeriod(RankingPeriod next) async {
    if (_period == next) return;
    _period = next;
    await loadInitial();
  }

  Future<void> setSort(RankingSort next) async {
    if (_sort == next) return;
    _sort = next;
    await loadInitial();
  }

  Future<void> setRating(ContentRating next) async {
    if (_rating == next) return;
    _rating = next;
    await loadInitial();
  }

  Future<void> setSite(IwaraSite next) async {
    if (_settings.site == next) return;
    await _settings.setSite(next);
  }

  VideoSort _videoSortFor(RankingSort sort) {
    switch (sort) {
      case RankingSort.heat:
        return VideoSort.popularity;
      case RankingSort.views:
        return VideoSort.views;
      case RankingSort.likes:
        return VideoSort.likes;
    }
  }

  Future<void> loadInitial() async {
    _cancelToken?.cancel('refresh');
    final token = CancelToken();
    _cancelToken = token;

    _initialized = true;
    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _isCloudflareError = false;
    _currentPage = 0;
    _hasMore = true;
    final now = _clock();
    _activeWindow = buildWindowForPeriod(_period, now: now);
    notifyListeners();

    try {
      if (_mediaType == MediaContentType.images) {
        final results = <ImagePostItem>[];
        var hasMore = false;
        if (_activeWindow != null) {
          if (_sort == RankingSort.heat) {
            final pages = await Future.wait<PageResult<ImagePostItem>>([
              _apiClient.searchImages(
                query: '',
                page: 0,
                limit: 30,
                sort: SearchSort.views,
                rating: _rating,
                timeline: _activeWindow,
                site: _settings.site,
                cancelToken: token,
              ),
              _apiClient.searchImages(
                query: '',
                page: 0,
                limit: 30,
                sort: SearchSort.likes,
                rating: _rating,
                timeline: _activeWindow,
                site: _settings.site,
                cancelToken: token,
              ),
            ]);
            final deduped = <String, ImagePostItem>{};
            for (final item in [...pages[0].results, ...pages[1].results]) {
              deduped.putIfAbsent(item.id, () => item);
            }
            results.addAll(deduped.values);
            results.sort((a, b) {
              final scoreCmp = computeImageHeatScore(
                b,
              ).compareTo(computeImageHeatScore(a));
              if (scoreCmp != 0) return scoreCmp;
              final viewsCmp = b.numViews.compareTo(a.numViews);
              if (viewsCmp != 0) return viewsCmp;
              return b.numLikes.compareTo(a.numLikes);
            });
            hasMore = pages[0].hasMore || pages[1].hasMore;
          } else {
            final page = await _apiClient.searchImages(
              query: '',
              page: 0,
              limit: 24,
              sort: _sort == RankingSort.views
                  ? SearchSort.views
                  : SearchSort.likes,
              rating: _rating,
              timeline: _activeWindow,
              site: _settings.site,
              cancelToken: token,
            );
            results.addAll(page.results);
            hasMore = page.hasMore;
          }
        } else {
          final yearDate = _period == RankingPeriod.year ? '${now.year}' : null;
          final page = await _apiClient.fetchImages(
            page: 0,
            limit: 24,
            sort: _videoSortFor(_sort),
            rating: _rating,
            date: yearDate,
            site: _settings.site,
            cancelToken: token,
          );
          results.addAll(page.results);
          hasMore = page.hasMore;
        }
        if (token.isCancelled) return;
        _rawImages
          ..clear()
          ..addAll(results);
        tagDictionary?.registerObservedTags(
          results.expand((post) => post.tags),
        );
        _hasMore = hasMore;
        _applyBlocklist();
        return;
      }

      final results = <VideoItem>[];
      var hasMore = false;

      if (_activeWindow != null) {
        if (_sort == RankingSort.heat) {
          final pages = await Future.wait<PageResult<VideoItem>>(<
            Future<PageResult<VideoItem>>
          >[
            _apiClient.searchVideos(
              query: '',
              page: 0,
              limit: 30,
              sort: SearchSort.views,
              rating: _rating,
              timeline: _activeWindow,
              site: _settings.site,
              cancelToken: token,
            ),
            _apiClient.searchVideos(
              query: '',
              page: 0,
              limit: 30,
              sort: SearchSort.likes,
              rating: _rating,
              timeline: _activeWindow,
              site: _settings.site,
              cancelToken: token,
            ),
          ]);
          final deduped = <String, VideoItem>{};
          for (final item in <VideoItem>[
            ...pages[0].results,
            ...pages[1].results,
          ]) {
            deduped.putIfAbsent(item.id, () => item);
          }
          results.addAll(deduped.values);
          results.sort((a, b) {
            final scoreCmp = computeHeatScore(b).compareTo(computeHeatScore(a));
            if (scoreCmp != 0) return scoreCmp;
            final viewsCmp = b.numViews.compareTo(a.numViews);
            if (viewsCmp != 0) return viewsCmp;
            return b.numLikes.compareTo(a.numLikes);
          });
          hasMore = pages[0].hasMore || pages[1].hasMore;
        } else {
          final page = await _apiClient.searchVideos(
            query: '',
            page: 0,
            limit: 24,
            sort: _sort == RankingSort.views
                ? SearchSort.views
                : SearchSort.likes,
            rating: _rating,
            timeline: _activeWindow,
            site: _settings.site,
            cancelToken: token,
          );
          results.addAll(page.results);
          hasMore = page.hasMore;
        }
      } else {
        final yearDate = _period == RankingPeriod.year ? '${now.year}' : null;
        final page = await _apiClient.fetchVideos(
          page: 0,
          limit: 24,
          sort: _videoSortFor(_sort),
          rating: _rating,
          date: yearDate,
          site: _settings.site,
          cancelToken: token,
        );
        results.addAll(page.results);
        hasMore = page.hasMore;
      }

      if (token.isCancelled) return;
      _rawItems
        ..clear()
        ..addAll(results);
      tagDictionary?.registerObservedTags(
        results.expand((video) => video.tags),
      );
      _hasMore = hasMore;
      _applyBlocklist();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      _errorMessage = e.message ?? '请求失败';
    } on CloudflareChallengeException catch (e) {
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (!token.isCancelled) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    final token = CancelToken();
    _cancelToken = token;

    _isLoadingMore = true;
    notifyListeners();

    final nextPage = _currentPage + 1;
    try {
      if (_mediaType == MediaContentType.images) {
        final PageResult<ImagePostItem> result;
        if (_activeWindow != null) {
          result = await _apiClient.searchImages(
            query: '',
            page: nextPage,
            limit: 24,
            sort: _sort == RankingSort.views
                ? SearchSort.views
                : SearchSort.likes,
            rating: _rating,
            timeline: _activeWindow,
            site: _settings.site,
            cancelToken: token,
          );
        } else {
          final yearDate = _period == RankingPeriod.year
              ? '${_clock().year}'
              : null;
          result = await _apiClient.fetchImages(
            page: nextPage,
            limit: 24,
            sort: _videoSortFor(_sort),
            rating: _rating,
            date: yearDate,
            site: _settings.site,
            cancelToken: token,
          );
        }
        if (token.isCancelled) return;
        final existingIds = _rawImages.map((v) => v.id).toSet();
        final unseen = result.results
            .where((v) => existingIds.add(v.id))
            .toList(growable: false);
        _currentPage = nextPage;
        _rawImages.addAll(unseen);
        tagDictionary?.registerObservedTags(unseen.expand((v) => v.tags));
        _hasMore = result.hasMore;
        _applyBlocklist();
        return;
      }

      final PageResult<VideoItem> result;
      if (_activeWindow != null) {
        result = await _apiClient.searchVideos(
          query: '',
          page: nextPage,
          limit: 24,
          sort: _sort == RankingSort.views
              ? SearchSort.views
              : SearchSort.likes,
          rating: _rating,
          timeline: _activeWindow,
          site: _settings.site,
          cancelToken: token,
        );
      } else {
        final yearDate = _period == RankingPeriod.year
            ? '${_clock().year}'
            : null;
        result = await _apiClient.fetchVideos(
          page: nextPage,
          limit: 24,
          sort: _videoSortFor(_sort),
          rating: _rating,
          date: yearDate,
          site: _settings.site,
          cancelToken: token,
        );
      }

      if (token.isCancelled) return;
      final existingIds = _rawItems.map((v) => v.id).toSet();
      final unseen = result.results
          .where((v) => existingIds.add(v.id))
          .toList(growable: false);
      _currentPage = nextPage;
      _rawItems.addAll(unseen);
      tagDictionary?.registerObservedTags(unseen.expand((video) => video.tags));
      _hasMore = result.hasMore;
      _applyBlocklist();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      _errorMessage = e.message ?? '加载更多失败';
    } on CloudflareChallengeException catch (e) {
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (!token.isCancelled) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('disposed');
    _settings.removeListener(_onSettingsChanged);
    _blocklist.removeListener(_onBlocklistChanged);
    super.dispose();
  }
}
