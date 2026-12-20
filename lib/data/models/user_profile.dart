import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/video.dart';

int? _readOptionalInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

bool _readBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final raw = value?.toString().toLowerCase();
  return raw == 'true' || raw == '1';
}

/// Iwara 用户完整个人主页信息（来自 `/profile/{username}`）。
class UserProfile {
  const UserProfile({
    required this.user,
    this.body = '',
    this.header,
    this.following = false,
    this.friend = false,
    this.followersCount,
    this.followingCount,
    this.videosCount,
    this.imagesCount,
    this.createdAt,
    this.seenAt,
  });

  final IwaraUser user;
  final String body;
  final UserAvatar? header;
  final bool following;
  final bool friend;
  final int? followersCount;
  final int? followingCount;
  final int? videosCount;
  final int? imagesCount;
  final DateTime? createdAt;
  final DateTime? seenAt;

  String get headerUrl {
    final h = header;
    if (h == null || h.id.isEmpty || h.name.isEmpty) {
      return '';
    }
    final fileName = h.name.contains('.') ? h.name : '${h.name}.jpg';
    return '${IwaraConstants.imageBaseUrl}/image/profileHeader/${h.id}/$fileName';
  }

  String get headerFallbackUrl {
    final h = header;
    if (h == null || h.id.isEmpty || h.name.isEmpty) {
      return '';
    }
    final fileName = h.name.contains('.') ? h.name : '${h.name}.jpg';
    return '${IwaraConstants.imageBaseUrl}/image/original/${h.id}/$fileName';
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final userMap = rawUser is Map<String, dynamic> ? rawUser : json;
    final headerRaw = json['header'] ?? json['profileHeader'];
    final bodyRaw = json['body'] ?? json['bio'] ?? userMap['body'];
    final createdRaw = json['createdAt'] ?? userMap['createdAt'];
    final seenRaw = json['seenAt'] ?? userMap['seenAt'];

    return UserProfile(
      user: IwaraUser.fromJson(userMap),
      body: bodyRaw?.toString() ?? '',
      header: headerRaw is Map<String, dynamic> &&
              (headerRaw['id']?.toString() ?? '').isNotEmpty
          ? UserAvatar.fromJson(headerRaw)
          : null,
      following: _readBool(json['following']),
      friend: _readBool(json['friend']),
      followersCount: _readOptionalInt(
        json['followers'] ?? json['followersCount'] ?? userMap['followersCount'],
      ),
      followingCount: _readOptionalInt(
        json['followingCount'] ?? userMap['followingCount'] ??
            (json['following'] is num ? json['following'] : null),
      ),
      videosCount: _readOptionalInt(json['numVideos'] ?? json['videosCount']),
      imagesCount: _readOptionalInt(json['numImages'] ?? json['imagesCount']),
      createdAt: createdRaw == null ? null : DateTime.tryParse('$createdRaw'),
      seenAt: seenRaw == null ? null : DateTime.tryParse('$seenRaw'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'user': user.toJson(),
    'body': body,
    if (header != null) 'header': header!.toJson(),
    'following': following,
    'friend': friend,
    if (followersCount != null) 'followersCount': followersCount,
    if (followingCount != null) 'followingCount': followingCount,
    if (videosCount != null) 'videosCount': videosCount,
    if (imagesCount != null) 'imagesCount': imagesCount,
    if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    if (seenAt != null) 'seenAt': seenAt!.toIso8601String(),
  };

  UserProfile copyWith({
    IwaraUser? user,
    String? body,
    UserAvatar? header,
    bool? following,
    bool? friend,
    int? followersCount,
    int? followingCount,
    int? videosCount,
    int? imagesCount,
  }) {
    return UserProfile(
      user: user ?? this.user,
      body: body ?? this.body,
      header: header ?? this.header,
      following: following ?? this.following,
      friend: friend ?? this.friend,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      videosCount: videosCount ?? this.videosCount,
      imagesCount: imagesCount ?? this.imagesCount,
      createdAt: createdAt,
      seenAt: seenAt,
    );
  }
}
