import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/data/models/comment.dart';
import 'package:iwara_flow/data/models/video.dart';

/// 评论目标类型：视频或图片图集。
enum CommentTargetType { video, image }

/// 单条父评论下的子回复展开与分页状态。
class CommentRepliesState {
  const CommentRepliesState({
    this.items = const <CommentItem>[],
    this.totalCount = 0,
    this.currentPage = 0,
    this.hasMore = false,
    this.hasLoaded = false,
    this.isLoading = false,
    this.isExpanded = false,
    this.errorMessage,
    this.isCloudflareError = false,
  });

  final List<CommentItem> items;
  final int totalCount;
  final int currentPage;
  final bool hasMore;
  final bool hasLoaded;
  final bool isLoading;
  final bool isExpanded;
  final String? errorMessage;
  final bool isCloudflareError;

  CommentRepliesState copyWith({
    List<CommentItem>? items,
    int? totalCount,
    int? currentPage,
    bool? hasMore,
    bool? hasLoaded,
    bool? isLoading,
    bool? isExpanded,
    String? errorMessage,
    bool clearError = false,
    bool? isCloudflareError,
  }) {
    return CommentRepliesState(
      items: items ?? this.items,
      totalCount: totalCount ?? this.totalCount,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isLoading: isLoading ?? this.isLoading,
      isExpanded: isExpanded ?? this.isExpanded,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isCloudflareError: isCloudflareError ?? this.isCloudflareError,
    );
  }
}

/// 视频/图集评论区状态管理：支持分页、楼中楼预览、发表/回复/编辑/删除。
class VideoCommentsController extends ChangeNotifier {
  VideoCommentsController({
    required this.videoId,
    required this.site,
    required IwaraApiClient apiClient,
    int initialCount = 0,
    this.autoPrefetchPreviews = true,
    this.targetType = CommentTargetType.video,
  }) : _apiClient = apiClient,
       _totalCount = initialCount;

  factory VideoCommentsController.forImage({
    required String imageId,
    required IwaraSite site,
    required IwaraApiClient apiClient,
    int initialCount = 0,
    bool autoPrefetchPreviews = true,
  }) => VideoCommentsController(
    videoId: imageId,
    site: site,
    apiClient: apiClient,
    initialCount: initialCount,
    autoPrefetchPreviews: autoPrefetchPreviews,
    targetType: CommentTargetType.image,
  );

  static const int previewReplyLimit = 2;
  static const int _pageSize = 20;

  final String videoId;
  final IwaraSite site;
  final IwaraApiClient _apiClient;
  final bool autoPrefetchPreviews;
  final CommentTargetType targetType;

  final List<CommentItem> _comments = <CommentItem>[];
  final Map<String, CommentRepliesState> _replies =
      <String, CommentRepliesState>{};
  final Map<String, CancelToken> _replyCancelTokens = <String, CancelToken>{};

  int _totalCount;
  int _currentPage = 0;
  int _loadGeneration = 0;
  bool _hasMore = false;
  bool _hasLoaded = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _submitError;
  bool _needsRulesAgreement = false;
  bool _isCloudflareError = false;
  CancelToken? _cancelToken;
  bool _disposed = false;

  List<CommentItem> get comments => List<CommentItem>.unmodifiable(_comments);
  int get totalCount => _totalCount;
  bool get hasMore => _hasMore;
  bool get hasLoaded => _hasLoaded;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get submitError => _submitError;
  bool get needsRulesAgreement => _needsRulesAgreement;
  bool get isCloudflareError => _isCloudflareError;

  CommentRepliesState? repliesFor(String parentId) => _replies[parentId];

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<PageResult<CommentItem>> _fetchPage({
    String? parentId,
    int page = 0,
    int limit = _pageSize,
    CancelToken? cancelToken,
  }) {
    if (targetType == CommentTargetType.image) {
      return _apiClient.fetchImageComments(
        videoId,
        parentId: parentId,
        page: page,
        limit: limit,
        site: site,
        cancelToken: cancelToken,
      );
    }
    return _apiClient.fetchVideoComments(
      videoId,
      parentId: parentId,
      page: page,
      limit: limit,
      site: site,
      cancelToken: cancelToken,
    );
  }

