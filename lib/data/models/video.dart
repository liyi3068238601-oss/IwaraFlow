import 'package:iwara_flow/core/constants/iwara_constants.dart';

int? _toIntOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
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

class TagItem {
  const TagItem({
    required this.id,
    required this.type,
    this.sensitive = false,
  });

  final String id;
  final String type;
  final bool sensitive;

  factory TagItem.fromJson(Map<String, dynamic> json) {
    return TagItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'general',
      sensitive: _toBool(json['sensitive']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type,
        'sensitive': sensitive,
      };
}

class UserAvatar {
  const UserAvatar({
    required this.id,
    required this.name,
    this.mime,
    this.path,
  });

  final String id;
  final String name;
  final String? mime;
  final String? path;

  factory UserAvatar.fromJson(Map<String, dynamic> json) {
    return UserAvatar(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      mime: json['mime']?.toString(),
      path: json['path']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'mime': mime,
        'path': path,
      };
}

class IwaraUser {
  const IwaraUser({
    required this.id,
    this.name = '',
    this.username = '',
    this.avatar,
    this.role = '',
    this.premium = false,
    this.createdAt,
    this.seenAt,
  });

  final String id;
  final String name;
  final String username;
  final UserAvatar? avatar;
  final String role;
  final bool premium;
  final DateTime? createdAt;
  final DateTime? seenAt;

  String get displayName =>
      name.trim().isNotEmpty ? name.trim() : username.trim();

  String get avatarUrl {
    final av = avatar;
    if (av == null || av.id.isEmpty || av.name.isEmpty) {
      return '';
    }
    final fileName = av.name.contains('.') ? av.name : '${av.name}.jpg';
    return '${IwaraConstants.imageBaseUrl}/image/avatar/${av.id}/$fileName';
  }

  String get avatarFallbackUrl {
    final av = avatar;
    if (av == null || av.id.isEmpty || av.name.isEmpty) {
      return '';
    }
    final fileName = av.name.contains('.') ? av.name : '${av.name}.jpg';
    return '${IwaraConstants.imageBaseUrl}/image/original/${av.id}/$fileName';
  }

  IwaraUser copyWith({
    String? name,
    String? username,
    UserAvatar? avatar,
    String? role,
    bool? premium,
    DateTime? createdAt,
    DateTime? seenAt,
  }) {
    return IwaraUser(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      avatar: avatar ?? this.avatar,
      role: role ?? this.role,
      premium: premium ?? this.premium,
      createdAt: createdAt ?? this.createdAt,
      seenAt: seenAt ?? this.seenAt,
    );
  }

  factory IwaraUser.fromJson(Map<String, dynamic> json) {
    final avatarRaw = json['avatar'];
    return IwaraUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      avatar: avatarRaw is Map<String, dynamic>
          ? UserAvatar.fromJson(avatarRaw)
          : null,
      role: json['role']?.toString() ?? '',
      premium: _toBool(json['premium']),
      createdAt: _parseDate(json['createdAt']),
      seenAt: _parseDate(json['seenAt']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'username': username,
        'avatar': avatar?.toJson(),
        'role': role,
        'premium': premium,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        if (seenAt != null) 'seenAt': seenAt!.toIso8601String(),
      };
}

class MediaFile {
  const MediaFile({
    required this.id,
    required this.type,
    required this.path,
    required this.name,
    required this.mime,
    this.size,
    this.width,
    this.height,
    this.duration,
    this.numThumbnails,
    this.animatedPreview = false,
  });

  final String id;
  final String type;
  final String path;
  final String name;
  final String mime;
  final int? size;
  final int? width;
  final int? height;
  final int? duration;
  final int? numThumbnails;
  final bool animatedPreview;

