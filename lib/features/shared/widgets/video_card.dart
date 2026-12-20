import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:provider/provider.dart';

class VideoCard extends StatelessWidget {
  const VideoCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onLongPress,
  });

  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = context.read<IwaraApiClient?>();
    final mediaHeaders = apiClient?.cachedMediaHeaders() ?? const <String, String>{};
    final thumbUrl = video.thumbnailUrl;
    final avatarUrl = video.user?.avatarUrl ?? '';
    final duration = video.formattedDuration;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (thumbUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: thumbUrl,
                      httpHeaders: mediaHeaders,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Center(
                          child: Icon(Icons.movie_outlined, size: 28, color: Colors.white24),
                        ),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Center(
                          child: Icon(Icons.broken_image_outlined, size: 28, color: Colors.white30),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Center(
                        child: Icon(Icons.play_circle_outline, size: 32, color: Colors.white30),
                      ),
                    ),
                  if (video.isEcchi || video.isExternalVideo)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Row(
                        children: <Widget>[
                          if (video.isEcchi)
                            _OverlayBadge(
                              text: 'R18',
                              color: theme.colorScheme.primary,
                            ),
                          if (video.isExternalVideo) ...<Widget>[
                            if (video.isEcchi) const SizedBox(width: 4),
                            const _OverlayBadge(
                              text: '外链',
                              color: Color(0xFF0284C7),
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (duration != null)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: _OverlayBadge(
                        text: duration,
                        color: const Color(0xBB000000),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      video.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        _UserAvatarThumb(
                          avatarUrl: avatarUrl,
                          headers: mediaHeaders,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            video.user?.displayName ?? '未知作者',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        Text(
                          FormatUtils.formatCount(video.numViews),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.favorite_rounded,
                          size: 12,
                          color: theme.colorScheme.primary.withValues(alpha: 0.85),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          FormatUtils.formatCount(video.numLikes),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayBadge extends StatelessWidget {
  const _OverlayBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _UserAvatarThumb extends StatelessWidget {
  const _UserAvatarThumb({
    required this.avatarUrl,
    required this.headers,
  });

  final String avatarUrl;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) {
    if (avatarUrl.isEmpty) {
      return const CircleAvatar(
        radius: 9,
        child: Icon(Icons.person, size: 11),
      );
    }
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: avatarUrl,
        httpHeaders: headers,
        width: 18,
        height: 18,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => const CircleAvatar(
          radius: 9,
          child: Icon(Icons.person, size: 11),
        ),
      ),
    );
  }
}
