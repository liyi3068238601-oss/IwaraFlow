import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:provider/provider.dart';

/// 仿 Bilibili 搜索/推荐样式的横排视频列表卡片（左图右文 + 关键词高亮 + 发布日期 + UP 标识）。
class VideoListTileCard extends StatelessWidget {
  const VideoListTileCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onAuthorTap,
    this.rank,
    this.highlightQuery = '',
    this.onMorePressed,
    this.onLongPress,
    this.showDivider = true,
  });

  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback? onAuthorTap;
  final int? rank;
  final String highlightQuery;
  final VoidCallback? onMorePressed;
  final VoidCallback? onLongPress;
  final bool showDivider;

  IwaraApiClient? _tryReadApiClient(BuildContext context) {
    try {
      return context.read<IwaraApiClient?>();
    } catch (_) {
      return null;
    }
  }

  TagDictionaryService? _tryWatchTagDictionary(BuildContext context) {
    try {
      return context.watch<TagDictionaryService?>();
    } catch (_) {
      return null;
    }
  }

  List<String> _buildNotableTagLabels(TagDictionaryService? dict) {
    if (video.tags.isEmpty) return const <String>[];
    const priorityIds = <String>{
      '60fps',
      '4k',
      'hdr',
      'original',
      'raytracing',
      'mikumikudance',
    };
    final prioritized = <String>[];
    final fallback = <String>[];
    for (final tag in video.tags) {
      final raw = tag.id.trim();
      if (raw.isEmpty) continue;
      final translated = dict?.translate(raw) ?? raw;
      final label = translated != raw ? translated : raw;
      if (priorityIds.contains(raw.toLowerCase())) {
        prioritized.add(label);
      } else {
        fallback.add(label);
      }
    }
    return <String>[
      ...prioritized,
      ...fallback,
    ].take(2).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiClient = _tryReadApiClient(context);
    final dict = _tryWatchTagDictionary(context);
    final mediaHeaders =
        apiClient?.cachedMediaHeaders() ?? const <String, String>{};
    final thumbUrl = video.thumbnailUrl;
    final duration = video.formattedDuration;
    final dateText = FormatUtils.formatTimelineDate(video.createdAt);
    final tagLabels = _buildNotableTagLabels(dict);

    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width * 0.36).clamp(
                      92.0,
                      146.0,
                    ),
                    height: 88,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          if (thumbUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: thumbUrl,
                              httpHeaders: mediaHeaders,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => Container(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                child: Center(
                                  child: Icon(
                                    Icons.movie_outlined,
                                    size: 24,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              errorWidget: (_, _, _) => Container(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                child: Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 24,
                                    color: theme.colorScheme.onSurfaceVariant,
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
                                  size: 28,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (rank != null)
                            Positioned(
                              top: 0,
                              left: 0,
                              child: _RankRibbonBadge(rank: rank!),
                            ),
                          if (video.isEcchi || video.isExternalVideo)
                            Positioned(
                              top: 5,
                              left: rank == null ? 5 : null,
                              right: rank == null ? null : 5,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (video.isEcchi)
                                    _MiniThumbBadge(
                                      text: 'R18',
                                      color: theme.colorScheme.primary,
                                    ),
                                  if (video.isExternalVideo) ...<Widget>[
                                    if (video.isEcchi) const SizedBox(width: 4),
                                    const _MiniThumbBadge(
                                      text: '外链',
                                      color: Color(0xFF0284C7),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          if (duration != null)
                            Positioned(
                              right: 5,
                              bottom: 5,
                              child: _MiniThumbBadge(
                                text: duration,
                                color: const Color(0xC2000000),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 88),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          _HighlightedTitle(
                            title: video.displayTitle,
                            query: highlightQuery,
                            baseStyle: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.28,
                            ),
                            highlightColor: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 4),
                          if (tagLabels.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                spacing: 6,
                                children: tagLabels
                                    .map(
                                      (label) => Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.primary
                                                .withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: theme
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              height: 1.15,
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                              ),
                            ),
                          Builder(
                            builder: (context) {
                              final canTapAuthor =
                                  onAuthorTap != null &&
                                  (video.user?.id.trim().isNotEmpty ?? false);
                              final authorRow = Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3.5,
                                      vertical: 0.5,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.6),
                                        width: 0.9,
                                      ),
                                      borderRadius: BorderRadius.circular(3.5),
                                    ),
                                    child: Text(
                                      'UP',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      video.user?.displayName ?? '未知作者',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              );
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: canTapAuthor
                                    ? InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: onAuthorTap,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 1,
                                            horizontal: 2,
                                          ),
                                          child: authorRow,
                                        ),
                                      )
                                    : authorRow,
                              );
                            },
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      flex: 2,
                                      child: FittedBox(
                                        alignment: Alignment.centerLeft,
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.play_circle_outline_rounded,
                                              size: 13.5,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              FormatUtils.formatCount(
                                                video.numViews,
                                              ),
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (video.numComments >
                                                0) ...<Widget>[
                                              Icon(
                                                Icons
                                                    .chat_bubble_outline_rounded,
                                                size: 12,
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                FormatUtils.formatCount(
                                                  video.numComments,
                                                ),
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ] else ...<Widget>[
                                              Icon(
                                                Icons.favorite_border_rounded,
                                                size: 12.5,
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 2.5),
                                              Text(
                                                FormatUtils.formatCount(
                                                  video.numLikes,
                                                ),
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (dateText.isNotEmpty) ...<Widget>[
                                      Flexible(
                                        child: Text(
                                          ' · $dateText',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (onMorePressed != null)
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: onMorePressed,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: Icon(
                                      Icons.more_vert_rounded,
                                      size: 16,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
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
          ),
          if (showDivider)
            Divider(
              height: 1,
              thickness: 0.6,
              indent: 12,
              endIndent: 12,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
            ),
        ],
      ),
    );
  }
}

class _HighlightedTitle extends StatelessWidget {
  const _HighlightedTitle({
    required this.title,
    required this.query,
    required this.baseStyle,
    required this.highlightColor,
  });

  final String title;
  final String query;
  final TextStyle? baseStyle;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final terms = query
        .trim()
        .split(RegExp(r'\s+'))
        .map((t) => t.replaceAll('"', '').trim())
        .where((t) => t.isNotEmpty && !t.startsWith('{') && !t.startsWith('-'))
        .toSet()
        .toList(growable: false);

    if (terms.isEmpty) {
      return Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final pattern = RegExp(
      terms.map(RegExp.escape).join('|'),
      caseSensitive: false,
    );
    final matches = pattern.allMatches(title).toList(growable: false);
    if (matches.isEmpty) {
      return Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: title.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: title.substring(match.start, match.end),
          style: baseStyle?.copyWith(color: highlightColor),
        ),
      );
      cursor = match.end;
    }
    if (cursor < title.length) {
      spans.add(TextSpan(text: title.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _MiniThumbBadge extends StatelessWidget {
  const _MiniThumbBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          height: 1.15,
        ),
      ),
    );
  }
}

class _RankRibbonBadge extends StatelessWidget {
  const _RankRibbonBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final Gradient? gradient;
    final Color? solidColor;
    switch (rank) {
      case 1:
        gradient = const LinearGradient(
          colors: <Color>[Color(0xFFFFB800), Color(0xFFF97316)],
        );
        solidColor = null;
      case 2:
        gradient = const LinearGradient(
          colors: <Color>[Color(0xFF94A3B8), Color(0xFF64748B)],
        );
        solidColor = null;
      case 3:
        gradient = const LinearGradient(
          colors: <Color>[Color(0xFFE08A5E), Color(0xFFB45309)],
        );
        solidColor = null;
      default:
        gradient = null;
        solidColor = const Color(0xCC1C1322);
    }

    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        gradient: gradient,
        color: solidColor,
        borderRadius: const BorderRadius.only(bottomRight: Radius.circular(8)),
      ),
      child: Text(
        '$rank',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
    );
  }
}