  /// 详情拉回更准确的 `numComments` 时同步一次未加载前的评论总数展示。
  void syncInitialCount(int numComments) {
    if (!_hasLoaded && numComments > _totalCount) {
      _totalCount = numComments;
      _safeNotify();
    }
  }

  Future<void> loadInitial() async {
    _loadGeneration++;
    final generation = _loadGeneration;
    _cancelToken?.cancel('refresh');
    for (final token in _replyCancelTokens.values) {
      token.cancel('refresh');
    }
    _replyCancelTokens.clear();
    _replies.clear();

    final token = CancelToken();
    _cancelToken = token;

    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _isCloudflareError = false;
    _currentPage = 0;
    _hasMore = false;
    _safeNotify();

    try {
      final result = await _fetchPage(page: 0, cancelToken: token);
      if (token.isCancelled || _disposed || generation != _loadGeneration) {
        return;
      }

      _comments
        ..clear()
        ..addAll(result.results);
      _totalCount = result.count;
      _hasMore = result.hasMore;
      _hasLoaded = true;

      if (autoPrefetchPreviews) {
        unawaited(_prefetchReplyPreviews(result.results, generation));
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || token.isCancelled) return;
      _errorMessage = e.message ?? '评论加载失败';
    } on CloudflareChallengeException catch (e) {
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (!token.isCancelled && !_disposed && generation == _loadGeneration) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;

    final generation = _loadGeneration;
    final token = CancelToken();
    _cancelToken = token;
    _isLoadingMore = true;
    _safeNotify();

    final nextPage = _currentPage + 1;
    try {
      final result = await _fetchPage(page: nextPage, cancelToken: token);
      if (token.isCancelled || _disposed || generation != _loadGeneration) {
        return;
      }

      final existingIds = _comments.map((c) => c.id).toSet();
      final added = <CommentItem>[];
      for (final item in result.results) {
        if (existingIds.add(item.id)) {
          _comments.add(item);
          added.add(item);
        }
      }
      _currentPage = nextPage;
      _totalCount = result.count > _totalCount ? result.count : _totalCount;
      _hasMore = result.hasMore;

      if (autoPrefetchPreviews && added.isNotEmpty) {
        unawaited(_prefetchReplyPreviews(added, generation));
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || token.isCancelled) return;
      _errorMessage = e.message ?? '加载更多评论失败';
    } on CloudflareChallengeException catch (e) {
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (!token.isCancelled && !_disposed && generation == _loadGeneration) {
        _isLoadingMore = false;
        _safeNotify();
      }
    }
  }

  /// 发表顶层评论或回复指定评论。
  Future<bool> submitComment({
    required String body,
    CommentItem? replyTo,
    IwaraUser? currentUser,
    bool rulesAgreement = true,
  }) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      _submitError = '请输入评论内容';
      _needsRulesAgreement = false;
      _safeNotify();
      return false;
    }
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _submitError = null;
    _needsRulesAgreement = false;
    _safeNotify();

    final parentId = replyTo == null
        ? null
        : (replyTo.parentId != null && replyTo.parentId!.isNotEmpty
              ? replyTo.parentId!
              : replyTo.id);

