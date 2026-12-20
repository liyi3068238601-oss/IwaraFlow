import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/video.dart';

/// 供本地历史与收藏还原封面和基础信息的视频快照字段。
class _VideoSnapshotFields {
  const _VideoSnapshotFields({
    required this.videoId,
    required this.title,
    required this.authorId,
    required this.authorName,
    required this.authorUsername,
    required this.authorAvatarId,
    required this.authorAvatarName,
    required this.fileId,
    required this.thumbnailIndex,
    required this.customThumbId,
    required this.customThumbName,
    required this.durationSeconds,
    required this.rating,
    required this.numViews,
    required this.numLikes,
    required this.numComments,
    required this.embedUrl,
    required this.site,
  });

  final String videoId;
  final String title;
  final String authorId;
  final String authorName;
  final String authorUsername;
  final String authorAvatarId;
  final String authorAvatarName;
  final String fileId;
  final int thumbnailIndex;
  final String customThumbId;
  final String customThumbName;
  final int? durationSeconds;
  final String rating;
  final int numViews;
  final int numLikes;
  final int numComments;
  final String embedUrl;
  final IwaraSite site;

  factory _VideoSnapshotFields.fromVideo(VideoItem video, IwaraSite site) {
    return _VideoSnapshotFields(
      videoId: video.id,
      title: video.displayTitle,
      authorId: video.user?.id ?? '',
      authorName: video.user?.name ?? '',
      authorUsername: video.user?.username ?? '',
      authorAvatarId: video.user?.avatar?.id ?? '',
      authorAvatarName: video.user?.avatar?.name ?? '',
      fileId: video.file?.id ?? '',
      thumbnailIndex: video.thumbnail ?? 0,
      customThumbId: video.customThumbnail?.id ?? '',
      customThumbName: video.customThumbnail?.name ?? '',
      durationSeconds: video.file?.duration,
      rating: video.rating ?? '',
      numViews: video.numViews,
      numLikes: video.numLikes,
      numComments: video.numComments,
      embedUrl: video.embedUrl ?? '',
      site: site,
    );
  }

  factory _VideoSnapshotFields.fromMap(Map<String, dynamic> map) {
    final siteRaw = map['site']?.toString() ?? '';
    final parsedSite = IwaraSite.values.firstWhere(
      (s) => s.storageKey == siteRaw,
      orElse: () => IwaraSite.main,
    );
    return _VideoSnapshotFields(
      videoId: map['video_id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      authorId: map['author_id']?.toString() ?? '',
      authorName: map['author_name']?.toString() ?? '',
      authorUsername: map['author_username']?.toString() ?? '',
      authorAvatarId: map['author_avatar_id']?.toString() ?? '',
      authorAvatarName: map['author_avatar_name']?.toString() ?? '',
      fileId: map['file_id']?.toString() ?? '',
      thumbnailIndex: (map['thumbnail_index'] as num?)?.toInt() ?? 0,
      customThumbId: map['custom_thumb_id']?.toString() ?? '',
      customThumbName: map['custom_thumb_name']?.toString() ?? '',
      durationSeconds: (map['duration_seconds'] as num?)?.toInt(),
      rating: map['rating']?.toString() ?? '',
      numViews: (map['num_views'] as num?)?.toInt() ?? 0,
      numLikes: (map['num_likes'] as num?)?.toInt() ?? 0,
      numComments: (map['num_comments'] as num?)?.toInt() ?? 0,
      embedUrl: map['embed_url']?.toString() ?? '',
      site: parsedSite,
    );
  }

  Map<String, dynamic> toBaseMap() => <String, dynamic>{
    'video_id': videoId,
    'title': title,
    'author_id': authorId,
    'author_name': authorName,
    'author_username': authorUsername,
    'author_avatar_id': authorAvatarId,
    'author_avatar_name': authorAvatarName,
    'file_id': fileId,
    'thumbnail_index': thumbnailIndex,
    'custom_thumb_id': customThumbId,
    'custom_thumb_name': customThumbName,
    'duration_seconds': durationSeconds,
    'rating': rating,
    'num_views': numViews,
    'num_likes': numLikes,
    'num_comments': numComments,
    'embed_url': embedUrl,
    'site': site.storageKey,
  };

  VideoItem toVideoItem({DateTime? timestamp}) {
    final hasAuthor =
        authorId.isNotEmpty ||
        authorName.isNotEmpty ||
        authorUsername.isNotEmpty;
    final hasAvatar =
        authorAvatarId.isNotEmpty && authorAvatarName.isNotEmpty;
    final hasFile =
        fileId.isNotEmpty || (durationSeconds != null && durationSeconds! > 0);
    final hasCustomThumb =
        customThumbId.isNotEmpty && customThumbName.isNotEmpty;

    return VideoItem(
      id: videoId,
      title: title,
      rating: rating.isEmpty ? null : rating,
      thumbnail: thumbnailIndex,
      embedUrl: embedUrl.isEmpty ? null : embedUrl,
      numViews: numViews,
      numLikes: numLikes,
      numComments: numComments,
      createdAt: timestamp,
      file: hasFile
          ? MediaFile(
              id: fileId,
              type: 'video',
              path: '',
              name: '',
              mime: 'video/mp4',
              duration: durationSeconds,
            )
          : null,
      customThumbnail: hasCustomThumb
          ? CustomThumbnail(
              id: customThumbId,
              type: 'image',
              path: '',
              name: customThumbName,
              mime: 'image/jpeg',
            )
          : null,
      user: hasAuthor
          ? IwaraUser(
              id: authorId,
              name: authorName,
              username: authorUsername,
              avatar: hasAvatar
                  ? UserAvatar(id: authorAvatarId, name: authorAvatarName)
                  : null,
            )
          : null,
    );
  }
}

/// 本地观看历史记录条目。
class WatchHistoryEntry {
  const WatchHistoryEntry({
    required this.videoId,
    required this.title,
    required this.authorId,
    required this.authorName,
    required this.authorUsername,
    required this.authorAvatarId,
    required this.authorAvatarName,
    required this.fileId,
    required this.thumbnailIndex,
    required this.customThumbId,
    required this.customThumbName,
    required this.durationSeconds,
    required this.rating,
    required this.numViews,
    required this.numLikes,
    required this.numComments,
    required this.embedUrl,
    required this.site,
    required this.watchedAt,
  });

