import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/network/x_version_signer.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/video_source.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 支持 HTTP Range 断点续传、过期直链自动刷新与并发队列控制的下载管理器。
class DownloadManager extends ChangeNotifier {
  DownloadManager({
    required DownloadTaskStore store,
    required SettingsStore settings,
    IwaraApiClient? apiClient,
    Future<String> Function(String videoId, String quality, IwaraSite site)?
        resolveUrlOverride,
    Future<Map<String, String>> Function(IwaraSite site, Uri targetUri)?
        mediaHeadersProvider,
    Dio? downloadDio,
    Future<Directory> Function()? downloadsDirectoryProvider,
  })  : _store = store,
        _settings = settings,
        _apiClient = apiClient,
        _resolveUrlOverride = resolveUrlOverride,
        _mediaHeadersProvider = mediaHeadersProvider,
        _downloadDio = downloadDio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(minutes: 10),
              ),
            ),
        _downloadsDirectoryProvider = downloadsDirectoryProvider {
    _settings.addListener(_onSettingsChanged);
  }

  final DownloadTaskStore _store;
  final SettingsStore _settings;
  final IwaraApiClient? _apiClient;
  final Future<String> Function(String videoId, String quality, IwaraSite site)?
      _resolveUrlOverride;
  final Future<Map<String, String>> Function(IwaraSite site, Uri targetUri)?
      _mediaHeadersProvider;
  final Dio _downloadDio;
  final Future<Directory> Function()? _downloadsDirectoryProvider;

  final List<DownloadTask> _tasks = <DownloadTask>[];
  final Map<String, CancelToken> _cancelTokens = <String, CancelToken>{};
  final Set<String> _activeRunIds = <String>{};
  final Set<String> _userPausedIds = <String>{};
  final Set<String> _userCanceledIds = <String>{};
  bool _initialized = false;

  List<DownloadTask> get tasks => List<DownloadTask>.unmodifiable(_tasks);

  List<DownloadTask> get activeQueueTasks => _tasks
      .where((t) => t.status != DownloadStatus.completed)
      .toList(growable: false);

  List<DownloadTask> get completedTasks => _tasks
      .where((t) => t.status == DownloadStatus.completed)
      .toList(growable: false);

  int get runningOrQueuedCount =>
      _tasks.where((t) => t.status.isActive).length;

  int get totalLocalStorageBytes {
    var sum = 0;
    for (final task in completedTasks) {
      if (task.totalBytes > 0) {
        sum += task.totalBytes;
      } else {
        sum += task.downloadedBytes;
      }
    }
    return sum;
  }

  void _onSettingsChanged() {
    _pumpQueue();
  }

  Future<void> init() async {
    if (_initialized) return;
    final saved = await _store.loadAll();
    _tasks.clear();
    for (final task in saved) {
      if (task.status.isActive) {
        // 应用重启后将未完成的活跃任务恢复为已暂停，保留 .part 文件供用户续传。
        final recovered = task.copyWith(
          status: DownloadStatus.paused,
          speedBytesPerSec: 0,
          updatedAt: DateTime.now(),
        );
        _tasks.add(recovered);
        await _store.upsert(recovered);
      } else {
        _tasks.add(task);
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<Directory> _resolveDownloadsDir() async {
    if (_downloadsDirectoryProvider != null) {
      final dir = await _downloadsDirectoryProvider();
      await dir.create(recursive: true);
      return dir;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'iwara_downloads'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<DownloadTask> enqueueVideo(
    VideoItem video,
    VideoSource source, {
    IwaraSite site = IwaraSite.main,
  }) async {
    final taskId = '${video.id}_${source.name}';
    final existingIdx = _tasks.indexWhere((t) => t.id == taskId);
    final freshUrl = source.preferredDownloadUrl;

    if (existingIdx != -1) {
      final existing = _tasks[existingIdx];
      if (existing.status == DownloadStatus.completed) {
        final targetFile = File(existing.savePath);
        if (await targetFile.exists()) {
          return existing;
        }
      }
      if (existing.status.isActive) {
        return existing;
      }

      final resumed = existing.copyWith(
        sourceUrl: freshUrl.isNotEmpty ? freshUrl : existing.sourceUrl,
        status: DownloadStatus.queued,
        clearError: true,
        speedBytesPerSec: 0,
        updatedAt: DateTime.now(),
      );
      _tasks[existingIdx] = resumed;
      await _store.upsert(resumed);
      notifyListeners();
      _pumpQueue();
      return resumed;
    }

    final dir = await _resolveDownloadsDir();
    final safeBaseName = _sanitizeFileName(
      '${video.displayTitle}_${video.id}_${source.name}',
    );
    final savePath = p.join(dir.path, '$safeBaseName.mp4');
    final partPath = '$savePath.part';
    final now = DateTime.now();

    final task = DownloadTask(
      id: taskId,
      videoId: video.id,
      title: video.displayTitle,
      authorName: video.user?.displayName ?? '未知作者',
      thumbnailUrl: video.thumbnailUrl,
      quality: source.name,
      tags: video.tags.map((t) => t.id).toList(),
      durationSeconds: video.file?.duration,
      sourceUrl: freshUrl,
      savePath: savePath,
      partPath: partPath,
      downloadedBytes: 0,
      totalBytes: 0,
      status: DownloadStatus.queued,
      createdAt: now,
      updatedAt: now,
      site: site,
    );

    _tasks.insert(0, task);
    await _store.upsert(task);
    notifyListeners();
    _pumpQueue();
    return task;
  }

  Future<void> pauseTask(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (current.status == DownloadStatus.completed ||
        current.status == DownloadStatus.paused) {
      return;
    }

    if (_activeRunIds.contains(taskId)) {
      _userPausedIds.add(taskId);
      _cancelTokens[taskId]?.cancel('paused_by_user');
    } else {
      final paused = current.copyWith(
        status: DownloadStatus.paused,
        speedBytesPerSec: 0,
        updatedAt: DateTime.now(),
      );
      _tasks[idx] = paused;
      await _store.upsert(paused);
      notifyListeners();
    }
  }

  Future<void> resumeTask(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final current = _tasks[idx];
    if (current.status == DownloadStatus.completed || current.status.isActive) {
      return;
    }

    _userPausedIds.remove(taskId);
    _userCanceledIds.remove(taskId);

    final queued = current.copyWith(
      status: DownloadStatus.queued,
      clearError: true,
      speedBytesPerSec: 0,
      updatedAt: DateTime.now(),
    );
    _tasks[idx] = queued;
    await _store.upsert(queued);
    notifyListeners();
    _pumpQueue();
  }

  Future<void> cancelAndDeleteTask(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;
    final current = _tasks[idx];

    if (_activeRunIds.contains(taskId)) {
      _userCanceledIds.add(taskId);
      _cancelTokens[taskId]?.cancel('canceled_by_user');
      // 活跃任务会在 _runTask finally 中清理文件；先从列表移除并删库。
    } else {
      await _deleteFilesForTask(current);
    }

    _tasks.removeWhere((t) => t.id == taskId);
    await _store.delete(taskId);
    notifyListeners();
  }

  Future<void> _deleteFilesForTask(DownloadTask task) async {
    for (final path in <String>[task.partPath, task.savePath]) {
      if (path.isEmpty) continue;
      final file = File(path);
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
  }

  void _pumpQueue() {
    while (_activeRunIds.length < _settings.maxConcurrentDownloads) {
      DownloadTask? next;
      for (final task in _tasks.reversed) {
        if (task.status == DownloadStatus.queued &&
            !_activeRunIds.contains(task.id)) {
          next = task;
          break;
        }
      }
      if (next == null) break;

      _activeRunIds.add(next.id);
      unawaited(_runTask(next));
    }
  }

  Future<void> _runTask(DownloadTask initialTask) async {
    final taskId = initialTask.id;
    final cancelToken = CancelToken();
    _cancelTokens[taskId] = cancelToken;
    IOSink? sink;

    try {
      var task = _latestTask(taskId) ?? initialTask;
      var downloadUrl = task.sourceUrl;

      if (downloadUrl.isEmpty || XVersionSigner.isUrlExpired(downloadUrl)) {
        task = await _updateTask(
          taskId,
          status: DownloadStatus.fetchingUrl,
          clearError: true,
        );
        downloadUrl = await _resolveFreshDownloadUrl(
          task.videoId,
          task.quality,
          task.site,
        );
        if (cancelToken.isCancelled) {
          throw DioException.requestCancelled(
            requestOptions: RequestOptions(path: downloadUrl),
            reason: cancelToken.cancelError?.error,
          );
        }
        task = await _updateTask(taskId, sourceUrl: downloadUrl);
      }

      var refreshedOnce = false;
      var resetRangeOnce = false;

      while (true) {
        final partFile = File(task.partPath);
        await partFile.parent.create(recursive: true);
        var existingBytes =
            await partFile.exists() ? await partFile.length() : 0;

        final uri = Uri.parse(downloadUrl);
        final mediaHeaders = await _buildMediaHeaders(task.site, uri);
        final requestHeaders = <String, dynamic>{
          ...mediaHeaders,
          if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
        };

        Response<ResponseBody> response;
        try {
          response = await _downloadDio.getUri<ResponseBody>(
            uri,
            options: Options(
              responseType: ResponseType.stream,
              headers: requestHeaders,
              validateStatus: (int? status) =>
                  status != null &&
                  (status == 200 || status == 206 || status == 416),
            ),
            cancelToken: cancelToken,
          );
        } on DioException catch (e) {
          final status = e.response?.statusCode;
          if (!refreshedOnce && (status == 403 || status == 410)) {
            refreshedOnce = true;
            task = await _updateTask(taskId, status: DownloadStatus.fetchingUrl);
            downloadUrl = await _resolveFreshDownloadUrl(
              task.videoId,
              task.quality,
              task.site,
            );
            task = await _updateTask(taskId, sourceUrl: downloadUrl);
            continue;
          }
          rethrow;
        }

        if (response.statusCode == 416 && !resetRangeOnce) {
          resetRangeOnce = true;
          if (await partFile.exists()) {
            await partFile.delete();
          }
          continue;
        }

        final isPartial = response.statusCode == 206;
        if (!isPartial) {
          existingBytes = 0;
        }

        final totalBytes = _resolveTotalBytes(
          response: response,
          existingBytes: existingBytes,
          isPartial: isPartial,
        );

        task = await _updateTask(
          taskId,
          status: DownloadStatus.downloading,
          downloadedBytes: existingBytes,
          totalBytes: totalBytes,
          clearError: true,
        );

        sink = partFile.openWrite(
          mode: isPartial ? FileMode.append : FileMode.write,
        );

        var currentBytes = existingBytes;
        var lastTickBytes = existingBytes;
        var lastTickAt = DateTime.now();

        final stream = response.data?.stream;
        if (stream == null) {
          throw StateError('下载响应流为空');
        }

        await for (final chunk in stream) {
          if (cancelToken.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: response.requestOptions,
              reason: cancelToken.cancelError?.error,
            );
          }
          sink.add(chunk);
          currentBytes += chunk.length;

          final now = DateTime.now();
          final elapsedMs = now.difference(lastTickAt).inMilliseconds;
          if (elapsedMs >= 250) {
            final deltaBytes = currentBytes - lastTickBytes;
            final speed = deltaBytes * 1000.0 / elapsedMs;
            lastTickBytes = currentBytes;
            lastTickAt = now;
            await _updateTask(
              taskId,
              downloadedBytes: currentBytes,
              totalBytes: totalBytes,
              speedBytesPerSec: speed,
              persist: false,
            );
          }
        }

        await sink.flush();
        await sink.close();
        sink = null;

        final saveFile = File(task.savePath);
        if (await saveFile.exists()) {
          await saveFile.delete();
        }
        await partFile.rename(task.savePath);

        await _updateTask(
          taskId,
          status: DownloadStatus.completed,
          downloadedBytes: currentBytes,
          totalBytes: totalBytes > 0 ? totalBytes : currentBytes,
          speedBytesPerSec: 0,
          clearError: true,
        );
        break;
      }
    } on DioException catch (e) {
      await _safeCloseSink(sink);
      sink = null;

      if (e.type == DioExceptionType.cancel) {
        if (_userCanceledIds.remove(taskId)) {
          await _deleteFilesForTask(initialTask);
        } else {
          _userPausedIds.remove(taskId);
          final partFile = File(initialTask.partPath);
          final actualBytes =
              await partFile.exists() ? await partFile.length() : 0;
          await _updateTask(
            taskId,
            status: DownloadStatus.paused,
            downloadedBytes: actualBytes,
            speedBytesPerSec: 0,
          );
        }
      } else {
        await _updateTask(
          taskId,
          status: DownloadStatus.failed,
          errorMessage: e.message ?? '网络下载失败',
          speedBytesPerSec: 0,
        );
      }
    } catch (e) {
      await _safeCloseSink(sink);
      sink = null;
      if (_userCanceledIds.remove(taskId)) {
        await _deleteFilesForTask(initialTask);
      } else {
        await _updateTask(
          taskId,
          status: DownloadStatus.failed,
          errorMessage: e.toString(),
          speedBytesPerSec: 0,
        );
      }
    } finally {
      await _safeCloseSink(sink);
      _cancelTokens.remove(taskId);
      _activeRunIds.remove(taskId);
      _pumpQueue();
    }
  }

  Future<void> _safeCloseSink(IOSink? sink) async {
    if (sink == null) return;
    try {
      await sink.flush();
    } catch (_) {}
    try {
      await sink.close();
    } catch (_) {}
  }

  int _resolveTotalBytes({
    required Response<ResponseBody> response,
    required int existingBytes,
    required bool isPartial,
  }) {
    final contentRange = response.headers.value('content-range');
    if (contentRange != null) {
      final slashIdx = contentRange.lastIndexOf('/');
      if (slashIdx != -1) {
        final totalStr = contentRange.substring(slashIdx + 1).trim();
        final parsed = int.tryParse(totalStr);
        if (parsed != null && parsed > 0) {
          return parsed;
        }
      }
    }
    final contentLengthStr = response.headers.value('content-length');
    final contentLength =
        contentLengthStr != null ? (int.tryParse(contentLengthStr) ?? 0) : 0;
    if (contentLength > 0) {
      return isPartial ? existingBytes + contentLength : contentLength;
    }
    return 0;
  }

  Future<String> _resolveFreshDownloadUrl(
    String videoId,
    String quality,
    IwaraSite site,
  ) async {
    if (_resolveUrlOverride != null) {
      return _resolveUrlOverride(videoId, quality, site);
    }
    final client = _apiClient;
    if (client == null) {
      throw StateError('缺少 IwaraApiClient，无法刷新视频直链');
    }
    final detail = await client.fetchVideoDetail(videoId, site: site);
    final fileUrl = detail.fileUrl;
    if (fileUrl == null || fileUrl.isEmpty) {
      throw StateError('视频不存在或无可用媒体地址');
    }
    final sources = await client.fetchVideoSources(fileUrl, site: site);
    if (sources.isEmpty) {
      throw StateError('未获取到可用画质');
    }
    final target = sources.firstWhere(
      (s) => s.name.toLowerCase() == quality.toLowerCase(),
      orElse: () => sources.first,
    );
    final url = target.preferredDownloadUrl;
    if (url.isEmpty) {
      throw StateError('解析到的下载地址为空');
    }
    return url;
  }

  Future<Map<String, String>> _buildMediaHeaders(
    IwaraSite site,
    Uri targetUri,
  ) async {
    if (_mediaHeadersProvider != null) {
      return _mediaHeadersProvider(site, targetUri);
    }
    if (_apiClient != null) {
      return _apiClient.buildMediaHeaders(site: site, targetUri: targetUri);
    }
    return <String, String>{
      'Referer': site.baseUrl,
      'Origin': site.baseUrl,
      'User-Agent': _settings.userAgent,
    };
  }

  DownloadTask? _latestTask(String taskId) {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    return idx == -1 ? null : _tasks[idx];
  }

  Future<DownloadTask> _updateTask(
    String taskId, {
    String? sourceUrl,
    int? downloadedBytes,
    int? totalBytes,
    DownloadStatus? status,
    String? errorMessage,
    bool clearError = false,
    double? speedBytesPerSec,
    bool persist = true,
  }) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) {
      throw StateError('下载任务不存在: $taskId');
    }
    final updated = _tasks[idx].copyWith(
      sourceUrl: sourceUrl,
      downloadedBytes: downloadedBytes,
      totalBytes: totalBytes,
      status: status,
      errorMessage: errorMessage,
      clearError: clearError,
      speedBytesPerSec: speedBytesPerSec,
      updatedAt: DateTime.now(),
    );
    _tasks[idx] = updated;
    if (persist) {
      await _store.upsert(updated);
    }
    notifyListeners();
    return updated;
  }

  static String _sanitizeFileName(String raw) {
    final sanitized = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|\r\n]+'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (sanitized.length <= 96) {
      return sanitized.isEmpty ? 'video' : sanitized;
    }
    return sanitized.substring(0, 96);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    for (final token in _cancelTokens.values) {
      if (!token.isCancelled) {
        token.cancel('manager_disposed');
      }
    }
    _cancelTokens.clear();
    super.dispose();
  }
}
