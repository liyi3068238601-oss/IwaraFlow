import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/tag_entry.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';

class IwaraSearchController extends ChangeNotifier {
  IwaraSearchController({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    required TagDictionaryService tagDictionary,
    required BlocklistService blocklist,
    required SearchHistoryStore historyStore,
  })  : _apiClient = apiClient,
        _settings = settings,
        _tagDictionary = tagDictionary,
        _blocklist = blocklist,
        _historyStore = historyStore,
        _rating = settings.defaultRating {
    _blocklist.addListener(_onBlocklistChanged);
  }

  final IwaraApiClient _apiClient;
  final SettingsStore _settings;
  final TagDictionaryService _tagDictionary;
  final BlocklistService _blocklist;
  final SearchHistoryStore _historyStore;

  String _query = '';
  String _activeQuery = '';
  final List<String> _selectedTags = <String>[];
  VideoSort _sort = VideoSort.trending;
  SearchSort _searchSort = SearchSort.relevance;
  ContentRating _rating;

  List<TagEntry> _tagSuggestions = const <TagEntry>[];
  List<String> _history = <String>[];

  final List<VideoItem> _rawItems = <VideoItem>[];
  List<VideoItem> _visibleItems = const <VideoItem>[];
  int _hiddenCount = 0;
  int _currentPage = 0;
  bool _hasMore = false;
  bool _hasSearched = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _isCloudflareError = false;

  Timer? _suggestDebounce;
  CancelToken? _searchCancelToken;
  CancelToken? _suggestCancelToken;

  String get query => _query;
  String get activeQuery => _activeQuery;
  bool get isKeywordSearch => _activeQuery.isNotEmpty;
  List<String> get selectedTags => List<String>.unmodifiable(_selectedTags);
  VideoSort get sort => _sort;
  SearchSort get searchSort => _searchSort;
  ContentRating get rating => _rating;
  List<TagEntry> get tagSuggestions => _tagSuggestions;
  List<TagEntry> get matchedQueryTags {
    if (!_hasSearched || _activeQuery.isEmpty) {
      return const <TagEntry>[];
    }
    final selected = _selectedTags.map((t) => t.toLowerCase()).toSet();
    return _tagDictionary
        .searchLocal(_activeQuery, limit: 4)
        .where(
          (entry) =>
              entry.matchScore(_activeQuery) >= 100 &&
              !selected.contains(entry.id.toLowerCase()),
        )
        .toList(growable: false);
  }
  List<String> get history => List<String>.unmodifiable(_history);
  List<VideoItem> get items => _visibleItems;
  int get hiddenCount => _hiddenCount;
  bool get hasMore => _hasMore;
  bool get hasSearched => _hasSearched;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get isCloudflareError => _isCloudflareError;
  IwaraSite get site => _settings.site;

  Future<void> init() async {
    _history = await _historyStore.loadAll(limit: 16);
    notifyListeners();
  }

  void _onBlocklistChanged() {
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    // 若同时指定了文本搜索词和多个标签，在前端对返回列表再做兜底过滤（仅在字段非空时校验）。
    Iterable<VideoItem> candidates = _rawItems;
    if (_activeQuery.isNotEmpty && _selectedTags.isNotEmpty) {
      final requiredTags =
          _selectedTags.map((e) => e.trim().toLowerCase()).toSet();
      candidates = candidates.where((video) {
        if (video.tags.isEmpty) return true;
        final videoTags =
            video.tags.map((t) => t.id.trim().toLowerCase()).toSet();
        return requiredTags.every(videoTags.contains);
      });
    }
    if (_activeQuery.isNotEmpty && _rating != ContentRating.all) {
      final expectedRating = _rating.apiValue;
      candidates = candidates.where(
        (v) => (v.rating ?? '').isEmpty || v.rating == expectedRating,
      );
    }

    final filtered = _blocklist.filterVideos(candidates.toList());
    _visibleItems = filtered.visible;
    _hiddenCount = filtered.hiddenCount;
  }

  void onInputChanged(String text) {
    _query = text;
    _suggestDebounce?.cancel();

    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      _suggestCancelToken?.cancel('empty_input');
      _tagSuggestions = const <TagEntry>[];
      notifyListeners();
      return;
    }

    // 1. 立即用本地中英日词典给出零延迟联想
    _tagSuggestions = _tagDictionary.searchLocal(trimmed, limit: 15);
    notifyListeners();