  final String videoId;
  final String title;
  final String authorId;
  final String authorName;
  final String authorUsername;
  final String authorAvatarId;
  final String authorAvatarName;
  final String fileId;
  final int thumbnailIndex;
  final String customThumbId;
  final String customThumbName;
  final int? durationSeconds;
  final String rating;
  final int numViews;
  final int numLikes;
  final int numComments;
  final String embedUrl;
  final IwaraSite site;
  final DateTime watchedAt;

  factory WatchHistoryEntry.fromVideo(
    VideoItem video,
    IwaraSite site, {
    DateTime? watchedAt,
  }) {
    final s = _VideoSnapshotFields.fromVideo(video, site);
    return WatchHistoryEntry(
      videoId: s.videoId,
      title: s.title,
      authorId: s.authorId,
      authorName: s.authorName,
      authorUsername: s.authorUsername,
      authorAvatarId: s.authorAvatarId,
      authorAvatarName: s.authorAvatarName,
      fileId: s.fileId,
      thumbnailIndex: s.thumbnailIndex,
      customThumbId: s.customThumbId,
      customThumbName: s.customThumbName,
      durationSeconds: s.durationSeconds,
      rating: s.rating,
      numViews: s.numViews,
      numLikes: s.numLikes,
      numComments: s.numComments,
      embedUrl: s.embedUrl,
      site: s.site,
      watchedAt: watchedAt ?? DateTime.now(),
    );
  }

