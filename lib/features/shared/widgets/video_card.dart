import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:provider/provider.dart';

class VideoCard extends StatelessWidget {
  const VideoCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onAuthorTap,
    this.onLongPress,
    this.onMorePressed,
    this.highlightBadge,
  });

  final VideoItem video;
  final String? highlightBadge;
  final VoidCallback onTap;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMorePressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = context.read<IwaraApiClient?>();
    final mediaHeaders =
        apiClient?.cachedMediaHeaders() ?? const <String, String>{};
    final thumbUrl = video.thumbnailUrl;
    final popular = video.numLikes >= 500;
    final hasComments = video.numComments > 0;
    final muted = theme.colorScheme.onSurfaceVariant;
    final duration = video.formattedDuration;
    final dateText = FormatUtils.formatTimelineDate(video.createdAt);

    return SakuraGlassCard(
      borderRadius: 10,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 10,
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
                        child: Center(
                          child: Icon(
                            Icons.movie_outlined,
                            size: 28,
                            color: muted,
                          ),
                        ),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 28,
                            color: muted,
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: Center(
                        child: Icon(
                          Icons.play_circle_outline,
                          size: 32,
                          color: muted,
                        ),
                      ),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.52, 1],
                        colors: [Colors.transparent, Color(0xB8000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    left: 5,
                    right: 5,
                    child: Row(
                      children: [
                        if (video.isEcchi)
                          _OverlayBadge(
                            text: 'R18',
                            color: theme.colorScheme.primary,
                          ),
                        if (video.isExternalVideo) ...[
                          if (video.isEcchi) const SizedBox(width: 3),
                          const _OverlayBadge(
                            text: '外链',
                            color: Color(0xCC276EAB),
                          ),
                        ],
                        if (highlightBadge != null)
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: _OverlayBadge(
                                text: highlightBadge!,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          )
                        else if (dateText.isNotEmpty)
                          Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerRight,
                              fit: BoxFit.scaleDown,
                              child: _OverlayBadge(
                                text: dateText,
                                color: const Color(0x78000000),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 7,
                    right: 7,
                    bottom: 5,
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.play_circle_outline_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(FormatUtils.formatCount(video.numViews)),
                                  const SizedBox(width: 9),
                                  Icon(
                                    hasComments
                                        ? Icons.chat_bubble_outline_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    FormatUtils.formatCount(
                                      hasComments
                                          ? video.numComments
                                          : video.numLikes,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (duration != null) ...[
                            const SizedBox(width: 4),
                            Text(duration),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(7, 5, 2, 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Text(
                          video.displayTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.24,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _buildAuthorSection(theme, muted, popular),
                        ),
                        if (onMorePressed != null)
                          IconButton(
                            tooltip: '更多操作',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 24,
                              height: 22,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: onMorePressed,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              color: muted,
                              size: 15.5,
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

  Widget _buildAuthorSection(ThemeData theme, Color muted, bool popular) {
    final canTapAuthor =
        onAuthorTap != null && (video.user?.id.trim().isNotEmpty ?? false);
    final authorRow = Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 62),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
              decoration: BoxDecoration(
                color: popular ? const Color(0x27FF916C) : null,
                border: popular
                    ? null
                    : Border.all(color: muted.withValues(alpha: 0.65)),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                popular ? '${FormatUtils.formatCount(video.numLikes)}赞' : 'UP',
                style: TextStyle(
                  fontSize: popular ? 9.5 : 8,
                  height: 1.1,
                  color: popular
                      ? (theme.brightness == Brightness.dark
                            ? const Color(0xFFFFB6A0)
                            : const Color(0xFFC8543B))
                      : muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            video.user?.displayName ?? '未知作者',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: muted, fontSize: 11, height: 1.15),
          ),
        ),
      ],
    );

    if (!canTapAuthor) return authorRow;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onAuthorTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
        child: authorRow,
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