    // 2. 防抖后补充拉取远端 /tags 补全建议
    _suggestDebounce = Timer(const Duration(milliseconds: 280), () {
      _fetchRemoteTagSuggestions(trimmed);
    });
  }

  Future<void> _fetchRemoteTagSuggestions(String input) async {
    _suggestCancelToken?.cancel('new_input');
    final token = CancelToken();
    _suggestCancelToken = token;

    try {
      final remote = await _apiClient.fetchTags(
        filter: input,
        limit: 12,
        site: _settings.site,
        cancelToken: token,
      );
      if (token.isCancelled || _query.trim() != input) return;

      final merged = <String, TagEntry>{};
      for (final local in _tagSuggestions) {
        merged[local.id.toLowerCase()] = local;
      }
      for (final item in remote.results) {
        final key = item.id.toLowerCase();
        if (!merged.containsKey(key)) {
          final known = _tagDictionary.lookup(item.id);
          merged[key] = known ??
              TagEntry(
                id: item.id,
                type: item.type,
                sensitive: item.sensitive,
              );
        }
      }
      _tagSuggestions = merged.values.take(18).toList();
      notifyListeners();
    } catch (_) {
      // 远端建议失败时保留本地词典联想即可，不打断用户输入。
    }
  }

  Future<void> addTagFilter(String tagId) async {
    final normalized = tagId.trim();
    if (normalized.isEmpty) return;
    if (_selectedTags.any((t) => t.toLowerCase() == normalized.toLowerCase())) {
      return;
    }
    _selectedTags.add(normalized);
    _tagSuggestions = const <TagEntry>[];
    await executeSearch();
  }

  Future<void> switchToTagFilter(String tagId) async {
    final normalized = tagId.trim();
    if (normalized.isEmpty) return;
    _suggestDebounce?.cancel();
    _suggestCancelToken?.cancel('switch_to_tag');
    _query = '';
    _activeQuery = '';
    _tagSuggestions = const <TagEntry>[];
    if (!_selectedTags.any(
      (t) => t.toLowerCase() == normalized.toLowerCase(),
    )) {
      _selectedTags.add(normalized);
    }
    await executeSearch(overrideQuery: '');
  }

  Future<void> removeTagFilter(String tagId) async {
    _selectedTags.removeWhere((t) => t.toLowerCase() == tagId.toLowerCase());
    if (_selectedTags.isEmpty &&
        _activeQuery.isEmpty &&
        _query.trim().isEmpty) {
      _searchCancelToken?.cancel('clear_tags');
      _hasSearched = false;
      _rawItems.clear();
      _visibleItems = const <VideoItem>[];
      _hiddenCount = 0;
      _errorMessage = null;
      _isCloudflareError = false;
      notifyListeners();
      return;
    }
    await executeSearch(overrideQuery: _activeQuery);
  }

  Future<void> setSort(VideoSort next) async {
    if (_sort == next) return;
    _sort = next;
    if (_hasSearched && !isKeywordSearch) {
      await executeSearch(overrideQuery: '');
    } else {
      notifyListeners();
    }
  }

  Future<void> setSearchSort(SearchSort next) async {
    if (_searchSort == next) return;
    _searchSort = next;
    if (_hasSearched && isKeywordSearch) {
      await executeSearch(overrideQuery: _activeQuery);
    } else {
      notifyListeners();
    }
  }

  Future<void> setRating(ContentRating next) async {
    if (_rating == next) return;
    _rating = next;
    if (_hasSearched) {
      await executeSearch(overrideQuery: _activeQuery);
    } else {
      notifyListeners();
    }
  }

  Future<void> clearSearch() async {
    _suggestDebounce?.cancel();
    _suggestCancelToken?.cancel('clear');
    _searchCancelToken?.cancel('clear');
    _query = '';
    _activeQuery = '';
    _selectedTags.clear();
    _tagSuggestions = const <TagEntry>[];
    _rawItems.clear();
    _visibleItems = const <VideoItem>[];
    _hiddenCount = 0;
    _hasSearched = false;
    _isLoading = false;
    _isLoadingMore = false;
    _hasMore = false;
    _errorMessage = null;
    _isCloudflareError = false;
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await _historyStore.clear();
    _history = <String>[];
    notifyListeners();
  }

  Future<void> executeSearch({String? overrideQuery}) async {
    if (overrideQuery != null) {
      _query = overrideQuery;
    }
    final trimmed = _query.trim();
    if (trimmed.isEmpty && _selectedTags.isEmpty) {
      return;
    }

    _activeQuery = trimmed;

    if (trimmed.isNotEmpty) {
      await _historyStore.record(trimmed);
      _history = await _historyStore.loadAll(limit: 16);
    }

    _suggestDebounce?.cancel();
    _suggestCancelToken?.cancel('new_search');
    _searchCancelToken?.cancel('new_search');
    final token = CancelToken();
    _searchCancelToken = token;

    _hasSearched = true;
    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _isCloudflareError = false;
    _currentPage = 0;
    _hasMore = false;
    _tagSuggestions = const <TagEntry>[];
    notifyListeners();

    try {
      final PageResult<VideoItem> result = trimmed.isEmpty
          ? await _apiClient.fetchVideos(
              page: 0,
              limit: 24,
              sort: _sort,
              rating: _rating,
              tags: _selectedTags,
              site: _settings.site,
              cancelToken: token,
            )
          : await _apiClient.searchVideos(
              query: trimmed,
              page: 0,
              limit: 24,
              sort: _searchSort,
              tags: _selectedTags,
              rating: _rating,
              site: _settings.site,
              cancelToken: token,
            );
      if (token.isCancelled) return;

      _rawItems
        ..clear()
        ..addAll(result.results);
      _hasMore = result.hasMore;
      _applyFilters();
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      _errorMessage = e.message ?? '搜索请求失败';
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
    if (!_hasSearched || _isLoading || _isLoadingMore || !_hasMore) return;

    final token = CancelToken();
    _searchCancelToken = token;
    _isLoadingMore = true;
    notifyListeners();

    final nextPage = _currentPage + 1;
    final trimmed = _activeQuery;
    try {
      final result = trimmed.isEmpty
          ? await _apiClient.fetchVideos(
              page: nextPage,
              limit: 24,
              sort: _sort,
              rating: _rating,
              tags: _selectedTags,
              site: _settings.site,
              cancelToken: token,
            )
          : await _apiClient.searchVideos(
              query: trimmed,
              page: nextPage,
              limit: 24,
              sort: _searchSort,
              tags: _selectedTags,
              rating: _rating,
              site: _settings.site,
              cancelToken: token,
            );
      if (token.isCancelled) return;

      _currentPage = nextPage;
      _rawItems.addAll(result.results);
      _hasMore = result.hasMore;
      _applyFilters();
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
    _suggestDebounce?.cancel();
    _searchCancelToken?.cancel('disposed');
    _suggestCancelToken?.cancel('disposed');
    _blocklist.removeListener(_onBlocklistChanged);
    super.dispose();
  }
}
