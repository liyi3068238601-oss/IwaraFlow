import 'dart:async';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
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

class DiscoverController extends ChangeNotifier {
  DiscoverController({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    required BlocklistService blocklist,
    this.tagDictionary,
    UserLibraryService? userLibrary,
    AuthService? authService,
  }) : _userLibrary = userLibrary,
       _auth = authService,
       _apiClient = apiClient,
       _settings = settings,
       _blocklist = blocklist,
       _rating = settings.defaultRating,
       _lastSite = settings.site {
    _authorIds = _siteAuthors();
    _account = _auth?.currentUser?.id;
    _remoteFollowRevision = _userLibrary?.remoteFollowRevision;
    _userLibrary?.addListener(_onFollowingChanged);
    _auth?.addListener(_onFollowingChanged);
    _settings.addListener(_onSettingsChanged);
    _blocklist.addListener(_onBlocklistChanged);
  }

  final IwaraApiClient _apiClient;
  final SettingsStore _settings;
  final BlocklistService _blocklist;
  final TagDictionaryService? tagDictionary;

  final UserLibraryService? _userLibrary;
  final AuthService? _auth;
  MediaContentType _mediaType = MediaContentType.videos;
  MediaContentType get mediaType => _mediaType;
  DiscoverFeedTab _feedTab = DiscoverFeedTab.recommended;
  DiscoverFeedTab get feedTab => _feedTab;
  IwaraCategory? _selectedCategory;
  IwaraCategory? get selectedCategory => _selectedCategory;
  List<String> get _categoryTags => [
    if (_selectedCategory != null) _selectedCategory!.tagId,
  ];
  final _seenRecommendedIds = <String>{};
  final _visitedRecommendedPages = <(VideoSort, int)>{};
  int _recommendRound = 0;
  final _seenRecommendedImageIds = <String>{};
  final _visitedRecommendedImagePages = <(VideoSort, int)>{};
  int _imageRecommendRound = 0;
  VideoSort _imageBatchSort = VideoSort.trending;
  final List<ImagePostItem> _rawImages = <ImagePostItem>[];
  List<ImagePostItem> _visibleImages = const <ImagePostItem>[];
  List<ImagePostItem> get imageItems => _visibleImages;
  void _filtersChanged() {
    _cancelCheck();
    _seenRecommendedIds.clear();
    _visitedRecommendedPages.clear();
    _recommendRound = 0;
    _seenRecommendedImageIds.clear();
    _visitedRecommendedImagePages.clear();
    _imageRecommendRound = 0;
  }

  VideoSort _batchSort = VideoSort.trending;
  String? _hint;
  String? get lastRefreshHint => _hint;
  late Set<String> _authorIds;
  String? _account;
  int? _remoteFollowRevision;
  Set<String> get followedAuthorIds => Set.unmodifiable(_authorIds);
  bool get isUsingCloudFollowing => _auth?.isLoggedIn == true;
  List<VideoItem> _updates = const [];
  List<VideoItem> get followingUpdates => _updates;
  int get unreadFollowingCount => _updates.length;
  bool _dismissed = false;
  bool get followingBannerDismissed => _dismissed;
  DateTime? _lastCheck;
  CancelToken? _checkToken;
  Set<String> _siteAuthors() => {
    for (final entry in _userLibrary?.followedAuthors ?? [])
      if (entry.site == site) entry.authorId,
  };

  void _onFollowingChanged() {
    final next = _siteAuthors();
    final account = _auth?.currentUser?.id;
    final revision = _userLibrary?.remoteFollowRevision;
    if (setEquals(next, _authorIds) &&
        account == _account &&
        revision == _remoteFollowRevision) {
      return;
    }
    // The local write precedes the remote follow request. Refresh subscriptions
    // after the server has acknowledged it, not while the update is pending.
    if (isUsingCloudFollowing &&
        account == _account &&
        revision == _remoteFollowRevision) {
      _authorIds = next;
      notifyListeners();
      return;
    }
    _remoteFollowRevision = revision;
    _account = account;
    _authorIds = next;
    _cancelCheck();
    notifyListeners();
    if (feedTab == DiscoverFeedTab.following) {
      unawaited(loadInitial());
    } else {
      unawaited(checkFollowingUpdates(force: true));
    }
  }

