import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';

class ImageGalleryController extends ChangeNotifier {
  ImageGalleryController({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    required BlocklistService blocklist,
    this.tagDictionary,
    UserLibraryService? userLibrary,
    AuthService? authService,
    IwaraCategory? initialCategory,
  }) : _selectedCategory = initialCategory,
       _apiClient = apiClient,
       _settings = settings,
       _blocklist = blocklist,
       _userLibrary = userLibrary,
       _auth = authService,
       _rating = settings.defaultRating,
       _lastSite = settings.site {
    _settings.addListener(_onSettingsChanged);
    _blocklist.addListener(_onBlocklistChanged);
  }

  final IwaraApiClient _apiClient;
  final SettingsStore _settings;
  final BlocklistService _blocklist;
  final TagDictionaryService? tagDictionary;
  final UserLibraryService? _userLibrary;
  final AuthService? _auth;

  IwaraCategory? _selectedCategory;
  IwaraCategory? get selectedCategory => _selectedCategory;
  Future<void> selectCategory(IwaraCategory? value) async {
    if (value == _selectedCategory) return;
    _selectedCategory = value;
    _resetShuffle();
    await loadInitial();
  }

  DiscoverFeedTab _feedTab = DiscoverFeedTab.recommended;
  DiscoverFeedTab get feedTab => _feedTab;
  VideoSort _batchSort = VideoSort.trending;
  final Set<String> _seenRecommendedIds = <String>{};
  final Set<(VideoSort, int)> _visitedPages = <(VideoSort, int)>{};
  int _recommendRound = 0;

  ContentRating _rating;
  TimelineFilter _timeline = const TimelineFilter.all();
  IwaraSite _lastSite;

  final List<ImagePostItem> _rawItems = <ImagePostItem>[];
  List<ImagePostItem> _visibleItems = const <ImagePostItem>[];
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
  bool get isUsingCloudFollowing => _auth?.isLoggedIn == true;
  List<ImagePostItem> get items => _visibleItems;
  int get hiddenCount => _hiddenCount;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get isCloudflareError => _isCloudflareError;

  void _resetShuffle() {
    _seenRecommendedIds.clear();
    _visitedPages.clear();
    _recommendRound = 0;
  }

  void _onSettingsChanged() {
    if (_settings.site != _lastSite) {
      _lastSite = _settings.site;
      _resetShuffle();
      loadInitial();
    }
  }

  void _onBlocklistChanged() {
    _applyBlocklist();
    notifyListeners();
  }

  void _applyBlocklist() {
    final filtered = _blocklist.filterImages(_rawItems);
    _visibleItems = filtered.visible;
    _hiddenCount = filtered.hiddenCount;
  }

  Future<void> setFeedTab(DiscoverFeedTab next) async {
    if (next == _feedTab) return;
    _feedTab = next;
    _resetShuffle();
    await loadInitial();
  }

  Future<void> setSort(VideoSort next) =>
      setFeedTab(DiscoverFeedTab.values.byName(next.name));

  Future<void> setRating(ContentRating next) async {
    if (_rating == next) return;
    _rating = next;
    _resetShuffle();
    await loadInitial();
  }

  Future<void> setTimeline(TimelineFilter next) async {
    if (_timeline == next) return;
    _timeline = next;
    _resetShuffle();
    await loadInitial();
  }

  Future<void> resetFilters() async {
    _timeline = const TimelineFilter.all();
    _rating = ContentRating.all;
    _feedTab = DiscoverFeedTab.recommended;
    _selectedCategory = null;
    _resetShuffle();
    await loadInitial();
  }

  Future<void> setSite(IwaraSite next) async {
    if (_settings.site == next) return;
    await _settings.setSite(next);
  }

  Future<void> refreshRecommended() {
    if (_feedTab != DiscoverFeedTab.recommended) return loadInitial();
    if (_isLoading) return Future.value();
    _seenRecommendedIds.addAll(_visibleItems.map((i) => i.id));
    _recommendRound++;
    return _load(false, shuffle: true);
  }

  Future<void> loadInitial() => _load(false);
  Future<void> loadMore() =>
      _isLoading || _isLoadingMore || !_hasMore ? Future.value() : _load(true);

