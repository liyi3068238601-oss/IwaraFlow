import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/video_source.dart';

void main() {
  group('VideoItem & VideoSource models', () {
    test('parses VideoItem and generates file thumbnail and duration', () {
      final video = VideoItem.fromJson(<String, dynamic>{
        'id': 'v123',
        'title': 'Miku Dance',
        'rating': 'ecchi',
        'thumbnail': 3,
        'numViews': 15200,
        'numLikes': 820,
        'file': <String, dynamic>{
          'id': 'file-uuid-1',
          'type': 'video',
          'path': '/file/file-uuid-1',
          'name': 'video.mp4',
          'mime': 'video/mp4',
          'duration': 185,
          'animatedPreview': true,
        },
        'user': <String, dynamic>{
          'id': 'u1',
          'name': 'Creator A',
          'username': 'creator_a',
          'avatar': <String, dynamic>{
            'id': 'av-1',
            'name': 'avatar_hash',
          },
        },
        'tags': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'mmd', 'type': 'general', 'sensitive': false},
          <String, dynamic>{'id': 'dance', 'type': 'general', 'sensitive': false},
        ],
      });

      expect(video.isEcchi, isTrue);
      expect(video.formattedDuration, '03:05');
      expect(
        video.thumbnailUrl,
        '${IwaraConstants.imageBaseUrl}/image/thumbnail/file-uuid-1/thumbnail-03.jpg',
      );
      expect(
        video.animatedPreviewUrl,
        '${IwaraConstants.imageBaseUrl}/image/original/file-uuid-1/preview.webp',
      );
      expect(
        video.user?.avatarUrl,
        '${IwaraConstants.imageBaseUrl}/image/avatar/av-1/avatar_hash.jpg',
      );
      expect(video.tags.map((t) => t.id), <String>['mmd', 'dance']);
    });

    test('prefers customThumbnail over file thumbnail', () {
      final video = VideoItem.fromJson(<String, dynamic>{
        'id': 'v2',
        'customThumbnail': <String, dynamic>{
          'id': 'ct-1',
          'type': 'image',
          'path': '/ct',
          'name': 'cover.png',
          'mime': 'image/png',
        },
        'file': <String, dynamic>{
          'id': 'file-uuid-2',
          'type': 'video',
          'path': '/file',
          'name': 'v.mp4',
          'mime': 'video/mp4',
          'duration': 3665,
        },
      });

      expect(
        video.thumbnailUrl,
        '${IwaraConstants.imageBaseUrl}/image/thumbnail/ct-1/cover.png',
      );
      expect(video.formattedDuration, '01:01:05');
    });

    test('extracts YouTube embed thumbnail URL', () {
      final video = VideoItem.fromJson(<String, dynamic>{
        'id': 'v3',
        'embedUrl': 'https://youtu.be/dQw4w9WgXcQ?si=123',
      });

      expect(video.isExternalVideo, isTrue);
      expect(
        video.thumbnailUrl,
        '${IwaraConstants.imageBaseUrl}/image/embed/thumbnail/youtube/dQw4w9WgXcQ',
      );
      expect(video.animatedPreviewUrl, isNull);
    });

    test('parses VideoSource URLs and sorts by quality priority', () {
      final raw = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': '1',
          'name': 'preview',
          'src': <String, dynamic>{'view': '//cdn/p.mp4', 'download': '//cdn/p.mp4'},
        },
        <String, dynamic>{
          'id': '2',
          'name': '360',
          'src': <String, dynamic>{'view': '//cdn/360.mp4', 'download': '//cdn/360.mp4'},
        },
        <String, dynamic>{
          'id': '3',
          'name': 'Source',
          'src': <String, dynamic>{'view': '//cdn/src.mp4', 'download': '//cdn/src.mp4'},
        },
        <String, dynamic>{
          'id': '4',
          'name': '540',
          'src': <String, dynamic>{'view': '//cdn/540.mp4', 'download': '//cdn/540.mp4'},
        },
        <String, dynamic>{
          'id': '5',
          'name': '720',
          'src': <String, dynamic>{'view': '//cdn/720.mp4', 'download': '//cdn/720.mp4'},
        },
      ];

      final sources = sortSourcesByQuality(
        raw.map(VideoSource.fromJson).toList(),
      );

      expect(
        sources.map((s) => s.name).toList(),
        <String>['Source', '720', '540', '360', 'preview'],
      );
      expect(sources.first.viewUrl, 'https://cdn/src.mp4');
    });
  });
}
