import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';

class DiscoverController extends ChangeNotifier {
  DiscoverController({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    required BlocklistService blocklist,
  })  : _apiClient = apiClient,
        _settings = settings,
        _blocklist = blocklist,
        _rating = settings.defaultRating,
        _lastSite = settings.site {
    _settings.addListener(_onSettingsChanged);
    _blocklist.addListener(_onBlocklistChanged);
  }

  final IwaraApiClient _apiClient;
  final SettingsStore _settings;
  final BlocklistService _blocklist;

  VideoSort _sort = VideoSort.trending;
  ContentRating _rating;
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

  VideoSort get sort => _sort;
  ContentRating get rating => _rating;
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
      loadInitial();
    }
  }

  void _onBlocklistChanged() {
    _applyBlocklist();
    notifyListeners();
  }

  void _applyBlocklist() {
    final filtered = _blocklist.filterVideos(_rawItems);
    _visibleItems = filtered.visible;
    _hiddenCount = filtered.hiddenCount;
  }

  Future<void> setSort(VideoSort next) async {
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

  Future<void> loadInitial() async {
    _cancelToken?.cancel('refresh');
    final token = CancelToken();
    _cancelToken = token;

    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _isCloudflareError = false;
    _currentPage = 0;
    _hasMore = true;
    notifyListeners();

    try {
      final result = await _apiClient.fetchVideos(
        page: 0,
        limit: 24,
        sort: _sort,
        rating: _rating,
        site: _settings.site,
        cancelToken: token,
      );
      if (token.isCancelled) return;

      _rawItems
        ..clear()
        ..addAll(result.results);
      _hasMore = result.hasMore;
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
      final result = await _apiClient.fetchVideos(
        page: nextPage,
        limit: 24,
        sort: _sort,
        rating: _rating,
        site: _settings.site,
        cancelToken: token,
      );
      if (token.isCancelled) return;

      _currentPage = nextPage;
      _rawItems.addAll(result.results);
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