  Future<PageResult<ImagePostItem>> _following(
    int page,
    CancelToken token,
  ) async {
    if (isUsingCloudFollowing) {
      return _apiClient.fetchImages(
        page: page,
        subscribed: true,
        sort: VideoSort.date,
        rating: rating,
        tags: [if (selectedCategory != null) selectedCategory!.tagId],
        date: timeline.videosApiDateParam,
        site: site,
        cancelToken: token,
      );
    }
    final ids = [
      for (final entry in _userLibrary?.followedAuthors ?? [])
        if (entry.site == site) entry.authorId,
    ].take(12).toList();
    if (ids.isEmpty) {
      return const PageResult<ImagePostItem>(
        page: 0,
        limit: 24,
        count: 0,
        results: <ImagePostItem>[],
      );
    }
    final merged = <String, ImagePostItem>{};
    for (var i = 0; i < ids.length && !token.isCancelled; i += 3) {
      final batch = await Future.wait([
        for (final id in ids.skip(i).take(3))
          _apiClient.fetchImages(
            userId: id,
            limit: 6,
            sort: VideoSort.date,
            rating: rating,
            tags: [if (selectedCategory != null) selectedCategory!.tagId],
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

  Future<List<ImagePostItem>> _related(CancelToken token) async {
    if (_timeline.isActive ||
        _selectedCategory != null ||
        _rawItems.isEmpty) {
      return const <ImagePostItem>[];
    }
    final seed = _rawItems[(_recommendRound - 1) % _rawItems.length].id;
    try {
      final result = await _apiClient.fetchRelatedImages(
        seed,
        site: site,
        cancelToken: token,
      );
      return result.results
          .where(
            (i) => _rating == ContentRating.all || i.rating == _rating.apiValue,
          )
          .take(6)
          .toList();
    } catch (_) {
      return const <ImagePostItem>[];
    }
  }

  Future<void> _load(bool more, {bool shuffle = false}) async {
    _cancelToken?.cancel();
    final token = _cancelToken = CancelToken();
    final following = _feedTab == DiscoverFeedTab.following;
    const rotation = [
      VideoSort.trending,
      VideoSort.popularity,
      VideoSort.likes,
      VideoSort.date,
    ];
    final effectiveSort = more
        ? _batchSort
        : shuffle
        ? rotation[(_recommendRound - 1) % rotation.length]
        : sort;
    var page = more
        ? _currentPage + 1
        : shuffle
        ? 1 + (_recommendRound - 1) % 10
        : 0;
    if (_feedTab == DiscoverFeedTab.recommended && (more || shuffle)) {
      while (_visitedPages.contains((effectiveSort, page))) {
        page++;
      }
    }
    _isLoading = !more;
    _isLoadingMore = more;
    _isCloudflareError = false;
    _errorMessage = null;
    if (!more && !shuffle) {
      _rawItems.clear();
      _applyBlocklist();
    }
    notifyListeners();
    try {
      final relatedFuture = shuffle ? _related(token) : null;
      Future<PageResult<ImagePostItem>> fetch() => _apiClient.fetchImages(
        page: page,
        sort: effectiveSort,
        rating: rating,
        date: timeline.videosApiDateParam,
        tags: [if (selectedCategory != null) selectedCategory!.tagId],
        site: site,
        cancelToken: token,
      );
      var result = following ? await _following(page, token) : await fetch();
      if (token.isCancelled) return;
      if (shuffle && result.results.isEmpty) {
        page = 0;
        result = await fetch();
      }
      final extras = await relatedFuture ?? const <ImagePostItem>[];
      if (token.isCancelled) return;
      _currentPage = page;
      _batchSort = effectiveSort;
      _hasMore = result.hasMore && result.results.isNotEmpty;
      if (_feedTab == DiscoverFeedTab.recommended) {
        _visitedPages.add((effectiveSort, page));
      }
      if (!more) _rawItems.clear();
      final ids = _rawItems.map((i) => i.id).toSet();
      final candidates = [
        ...result.results.take(3),
        ...extras,
        ...result.results.skip(3),
      ].where((i) => ids.add(i.id)).toList();
      if (shuffle) {
        final fresh = candidates
            .where((i) => !_seenRecommendedIds.contains(i.id))
            .toList();
        if (_blocklist.filterImages(fresh).visible.isEmpty) {
          _seenRecommendedIds.clear();
          _visitedPages
            ..clear()
            ..add((effectiveSort, page));
          _rawItems.addAll(candidates);
        } else {
          _rawItems.addAll(fresh);
        }
      } else {
        _rawItems.addAll(candidates);
      }
      tagDictionary?.registerObservedTags(candidates.expand((i) => i.tags));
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

  @override
  void dispose() {
    _cancelToken?.cancel('disposed');
    _settings.removeListener(_onSettingsChanged);
    _blocklist.removeListener(_onBlocklistChanged);
    super.dispose();
  }
}