  void _cancelCheck() {
    _checkToken?.cancel();
    _updates = const [];
    _lastCheck = null;
  }

  ContentRating _rating;
  TimelineFilter _timeline = const TimelineFilter.all();
  IwaraSite _lastSite;

  final List<VideoItem> _rawItems = <VideoItem>[];
  List<VideoItem> _visibleItems = const <VideoItem>[];
  int _hiddenCount = 0;
  int _currentPage = 0;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _isCloudflareError = false;
  CancelToken? _cancelToken;

  VideoSort get sort => _feedTab.videoSort ?? VideoSort.trending;
  ContentRating get rating => _rating;
  TimelineFilter get timeline => _timeline;
  bool get hasActiveFilters =>
      _selectedCategory != null ||
      _timeline.isActive ||
      _rating != ContentRating.all;
  IwaraSite get site => _settings.site;
  List<VideoItem> get items => _visibleItems;
  int get hiddenCount => _hiddenCount;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get isCloudflareError => _isCloudflareError;

  void _onSettingsChanged() {
    if (_settings.site != _lastSite) {
      _lastSite = _settings.site;
      _authorIds = _siteAuthors();
      _filtersChanged();
      loadInitial();
    }
  }

  void _onBlocklistChanged() {
    _updates = _blocklist.filterVideos(_updates).visible;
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

  Future<void> setMediaType(MediaContentType next) async {
    if (next == _mediaType) return;
    _mediaType = next;
    _applyBlocklist();
    await loadInitial();
  }

  Future<void> setSort(VideoSort next) =>
      setFeedTab(DiscoverFeedTab.values.byName(next.name));
  Future<void> setFeedTab(DiscoverFeedTab next) async {
    if (next == _feedTab) return;
    _feedTab = next;
    await loadInitial();
  }

  Future<void> clearCategory() => selectCategory(null);
  Future<void> selectCategory(IwaraCategory? next) async {
    _filtersChanged();
    _selectedCategory = next;
    if (next != null && feedTab == DiscoverFeedTab.following) {
      _feedTab = DiscoverFeedTab.recommended;
    }
    await loadInitial();
  }

  Future<void> setRating(ContentRating next) async {
    if (_rating == next) return;
    _filtersChanged();
    _rating = next;
    await loadInitial();
  }

  Future<void> setTimeline(TimelineFilter next) async {
    if (_timeline == next) return;
    _filtersChanged();
    _timeline = next;
    await loadInitial();
  }

  Future<void> resetFilters() async {
    _filtersChanged();
    _timeline = const TimelineFilter.all();
    _rating = ContentRating.all;
    _selectedCategory = null;
    _feedTab = DiscoverFeedTab.recommended;
    await loadInitial();
  }

  Future<void> setSite(IwaraSite next) async {
    if (_settings.site == next) return;
    await _settings.setSite(next);
  }

  Future<PageResult<VideoItem>> _following(int page, CancelToken token) async {
    if (isUsingCloudFollowing) {
      return _apiClient.fetchVideos(
        page: page,
        subscribed: true,
        sort: VideoSort.date,
        rating: rating,
        tags: _categoryTags,
        date: timeline.videosApiDateParam,
        site: site,
        cancelToken: token,
      );
    }
    final ids = _authorIds.take(12).toList();
    final merged = <String, VideoItem>{};
    for (var i = 0; i < ids.length && !token.isCancelled; i += 3) {
      final batch = await Future.wait([
        for (final id in ids.skip(i).take(3))
          _apiClient.fetchVideos(
            userId: id,
            limit: 6,
            sort: VideoSort.date,
            rating: rating,
            tags: _categoryTags,
            date: timeline.videosApiDateParam,
            site: site,
            cancelToken: token,
          ),
      ]);
      for (final result in batch) {
        for (final v in result.results.take(6)) {
          merged[v.id] = v;
        }
      }
    }
    final items = merged.values.toList()
      ..sort((a, b) => _timestamp(b).compareTo(_timestamp(a)));
    return PageResult(page: 0, limit: 72, count: items.length, results: items);
  }

  static int _timestamp(VideoItem v) =>
      v.createdAt?.millisecondsSinceEpoch ?? 0;
  Future<void> checkFollowingUpdates({bool force = false}) async {
    if (feedTab == DiscoverFeedTab.following ||
        (!isUsingCloudFollowing && _authorIds.isEmpty)) {
      return;
    }
    final now = DateTime.now();
    if (!force &&
        _lastCheck != null &&
        now.difference(_lastCheck!) < const Duration(minutes: 3)) {
      return;
    }
    _lastCheck = now;
    _checkToken?.cancel();
    final token = _checkToken = CancelToken();
    try {
      final result = await _following(0, token);
      if (token.isCancelled) return;
      final seen = _settings.lastSeenFollowingAt;
      final cutoff = seen == 0
          ? now.subtract(const Duration(hours: 72)).millisecondsSinceEpoch
          : seen;
      final ids = <String>{};
      _updates = _blocklist
          .filterVideos(result.results)
          .visible
          .where((v) => _timestamp(v) > cutoff && ids.add(v.id))
          .toList();
      if (_updates.isNotEmpty) _dismissed = false;
      notifyListeners();
    } catch (_) {
      /* A background check must not replace the current feed with an error. */
    }
  }

  Future<void> dismissFollowingBanner() {
    _dismissed = true;
    return markFollowingUpdatesRead();
  }

  Future<void> markFollowingUpdatesRead() async {
    _checkToken?.cancel();
    final videos = feedTab == DiscoverFeedTab.following ? _rawItems : _updates;
    final newest = videos.map(_timestamp).fold<int>(0, (a, b) => a > b ? a : b);
    final stamp = newest == 0 ? DateTime.now().millisecondsSinceEpoch : newest;
    _updates = const [];
    final saved = stamp > _settings.lastSeenFollowingAt
        ? _settings.setLastSeenFollowingAt(stamp)
        : Future<void>.value();
    notifyListeners();
    await saved;
  }

  Future<List<VideoItem>> _related(CancelToken token) async {
    final library = _userLibrary;
    if (library == null || timeline.isActive || selectedCategory != null) {
      return [];
    }
    final seeds = {
      for (final e in library.history)
        if (e.site == site) e.videoId,
      for (final e in library.favorites)
        if (e.site == site) e.videoId,
    };
    if (seeds.isEmpty) return [];
    try {
      final result = await _apiClient.fetchRelatedVideos(
        seeds.elementAt((_recommendRound - 1) % seeds.length),
        site: site,
        cancelToken: token,
      );
      return result.results
          .where(
            (v) => rating == ContentRating.all || v.rating == rating.apiValue,
          )
          .take(6)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> loadInitial() => _load();
  Future<void> refreshRecommended() {
    if (feedTab != DiscoverFeedTab.recommended) return loadInitial();
    if (_isLoading) return Future.value();
    if (_mediaType == MediaContentType.images) {
      _seenRecommendedImageIds.addAll(_visibleImages.map((v) => v.id));
      _imageRecommendRound++;
      return _loadImages(shuffle: true);
    }
    _seenRecommendedIds.addAll(items.map((v) => v.id));
    _recommendRound++;
    return _load(shuffle: true);
  }

  Future<void> loadMore() {
    if (_isLoading || _isLoadingMore || !_hasMore) return Future.value();
    return _mediaType == MediaContentType.images
        ? _loadImages(more: true)
        : _load(more: true);
  }

  Future<PageResult<ImagePostItem>> _followingImages(
    int page,
    CancelToken token,
  ) async {
    if (isUsingCloudFollowing) {
      return _apiClient.fetchImages(
        page: page,
        subscribed: true,
        sort: VideoSort.date,
        rating: rating,
        tags: _categoryTags,
        date: timeline.videosApiDateParam,
        site: site,
        cancelToken: token,
      );
    }
    final ids = _authorIds.take(12).toList();
    final merged = <String, ImagePostItem>{};
    for (var i = 0; i < ids.length && !token.isCancelled; i += 3) {
      final batch = await Future.wait([
        for (final id in ids.skip(i).take(3))
          _apiClient.fetchImages(
            userId: id,
            limit: 6,
            sort: VideoSort.date,
            rating: rating,
            tags: _categoryTags,
            date: timeline.videosApiDateParam,
            site: site,
            cancelToken: token,
          ),
      ]);
      for (final result in batch) {
        for (final item in result.results.take(6)) {
          merged[item.id] = item;
        }
      }
    }
    final items = merged.values.toList()
      ..sort(
        (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
          a.createdAt?.millisecondsSinceEpoch ?? 0,
        ),
      );
    return PageResult(page: 0, limit: 72, count: items.length, results: items);
  }

  Future<List<ImagePostItem>> _relatedImages(CancelToken token) async {
    if (timeline.isActive || selectedCategory != null || _rawImages.isEmpty) {
      return const <ImagePostItem>[];
    }
    final seed =
        _rawImages[(_imageRecommendRound - 1) % _rawImages.length].id;
    try {
      final result = await _apiClient.fetchRelatedImages(
        seed,
        site: site,
        cancelToken: token,
      );
      return result.results
          .where(
            (v) => rating == ContentRating.all || v.rating == rating.apiValue,
          )
          .take(6)
          .toList();
    } catch (_) {
      return const <ImagePostItem>[];
    }
  }

  Future<void> _loadImages({bool more = false, bool shuffle = false}) async {
    _cancelToken?.cancel();
    final token = _cancelToken = CancelToken();
    final following = feedTab == DiscoverFeedTab.following;
    if (!more) {
      _hint = null;
      if (!shuffle) {
        _rawImages.clear();
        _applyBlocklist();
      }
    }
    _isLoading = !more;
    _isLoadingMore = more;
    _errorMessage = null;
    _isCloudflareError = false;
    notifyListeners();
    const rotation = [
      VideoSort.trending,
      VideoSort.popularity,
      VideoSort.likes,
      VideoSort.date,
    ];
    final source = more
        ? _imageBatchSort
        : shuffle
        ? rotation[(_imageRecommendRound - 1) % rotation.length]
        : sort;
    var page = more
        ? _currentPage + 1
        : shuffle
        ? 1 + (_imageRecommendRound - 1) % 10
        : 0;
    if (feedTab == DiscoverFeedTab.recommended && (more || shuffle)) {
      while (_visitedRecommendedImagePages.contains((source, page))) {
        page++;
      }
    }
    Future<PageResult<ImagePostItem>> fetch() => _apiClient.fetchImages(
      page: page,
      sort: source,
      rating: rating,
      tags: _categoryTags,
      date: timeline.videosApiDateParam,
      site: site,
      cancelToken: token,
    );
    try {
      final related = shuffle ? _relatedImages(token) : null;
      var result = following
          ? await _followingImages(page, token)
          : await fetch();
      if (token.isCancelled) return;
      if (shuffle && result.results.isEmpty) {
        page = 0;
        result = await fetch();
      }
      final extras = await related ?? <ImagePostItem>[];
      if (token.isCancelled) return;
      if (feedTab == DiscoverFeedTab.recommended) {
        _visitedRecommendedImagePages.add((source, page));
      }
      _currentPage = page;
      _imageBatchSort = source;
      _hasMore = result.hasMore && result.results.isNotEmpty;
      if (!more) _rawImages.clear();
      final ids = _rawImages.map((v) => v.id).toSet();
      final candidates = [
        ...result.results.take(3),
        ...extras,
        ...result.results.skip(3),
      ].where((v) => ids.add(v.id)).toList();
      if (shuffle || (more && feedTab == DiscoverFeedTab.recommended)) {
        final fresh = candidates
            .where((v) => !_seenRecommendedImageIds.contains(v.id))
            .toList();
        if (shuffle && _blocklist.filterImages(fresh).visible.isEmpty) {
          _seenRecommendedImageIds.clear();
          _visitedRecommendedImagePages
            ..clear()
            ..add((source, page));
          _rawImages.addAll(candidates);
          _hint = '已重新整理图片推荐';
        } else {
          _rawImages.addAll(fresh);
          if (shuffle) {
            _hint =
                '已为你推荐 ${_blocklist.filterImages(fresh).visible.length} 组新图片';
          }
        }
      } else {
        _rawImages.addAll(candidates);
      }
      tagDictionary?.registerObservedTags(candidates.expand((v) => v.tags));
      _applyBlocklist();
    } on CloudflareChallengeException catch (e) {
      if (token.isCancelled) return;
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      if (!token.isCancelled) _errorMessage = e.message;
    } catch (_) {
      if (!token.isCancelled) _errorMessage = '加载图片失败，请重试';
    } finally {
      if (!token.isCancelled) {
        _isLoading = _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _load({bool more = false, bool shuffle = false}) async {
    if (_mediaType == MediaContentType.images) {
      return _loadImages(more: more, shuffle: shuffle);
    }
    _cancelToken?.cancel();
    final token = _cancelToken = CancelToken();
    final following = feedTab == DiscoverFeedTab.following;
    if (!more) {
      if (following || shuffle) _checkToken?.cancel();
      _hint = null;
      if (!shuffle) {
        _rawItems.clear();
        _applyBlocklist();
      }
    }
    _isLoading = !more;
    _isLoadingMore = more;
    _errorMessage = null;
    _isCloudflareError = false;
    notifyListeners();
    const rotation = [
      VideoSort.trending,
      VideoSort.popularity,
      VideoSort.likes,
      VideoSort.date,
    ];
    final source = more
        ? _batchSort
        : shuffle
        ? rotation[(_recommendRound - 1) % rotation.length]
        : sort;
    var page = more
        ? _currentPage + 1
        : shuffle
        ? 1 + (_recommendRound - 1) % 10
        : 0;
    if (feedTab == DiscoverFeedTab.recommended && (more || shuffle)) {
      // A user can scroll through several pages before requesting another batch.
      while (_visitedRecommendedPages.contains((source, page))) {
        page++;
      }
    }
    Future<PageResult<VideoItem>> fetch() => _apiClient.fetchVideos(
      page: page,
      sort: source,
      rating: rating,
      tags: _categoryTags,
      date: timeline.videosApiDateParam,
      site: site,
      cancelToken: token,
    );
    try {
      final related = shuffle ? _related(token) : null;
      var result = following ? await _following(page, token) : await fetch();
      if (token.isCancelled) return;
      if (shuffle && result.results.isEmpty) {
        page = 0;
        result = await fetch();
      }
      final extras = await related ?? <VideoItem>[];
      if (token.isCancelled) return;
      if (feedTab == DiscoverFeedTab.recommended) {
        _visitedRecommendedPages.add((source, page));
      }
      _currentPage = page;
      _batchSort = source;
      _hasMore = result.hasMore && result.results.isNotEmpty;
      if (!more) _rawItems.clear();
      final ids = _rawItems.map((v) => v.id).toSet();
      final candidates = [
        ...result.results.take(3),
        ...extras,
        ...result.results.skip(3),
      ].where((v) => ids.add(v.id)).toList();
      if (shuffle || (more && feedTab == DiscoverFeedTab.recommended)) {
        final fresh = candidates
            .where((v) => !_seenRecommendedIds.contains(v.id))
            .toList();
        if (shuffle && _blocklist.filterVideos(fresh).visible.isEmpty) {
          _seenRecommendedIds.clear();
          _visitedRecommendedPages
            ..clear()
            ..add((source, page));
          _rawItems.addAll(candidates);
          _hint = '已重新整理推荐';
        } else {
          _rawItems.addAll(fresh);
          if (shuffle) {
            _hint =
                '已为你推荐 ${_blocklist.filterVideos(fresh).visible.length} 个新视频';
          }
        }
      } else {
        _rawItems.addAll(candidates);
      }
      tagDictionary?.registerObservedTags(candidates.expand((v) => v.tags));
      _applyBlocklist();
      if (!more && following) await markFollowingUpdatesRead();
    } on CloudflareChallengeException catch (e) {
      if (token.isCancelled) return;
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      if (!token.isCancelled) _errorMessage = e.message;
    } catch (_) {
      if (!token.isCancelled) _errorMessage = '加载视频失败，请重试';
    } finally {
      if (!token.isCancelled) {
        _isLoading = _isLoadingMore = false;
        notifyListeners();
        if (!more && !following) {
          unawaited(checkFollowingUpdates(force: shuffle));
        }
      }
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _checkToken?.cancel();
    _settings.removeListener(_onSettingsChanged);
    _blocklist.removeListener(_onBlocklistChanged);
    _userLibrary?.removeListener(_onFollowingChanged);
    _auth?.removeListener(_onFollowingChanged);
    super.dispose();
  }
}
