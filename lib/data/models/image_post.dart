import 'dart:math' as math;
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/video.dart';

class ImagePostItem {
  const ImagePostItem({
    required this.id,
    this.slug,
    this.title,
    this.body,
    this.status,
    this.rating,
    this.numImages = 0,
    this.numLikes = 0,
    this.numViews = 0,
    this.numComments = 0,
    this.liked = false,
    this.thumbnail,
    this.files = const [],
    this.user,
    this.tags = const [],
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String? slug, title, body, status, rating;
  final int numImages, numLikes, numViews, numComments;
  final bool liked;
  final MediaFile? thumbnail;
  final List<MediaFile> files;
  final IwaraUser? user;
  final List<TagItem> tags;
  final DateTime? createdAt, updatedAt;

  factory ImagePostItem.fromJson(Map<String, dynamic> json) {
    int count(String key) => int.tryParse('${json[key]}') ?? 0;
    Iterable<Map<String, dynamic>> objects(dynamic value) =>
        value is List ? value.whereType<Map<String, dynamic>>() : const [];
    final thumb = json['thumbnail'], author = json['user'];
    return ImagePostItem(
      id: json['id']?.toString() ?? '',
      slug: json['slug']?.toString(),
      title: json['title']?.toString(),
      body: json['body']?.toString(),
      status: json['status']?.toString(),
      rating: json['rating']?.toString(),
      numImages: count('numImages'),
      numLikes: count('numLikes'),
      numViews: count('numViews'),
      numComments: count('numComments'),
      liked: const {'true', '1'}.contains('${json['liked']}'.toLowerCase()),
      thumbnail:
          thumb is Map<String, dynamic> &&
              (thumb['id']?.toString() ?? '').isNotEmpty
          ? MediaFile.fromJson(thumb)
          : null,
      files: objects(
        json['files'],
      ).map(MediaFile.fromJson).where((f) => f.id.isNotEmpty).toList(),
      user: author is Map<String, dynamic> ? IwaraUser.fromJson(author) : null,
      tags: objects(
        json['tags'],
      ).map(TagItem.fromJson).where((t) => t.id.isNotEmpty).toList(),
      createdAt: DateTime.tryParse('${json['createdAt']}'),
      updatedAt: DateTime.tryParse('${json['updatedAt']}'),
    );
  }

  static String buildMediaImageUrl(
    MediaFile file, {
    String variant = 'thumbnail',
  }) {
    var name = file.name.trim().isEmpty ? file.id : file.name.trim();
    if (!RegExp(r'[.][a-zA-Z0-9]+$').hasMatch(name)) {
      final mime = file.mime.toLowerCase().split(';').first;
      final ext = switch (mime) {
        'image/jpeg' => 'jpg',
        _ when RegExp(r'^image/[a-z0-9]+$').hasMatch(mime) => mime.substring(6),
        _ => 'jpg',
      };
      name = '$name.$ext';
    }
    return '${IwaraConstants.imageBaseUrl}/image/$variant/${Uri.encodeComponent(file.id)}/${Uri.encodeComponent(name)}';
  }

  String get thumbnailUrl {
    final file = thumbnail ?? files.firstOrNull;
    return file == null ? '' : buildMediaImageUrl(file);
  }

  List<String> get largeImageUrls =>
      files.map((f) => buildMediaImageUrl(f, variant: 'large')).toList();
  List<String> get originalImageUrls =>
      files.map((f) => buildMediaImageUrl(f, variant: 'original')).toList();
  int get effectiveImageCount => math.max(numImages, files.length);
  String get displayTitle =>
      (title ?? '').trim().isEmpty ? '无标题图片 ($id)' : title!.trim();
  bool get isEcchi => rating?.toLowerCase() == 'ecchi';
}