  factory MediaFile.fromJson(Map<String, dynamic> json) {
    return MediaFile(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      mime: json['mime']?.toString() ?? '',
      size: _toIntOrNull(json['size']),
      width: _toIntOrNull(json['width']),
      height: _toIntOrNull(json['height']),
      duration: _toIntOrNull(json['duration']),
      numThumbnails: _toIntOrNull(json['numThumbnails']),
      animatedPreview: _toBool(json['animatedPreview']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type,
        'path': path,
        'name': name,
        'mime': mime,
        'size': size,
        'width': width,
        'height': height,
        'duration': duration,
        'numThumbnails': numThumbnails,
        'animatedPreview': animatedPreview,
      };
}

class CustomThumbnail {
  const CustomThumbnail({
    required this.id,
    required this.type,
    required this.path,
    required this.name,
    required this.mime,
    this.width,
    this.height,
  });

  final String id;
  final String type;
  final String path;
  final String name;
  final String mime;
  final int? width;
  final int? height;

  factory CustomThumbnail.fromJson(Map<String, dynamic> json) {
    return CustomThumbnail(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      mime: json['mime']?.toString() ?? '',
      width: _toIntOrNull(json['width']),
      height: _toIntOrNull(json['height']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type,
        'path': path,
        'name': name,
        'mime': mime,
        'width': width,
        'height': height,
      };
}

class VideoItem {
  const VideoItem({
    required this.id,
    this.slug,
    this.title,
    this.body,
    this.status,
    this.rating,
    this.private = false,
    this.unlisted = false,
    this.thumbnail,
    this.embedUrl,
    this.liked = false,
    this.numLikes = 0,
    this.numViews = 0,
    this.numComments = 0,
    this.file,
    this.customThumbnail,
    this.user,
    this.tags = const <TagItem>[],
    this.createdAt,
    this.updatedAt,
    this.fileUrl,
  });

  final String id;
  final String? slug;
  final String? title;
  final String? body;
  final String? status;
  final String? rating;
  final bool private;
  final bool unlisted;
  final int? thumbnail;
  final String? embedUrl;
  final bool liked;
  final int numLikes;
  final int numViews;
  final int numComments;
  final MediaFile? file;
  final CustomThumbnail? customThumbnail;
  final IwaraUser? user;
  final List<TagItem> tags;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? fileUrl;

  static final RegExp _youtubeIdRegex = RegExp(
    r'(?:youtu\.be\/|youtube(?:-nocookie)?\.com\/(?:.*[?&]v=|embed\/|v\/|shorts\/|live\/))([\w-]{11})',
    caseSensitive: false,
  );

  bool get isEcchi => rating?.toLowerCase() == 'ecchi';

  bool get isExternalVideo => embedUrl != null && embedUrl!.trim().isNotEmpty;

  String get displayTitle {
    final trimmed = (title ?? '').trim();
    return trimmed.isEmpty ? '无标题视频 ($id)' : trimmed;
  }

  static String? extractYoutubeVideoId(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final trimmed = url.trim();
    final match = _youtubeIdRegex.firstMatch(trimmed);
    if (match != null && match.groupCount >= 1) {
      final id = match.group(1);
      if (id != null && id.isNotEmpty) {
        return id;
      }
    }
    try {
      final normalized =
          trimmed.contains('://') ? trimmed : 'https://$trimmed';
      final uri = Uri.parse(normalized);
      final host = uri.host.toLowerCase();
      if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
        for (final seg in uri.pathSegments) {
          if (seg.isNotEmpty) return seg;
        }
      } else if (host.contains('youtube.com') ||
          host.contains('youtube-nocookie.com')) {
        final v = uri.queryParameters['v'];
        if (v != null && v.isNotEmpty) return v;
        final segs = uri.pathSegments;
        final idx = segs.indexWhere(
          (s) => s == 'embed' || s == 'v' || s == 'shorts' || s == 'live',
        );
        if (idx != -1 && idx + 1 < segs.length) {
          return segs[idx + 1];
        }
      }
    } catch (_) {}
    return null;
  }

  String get thumbnailUrl {
    final ct = customThumbnail;
    if (ct != null && ct.id.isNotEmpty && ct.name.isNotEmpty) {
      return '${IwaraConstants.imageBaseUrl}/image/thumbnail/${ct.id}/${ct.name}';
    }
    if (isExternalVideo) {
      final ytId = extractYoutubeVideoId(embedUrl);
      if (ytId != null && ytId.isNotEmpty) {
        return '${IwaraConstants.imageBaseUrl}/image/embed/thumbnail/youtube/$ytId';
      }
      return '';
    }
    final mediaFile = file;
    if (mediaFile != null && mediaFile.id.isNotEmpty) {
      final thumbIndex = (thumbnail ?? 0).toString().padLeft(2, '0');
      return '${IwaraConstants.imageBaseUrl}/image/thumbnail/${mediaFile.id}/thumbnail-$thumbIndex.jpg';
    }
    return '';
  }

  String? get animatedPreviewUrl {
    if (isExternalVideo) return null;
    final mediaFile = file;
    if (mediaFile == null || mediaFile.id.isEmpty || !mediaFile.animatedPreview) {
      return null;
    }
    return '${IwaraConstants.imageBaseUrl}/image/original/${mediaFile.id}/preview.webp';
  }

  String? get formattedDuration {
    final seconds = file?.duration;
    if (seconds == null || seconds <= 0) {
      return null;
    }
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  factory VideoItem.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final tagsList = rawTags is List
        ? rawTags
            .whereType<Map<String, dynamic>>()
            .map(TagItem.fromJson)
            .where((t) => t.id.isNotEmpty)
            .toList()
        : const <TagItem>[];

    final fileRaw = json['file'];
    final customThumbRaw = json['customThumbnail'];
    final userRaw = json['user'];

    return VideoItem(
      id: json['id']?.toString() ?? '',
      slug: json['slug']?.toString(),
      title: json['title']?.toString(),
      body: json['body']?.toString(),
      status: json['status']?.toString(),
      rating: json['rating']?.toString(),
      private: _toBool(json['private']),
      unlisted: _toBool(json['unlisted']),
      thumbnail: _toIntOrNull(json['thumbnail']),
      embedUrl: json['embedUrl']?.toString(),
      liked: _toBool(json['liked']),
      numLikes: _toIntOrNull(json['numLikes']) ?? 0,
      numViews: _toIntOrNull(json['numViews']) ?? 0,
      numComments: _toIntOrNull(json['numComments']) ?? 0,
      file: fileRaw is Map<String, dynamic>
          ? MediaFile.fromJson(fileRaw)
          : null,
      customThumbnail: customThumbRaw is Map<String, dynamic>
          ? CustomThumbnail.fromJson(customThumbRaw)
          : null,
      user: userRaw is Map<String, dynamic>
          ? IwaraUser.fromJson(userRaw)
          : null,
      tags: tagsList,
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
      fileUrl: json['fileUrl']?.toString(),
    );
  }
}

class PageResult<T> {
  const PageResult({
    required this.page,
    required this.limit,
    required this.count,
    required this.results,
  });

  final int page;
  final int limit;
  final int count;
  final List<T> results;

  bool get hasMore => (page + 1) * limit < count;
}
