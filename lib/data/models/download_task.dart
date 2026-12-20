import 'dart:convert';

import 'package:iwara_flow/core/constants/iwara_constants.dart';

enum DownloadStatus {
  queued,
  fetchingUrl,
  downloading,
  paused,
  completed,
  failed,
  canceled,
}

extension DownloadStatusX on DownloadStatus {
  String get label {
    switch (this) {
      case DownloadStatus.queued:
        return '等待中';
      case DownloadStatus.fetchingUrl:
        return '解析直链';
      case DownloadStatus.downloading:
        return '下载中';
      case DownloadStatus.paused:
        return '已暂停';
      case DownloadStatus.completed:
        return '已完成';
      case DownloadStatus.failed:
        return '失败';
      case DownloadStatus.canceled:
        return '已取消';
    }
  }

  bool get isActive =>
      this == DownloadStatus.queued ||
      this == DownloadStatus.fetchingUrl ||
      this == DownloadStatus.downloading;
}

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.videoId,
    required this.title,
    required this.authorName,
    required this.thumbnailUrl,
    required this.quality,
    this.tags = const <String>[],
    this.durationSeconds,
    required this.sourceUrl,
    required this.savePath,
    required this.partPath,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    required this.status,
    this.errorMessage,
    required this.createdAt,
    required this.updatedAt,
    this.site = IwaraSite.main,
    this.speedBytesPerSec = 0,
  });

  final String id;
  final String videoId;
  final String title;
  final String authorName;
  final String thumbnailUrl;
  final String quality;
  final List<String> tags;
  final int? durationSeconds;
  final String sourceUrl;
  final String savePath;
  final String partPath;
  final int downloadedBytes;
  final int totalBytes;
  final DownloadStatus status;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final IwaraSite site;
  final double speedBytesPerSec;

  double get progress {
    if (status == DownloadStatus.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  DownloadTask copyWith({
    String? sourceUrl,
    String? savePath,
    String? partPath,
    int? downloadedBytes,
    int? totalBytes,
    DownloadStatus? status,
    String? errorMessage,
    bool clearError = false,
    DateTime? updatedAt,
    double? speedBytesPerSec,
  }) {
    return DownloadTask(
      id: id,
      videoId: videoId,
      title: title,
      authorName: authorName,
      thumbnailUrl: thumbnailUrl,
      quality: quality,
      tags: tags,
      durationSeconds: durationSeconds,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      savePath: savePath ?? this.savePath,
      partPath: partPath ?? this.partPath,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      site: site,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'video_id': videoId,
        'title': title,
        'author_name': authorName,
        'thumbnail_url': thumbnailUrl,
        'quality': quality,
        'tags_json': jsonEncode(tags),
        'duration_seconds': durationSeconds,
        'source_url': sourceUrl,
        'save_path': savePath,
        'part_path': partPath,
        'downloaded_bytes': downloadedBytes,
        'total_bytes': totalBytes,
        'status': status.name,
        'error_message': errorMessage,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'site': site.storageKey,
      };

  factory DownloadTask.fromMap(Map<String, dynamic> map) {
    List<String> parsedTags = const <String>[];
    final tagsRaw = map['tags_json']?.toString();
    if (tagsRaw != null && tagsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(tagsRaw);
        if (decoded is List) {
          parsedTags = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }

    final statusName = map['status']?.toString() ?? 'paused';
    final parsedStatus = DownloadStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => DownloadStatus.paused,
    );

    final siteName = map['site']?.toString() ?? 'main';
    final parsedSite = IwaraSite.values.firstWhere(
      (s) => s.storageKey == siteName,
      orElse: () => IwaraSite.main,
    );

    return DownloadTask(
      id: map['id']?.toString() ?? '',
      videoId: map['video_id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      authorName: map['author_name']?.toString() ?? '',
      thumbnailUrl: map['thumbnail_url']?.toString() ?? '',
      quality: map['quality']?.toString() ?? 'Source',
      tags: parsedTags,
      durationSeconds: (map['duration_seconds'] as num?)?.toInt(),
      sourceUrl: map['source_url']?.toString() ?? '',
      savePath: map['save_path']?.toString() ?? '',
      partPath: map['part_path']?.toString() ?? '',
      downloadedBytes: (map['downloaded_bytes'] as num?)?.toInt() ?? 0,
      totalBytes: (map['total_bytes'] as num?)?.toInt() ?? 0,
      status: parsedStatus,
      errorMessage: map['error_message']?.toString(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as num?)?.toInt() ?? 0,
      ),
      site: parsedSite,
    );
  }
}
