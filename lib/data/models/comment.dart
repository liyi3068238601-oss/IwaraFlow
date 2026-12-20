import 'package:iwara_flow/data/models/video.dart';

int _toInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

bool _toBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final raw = value?.toString().toLowerCase();
  return raw == 'true' || raw == '1';
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

/// 视频评论数据模型，支持顶层评论与基于 `parent` 的嵌套回复。
class CommentItem {
  const CommentItem({
    required this.id,
    this.body = '',
    this.numReplies = 0,
    this.parent,
    this.parentId,
    this.createdAt,
    this.updatedAt,
    this.user,
    this.videoId,
    this.approved = false,
  });

  final String id;
  final String body;
  final int numReplies;
  final CommentItem? parent;
  final String? parentId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final IwaraUser? user;
  final String? videoId;
  final bool approved;

  bool get hasReplies => numReplies > 0;

  String get displayBody => body.trim();

  bool get isEdited =>
      updatedAt != null &&
      createdAt != null &&
      updatedAt!.difference(createdAt!).inSeconds.abs() > 5;

  factory CommentItem.fromJson(Map<String, dynamic> json) {
    final parentRaw = json['parent'];
    CommentItem? parsedParent;
    String? resolvedParentId;
    if (parentRaw is Map<String, dynamic>) {
      parsedParent = CommentItem.fromJson(parentRaw);
      resolvedParentId = parsedParent.id.isNotEmpty ? parsedParent.id : null;
    } else if (parentRaw is String && parentRaw.trim().isNotEmpty) {
      resolvedParentId = parentRaw.trim();
    } else {
      final fallbackParentId = json['parentId']?.toString().trim();
      if (fallbackParentId != null && fallbackParentId.isNotEmpty) {
        resolvedParentId = fallbackParentId;
      }
    }

    final userRaw = json['user'];
    return CommentItem(
      id: json['id']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      numReplies: _toInt(json['numReplies']),
      parent: parsedParent,
      parentId: resolvedParentId,
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
      user: userRaw is Map<String, dynamic>
          ? IwaraUser.fromJson(userRaw)
          : null,
      videoId: json['videoId']?.toString(),
      approved: _toBool(json['approved']),
    );
  }
}