    try {
      final created = targetType == CommentTargetType.image
          ? await _apiClient.postImageComment(
              videoId,
              body: trimmed,
              parentId: parentId,
              rulesAgreement: rulesAgreement,
              site: site,
            )
          : await _apiClient.postVideoComment(
              videoId,
              body: trimmed,
              parentId: parentId,
              rulesAgreement: rulesAgreement,
              site: site,
            );
      if (_disposed) return false;

      if (created.id.isEmpty) {
        await loadInitial();
        return true;
      }

      final normalized = CommentItem(
        id: created.id,
        body: created.body.isNotEmpty ? created.body : trimmed,
        numReplies: created.numReplies,
        parent: created.parent,
        parentId: created.parentId ?? parentId,
        createdAt: created.createdAt ?? DateTime.now(),
        updatedAt: created.updatedAt,
        user: created.user ?? currentUser,
        videoId: created.videoId ?? videoId,
        approved: created.approved,
      );

      if (parentId == null) {
        _comments.insert(0, normalized);
        _totalCount++;
      } else {
        final prev = _replies[parentId] ?? const CommentRepliesState();
        _replies[parentId] = prev.copyWith(
          items: <CommentItem>[...prev.items, normalized],
          totalCount: prev.totalCount + 1,
          hasLoaded: true,
          isExpanded: true,
          clearError: true,
        );
        final parentIdx = _comments.indexWhere((c) => c.id == parentId);
        if (parentIdx != -1) {
          final p = _comments[parentIdx];
          _comments[parentIdx] = CommentItem(
            id: p.id,
            body: p.body,
            numReplies: p.numReplies + 1,
            parent: p.parent,
            parentId: p.parentId,
            createdAt: p.createdAt,
            updatedAt: p.updatedAt,
            user: p.user,
            videoId: p.videoId,
            approved: p.approved,
          );
        }
      }
      return true;
    } on CloudflareChallengeException catch (e) {
      _submitError = e.message;
      return false;
    } on IwaraApiException catch (e) {
      _submitError = e.message;
      if (e.message.contains('社区评论规范') ||
          e.message.contains('rulesNotAccepted')) {
        _needsRulesAgreement = true;
      }
      return false;
    } catch (_) {
      _submitError = '发送评论失败，请稍后重试';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// 编辑自己的评论并原位更新列表。
  Future<bool> editComment(CommentItem comment, String nextBody) async {
    final trimmed = nextBody.trim();
    if (trimmed.isEmpty) {
      _submitError = '评论内容不能为空';
      _safeNotify();
      return false;
    }
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _submitError = null;
    _safeNotify();

    try {
      final updated = await _apiClient.editComment(
        comment.id,
        body: trimmed,
        site: site,
      );
      if (_disposed) return false;

      CommentItem applyUpdate(CommentItem old) => CommentItem(
        id: old.id,
        body: updated.body.isNotEmpty ? updated.body : trimmed,
        numReplies: old.numReplies,
        parent: old.parent,
        parentId: old.parentId,
        createdAt: old.createdAt,
        updatedAt: updated.updatedAt ?? DateTime.now(),
        user: old.user,
        videoId: old.videoId,
        approved: old.approved,
      );

      final topIdx = _comments.indexWhere((c) => c.id == comment.id);
      if (topIdx != -1) {
        _comments[topIdx] = applyUpdate(_comments[topIdx]);
      } else if (comment.parentId != null &&
          _replies.containsKey(comment.parentId)) {
        final prev = _replies[comment.parentId!]!;
        _replies[comment.parentId!] = prev.copyWith(
          items: prev.items
              .map((r) => r.id == comment.id ? applyUpdate(r) : r)
              .toList(),
        );
      }
      return true;
    } on CloudflareChallengeException catch (e) {
      _submitError = e.message;
      return false;
    } on IwaraApiException catch (e) {
      _submitError = e.message;
      return false;
    } catch (_) {
      _submitError = '编辑评论失败，请稍后重试';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// 删除自己的评论并同步计数。
  Future<bool> deleteComment(CommentItem comment) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _submitError = null;
    _safeNotify();

    try {
      await _apiClient.deleteComment(comment.id, site: site);
      if (_disposed) return false;

      final topIdx = _comments.indexWhere((c) => c.id == comment.id);
      if (topIdx != -1) {
        _comments.removeAt(topIdx);
        _replies.remove(comment.id);
        if (_totalCount > 0) _totalCount--;
      } else if (comment.parentId != null &&
          _replies.containsKey(comment.parentId)) {
        final pid = comment.parentId!;
        final prev = _replies[pid]!;
        final nextItems = prev.items.where((r) => r.id != comment.id).toList();
        _replies[pid] = prev.copyWith(
          items: nextItems,
          totalCount: prev.totalCount > 0 ? prev.totalCount - 1 : 0,
        );
        final pIdx = _comments.indexWhere((c) => c.id == pid);
        if (pIdx != -1) {
          final p = _comments[pIdx];
          _comments[pIdx] = CommentItem(
            id: p.id,
            body: p.body,
            numReplies: p.numReplies > 0 ? p.numReplies - 1 : 0,
            parent: p.parent,
            parentId: p.parentId,
            createdAt: p.createdAt,
            updatedAt: p.updatedAt,
            user: p.user,
            videoId: p.videoId,
            approved: p.approved,
          );
        }
      }
      return true;
    } on CloudflareChallengeException catch (e) {
      _submitError = e.message;
      return false;
    } on IwaraApiException catch (e) {
      _submitError = e.message;
      return false;
    } catch (_) {
      _submitError = '删除评论失败，请稍后重试';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> _prefetchReplyPreviews(
    List<CommentItem> parents,
    int generation,
  ) async {
    final targets = parents
        .where((c) => c.hasReplies && !_replies.containsKey(c.id))
        .toList(growable: false);
    if (targets.isEmpty || _disposed || generation != _loadGeneration) return;

    const maxConcurrent = 3;
    for (var i = 0; i < targets.length; i += maxConcurrent) {
      if (_disposed || generation != _loadGeneration) return;
      final batch = targets.skip(i).take(maxConcurrent).toList(growable: false);
      await Future.wait(
        batch.map((parent) => _prefetchSingleReply(parent, generation)),
      );
      if (!_disposed && generation == _loadGeneration) {
        _safeNotify();
      }
    }
  }

  Future<void> _prefetchSingleReply(CommentItem parent, int generation) async {
    final parentId = parent.id;
    if (_replies.containsKey(parentId) || _disposed) return;

    final token = CancelToken();
    _replyCancelTokens[parentId] = token;
    _replies[parentId] = CommentRepliesState(
      totalCount: parent.numReplies,
      isLoading: true,
      isExpanded: false,
    );

    try {
      final result = await _fetchPage(
        parentId: parentId,
        page: 0,
        cancelToken: token,
      );
      if (token.isCancelled || _disposed || generation != _loadGeneration) {
        return;
      }
      final current = _replies[parentId];
      _replies[parentId] = CommentRepliesState(
        items: result.results,
        totalCount: result.count > 0 ? result.count : parent.numReplies,
        currentPage: 0,
        hasMore: result.hasMore,
        hasLoaded: true,
        isLoading: false,
        isExpanded: current?.isExpanded ?? false,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || token.isCancelled) return;
      final current = _replies[parentId];
      if (current?.isExpanded == true) {
        _replies[parentId] = current!.copyWith(
          isLoading: false,
          errorMessage: e.message ?? '回复加载失败',
          isCloudflareError: false,
        );
      } else {
        _replies.remove(parentId);
      }
    } on CloudflareChallengeException catch (e) {
      final current = _replies[parentId];
      if (current?.isExpanded == true) {
        _replies[parentId] = current!.copyWith(
          isLoading: false,
          errorMessage: e.message,
          isCloudflareError: true,
        );
      } else {
        _replies.remove(parentId);
      }
    } on IwaraApiException catch (e) {
      final current = _replies[parentId];
      if (current?.isExpanded == true) {
        _replies[parentId] = current!.copyWith(
          isLoading: false,
          errorMessage: e.message,
          isCloudflareError: false,
        );
      } else {
        _replies.remove(parentId);
      }
    } catch (_) {
      final current = _replies[parentId];
      if (current?.isExpanded != true) {
        _replies.remove(parentId);
      } else {
        _replies[parentId] = current!.copyWith(
          isLoading: false,
          errorMessage: '回复加载失败',
        );
      }
    }
  }

  Future<void> toggleReplies(CommentItem parent) async {
    final parentId = parent.id;
    final current = _replies[parentId];
    if (current != null && (current.hasLoaded || current.isLoading)) {
      _replies[parentId] = current.copyWith(isExpanded: !current.isExpanded);
      _safeNotify();
      return;
    }

    _replies[parentId] = CommentRepliesState(
      totalCount: parent.numReplies,
      isLoading: true,
      isExpanded: true,
    );
    _safeNotify();

    await _fetchRepliesPage(parentId, page: 0, reset: true);
  }

  Future<void> loadMoreReplies(String parentId) async {
    final current = _replies[parentId];
    if (current == null || current.isLoading || !current.hasMore) return;

    _replies[parentId] = current.copyWith(
      isLoading: true,
      clearError: true,
      isCloudflareError: false,
    );
    _safeNotify();

    await _fetchRepliesPage(
      parentId,
      page: current.currentPage + 1,
      reset: false,
    );
  }

  Future<void> retryReplies(String parentId) async {
    final current = _replies[parentId];
    _replies[parentId] = (current ?? const CommentRepliesState()).copyWith(
      isExpanded: true,
      isLoading: true,
      clearError: true,
      isCloudflareError: false,
    );
    _safeNotify();

    await _fetchRepliesPage(parentId, page: 0, reset: true);
  }

  Future<void> _fetchRepliesPage(
    String parentId, {
    required int page,
    required bool reset,
  }) async {
    _replyCancelTokens[parentId]?.cancel('new_request');
    final token = CancelToken();
    _replyCancelTokens[parentId] = token;

    try {
      final result = await _fetchPage(
        parentId: parentId,
        page: page,
        cancelToken: token,
      );
      if (token.isCancelled || _disposed) return;

      final previous = _replies[parentId] ?? const CommentRepliesState();
      final merged = reset
          ? List<CommentItem>.from(result.results)
          : <CommentItem>[...previous.items];
      if (!reset) {
        final seen = merged.map((c) => c.id).toSet();
        for (final item in result.results) {
          if (seen.add(item.id)) {
            merged.add(item);
          }
        }
      }

      _replies[parentId] = previous.copyWith(
        items: merged,
        totalCount: result.count,
        currentPage: page,
        hasMore: result.hasMore,
        hasLoaded: true,
        isLoading: false,
        clearError: true,
        isCloudflareError: false,
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel || token.isCancelled) return;
      final previous = _replies[parentId] ?? const CommentRepliesState();
      _replies[parentId] = previous.copyWith(
        isLoading: false,
        errorMessage: e.message ?? '回复加载失败',
        isCloudflareError: false,
      );
    } on CloudflareChallengeException catch (e) {
      final previous = _replies[parentId] ?? const CommentRepliesState();
      _replies[parentId] = previous.copyWith(
        isLoading: false,
        errorMessage: e.message,
        isCloudflareError: true,
      );
    } on IwaraApiException catch (e) {
      final previous = _replies[parentId] ?? const CommentRepliesState();
      _replies[parentId] = previous.copyWith(
        isLoading: false,
        errorMessage: e.message,
        isCloudflareError: false,
      );
    } catch (e) {
      final previous = _replies[parentId] ?? const CommentRepliesState();
      _replies[parentId] = previous.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
        isCloudflareError: false,
      );
    } finally {
      if (!token.isCancelled && !_disposed) {
        _safeNotify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelToken?.cancel('disposed');
    for (final token in _replyCancelTokens.values) {
      token.cancel('disposed');
    }
    _replyCancelTokens.clear();
    super.dispose();
  }
}