  factory WatchHistoryEntry.fromMap(Map<String, dynamic> map) {
    final s = _VideoSnapshotFields.fromMap(map);
    return WatchHistoryEntry(
      videoId: s.videoId,
      title: s.title,
      authorId: s.authorId,
      authorName: s.authorName,
      authorUsername: s.authorUsername,
      authorAvatarId: s.authorAvatarId,
      authorAvatarName: s.authorAvatarName,
      fileId: s.fileId,
      thumbnailIndex: s.thumbnailIndex,
      customThumbId: s.customThumbId,
      customThumbName: s.customThumbName,
      durationSeconds: s.durationSeconds,
      rating: s.rating,
      numViews: s.numViews,
      numLikes: s.numLikes,
      numComments: s.numComments,
      embedUrl: s.embedUrl,
      site: s.site,
      watchedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['watched_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  _VideoSnapshotFields get _snapshot => _VideoSnapshotFields(
    videoId: videoId,
    title: title,
    authorId: authorId,
    authorName: authorName,
    authorUsername: authorUsername,
    authorAvatarId: authorAvatarId,
    authorAvatarName: authorAvatarName,
    fileId: fileId,
    thumbnailIndex: thumbnailIndex,
    customThumbId: customThumbId,
    customThumbName: customThumbName,
    durationSeconds: durationSeconds,
    rating: rating,
    numViews: numViews,
    numLikes: numLikes,
    numComments: numComments,
    embedUrl: embedUrl,
    site: site,
  );

  Map<String, dynamic> toMap() => <String, dynamic>{
    ..._snapshot.toBaseMap(),
    'watched_at': watchedAt.millisecondsSinceEpoch,
  };

  VideoItem toVideoItem() => _snapshot.toVideoItem(timestamp: watchedAt);
}

/// 本地收藏视频条目。
class FavoriteVideoEntry {
  const FavoriteVideoEntry({
    required this.videoId,
    required this.title,
    required this.authorId,
    required this.authorName,
    required this.authorUsername,
    required this.authorAvatarId,
    required this.authorAvatarName,
    required this.fileId,
    required this.thumbnailIndex,
    required this.customThumbId,
    required this.customThumbName,
    required this.durationSeconds,
    required this.rating,
    required this.numViews,
    required this.numLikes,
    required this.numComments,
    required this.embedUrl,
    required this.site,
    required this.savedAt,
  });

  final String videoId;
  final String title;
  final String authorId;
  final String authorName;
  final String authorUsername;
  final String authorAvatarId;
  final String authorAvatarName;
  final String fileId;
  final int thumbnailIndex;
  final String customThumbId;
  final String customThumbName;
  final int? durationSeconds;
  final String rating;
  final int numViews;
  final int numLikes;
  final int numComments;
  final String embedUrl;
  final IwaraSite site;
  final DateTime savedAt;

  factory FavoriteVideoEntry.fromVideo(
    VideoItem video,
    IwaraSite site, {
    DateTime? savedAt,
  }) {
    final s = _VideoSnapshotFields.fromVideo(video, site);
    return FavoriteVideoEntry(
      videoId: s.videoId,
      title: s.title,
      authorId: s.authorId,
      authorName: s.authorName,
      authorUsername: s.authorUsername,
      authorAvatarId: s.authorAvatarId,
      authorAvatarName: s.authorAvatarName,
      fileId: s.fileId,
      thumbnailIndex: s.thumbnailIndex,
      customThumbId: s.customThumbId,
      customThumbName: s.customThumbName,
      durationSeconds: s.durationSeconds,
      rating: s.rating,
      numViews: s.numViews,
      numLikes: s.numLikes,
      numComments: s.numComments,
      embedUrl: s.embedUrl,
      site: s.site,
      savedAt: savedAt ?? DateTime.now(),
    );
  }

  factory FavoriteVideoEntry.fromMap(Map<String, dynamic> map) {
    final s = _VideoSnapshotFields.fromMap(map);
    return FavoriteVideoEntry(
      videoId: s.videoId,
      title: s.title,
      authorId: s.authorId,
      authorName: s.authorName,
      authorUsername: s.authorUsername,
      authorAvatarId: s.authorAvatarId,
      authorAvatarName: s.authorAvatarName,
      fileId: s.fileId,
      thumbnailIndex: s.thumbnailIndex,
      customThumbId: s.customThumbId,
      customThumbName: s.customThumbName,
      durationSeconds: s.durationSeconds,
      rating: s.rating,
      numViews: s.numViews,
      numLikes: s.numLikes,
      numComments: s.numComments,
      embedUrl: s.embedUrl,
      site: s.site,
      savedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['saved_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  _VideoSnapshotFields get _snapshot => _VideoSnapshotFields(
    videoId: videoId,
    title: title,
    authorId: authorId,
    authorName: authorName,
    authorUsername: authorUsername,
    authorAvatarId: authorAvatarId,
    authorAvatarName: authorAvatarName,
    fileId: fileId,
    thumbnailIndex: thumbnailIndex,
    customThumbId: customThumbId,
    customThumbName: customThumbName,
    durationSeconds: durationSeconds,
    rating: rating,
    numViews: numViews,
    numLikes: numLikes,
    numComments: numComments,
    embedUrl: embedUrl,
    site: site,
  );

  Map<String, dynamic> toMap() => <String, dynamic>{
    ..._snapshot.toBaseMap(),
    'saved_at': savedAt.millisecondsSinceEpoch,
  };

  VideoItem toVideoItem() => _snapshot.toVideoItem(timestamp: savedAt);
}

/// 本地关注的 UP 主条目。
class FollowedAuthorEntry {
  const FollowedAuthorEntry({
    required this.authorId,
    required this.name,
    required this.username,
    required this.avatarId,
    required this.avatarName,
    required this.site,
    required this.followedAt,
  });

  final String authorId;
  final String name;
  final String username;
  final String avatarId;
  final String avatarName;
  final IwaraSite site;
  final DateTime followedAt;

  String get displayName =>
      name.trim().isNotEmpty ? name.trim() : username.trim();

  IwaraUser toIwaraUser() => IwaraUser(
    id: authorId,
    name: name,
    username: username,
    avatar: avatarId.isNotEmpty && avatarName.isNotEmpty
        ? UserAvatar(id: avatarId, name: avatarName)
        : null,
  );

  factory FollowedAuthorEntry.fromUser(
    IwaraUser author,
    IwaraSite site, {
    DateTime? followedAt,
  }) {
    return FollowedAuthorEntry(
      authorId: author.id,
      name: author.name,
      username: author.username,
      avatarId: author.avatar?.id ?? '',
      avatarName: author.avatar?.name ?? '',
      site: site,
      followedAt: followedAt ?? DateTime.now(),
    );
  }

  factory FollowedAuthorEntry.fromMap(Map<String, dynamic> map) {
    final siteRaw = map['site']?.toString() ?? '';
    final parsedSite = IwaraSite.values.firstWhere(
      (s) => s.storageKey == siteRaw,
      orElse: () => IwaraSite.main,
    );
    return FollowedAuthorEntry(
      authorId: map['author_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      username: map['username']?.toString() ?? '',
      avatarId: map['avatar_id']?.toString() ?? '',
      avatarName: map['avatar_name']?.toString() ?? '',
      site: parsedSite,
      followedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['followed_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'author_id': authorId,
    'name': name,
    'username': username,
    'avatar_id': avatarId,
    'avatar_name': avatarName,
    'site': site.storageKey,
    'followed_at': followedAt.millisecondsSinceEpoch,
  };
}
