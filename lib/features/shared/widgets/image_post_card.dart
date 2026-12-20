import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:provider/provider.dart';

Map<String, String> _tryMediaHeaders(BuildContext context) {
  try {
    return context.read<IwaraApiClient?>()?.cachedMediaHeaders() ??
        const <String, String>{};
  } catch (_) {
    return const <String, String>{};
  }
}

TagDictionaryService? _tryWatchDict(BuildContext context) {
  try {
    return context.watch<TagDictionaryService?>();
  } catch (_) {
    return null;
  }
}

/// 发现页 / 图库页共用的双列或三列图片卡片。
class ImagePostCard extends StatelessWidget {
  const ImagePostCard({
    super.key,
    required this.post,
    required this.onTap,
    this.onAuthorTap,
    this.highlightBadge,
  });

  final ImagePostItem post;
  final VoidCallback onTap;
  final VoidCallback? onAuthorTap;
  final String? highlightBadge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaHeaders = _tryMediaHeaders(context);
    final thumbUrl = post.thumbnailUrl;
    final muted = theme.colorScheme.onSurfaceVariant;
    final dateText = FormatUtils.formatTimelineDate(post.createdAt);
    final popular = post.numLikes >= 200;

    return SakuraGlassCard(
      borderRadius: 10,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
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
                            Icons.photo_outlined,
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
                          Icons.photo_outlined,
                          size: 30,
                          color: muted,
                        ),
                      ),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: <double>[0.55, 1.0],
                        colors: <Color>[Colors.transparent, Color(0xB8000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    left: 5,
                    right: 5,
                    child: Row(
                      children: <Widget>[
                        if (highlightBadge != null &&
                            highlightBadge!.isNotEmpty) ...<Widget>[
                          _ImageBadge(
                            text: highlightBadge!,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 3),
                        ],
                        if (post.isEcchi)
                          _ImageBadge(
                            text: 'R18',
                            color: theme.colorScheme.primary,
                          ),
                        const Spacer(),
                        if (post.effectiveImageCount > 1)
                          _ImageBadge(
                            text: '${post.effectiveImageCount} 图',
                            color: const Color(0xB3000000),
                          )
                        else if (dateText.isNotEmpty)
                          _ImageBadge(
                            text: dateText,
                            color: const Color(0x78000000),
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
                        children: <Widget>[
                          Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.remove_red_eye_outlined,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(FormatUtils.formatCount(post.numViews)),
                                  const SizedBox(width: 9),
                                  Icon(
                                    post.numComments > 0
                                        ? Icons.chat_bubble_outline_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    FormatUtils.formatCount(
                                      post.numComments > 0
                                          ? post.numComments
                                          : post.numLikes,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (post.effectiveImageCount > 1 &&
                              dateText.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 4),
                            Text(dateText, style: const TextStyle(fontSize: 9.5)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(7, 6, 7, 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    post.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.24,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _buildAuthor(theme, muted, popular),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthor(ThemeData theme, Color muted, bool popular) {
    final canTap =
        onAuthorTap != null && (post.user?.id.trim().isNotEmpty ?? false);
    final row = Row(
      children: <Widget>[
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
                popular ? '${FormatUtils.formatCount(post.numLikes)}赞' : 'UP',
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
            post.user?.displayName ?? '未知作者',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: muted, fontSize: 11, height: 1.15),
          ),
        ),
      ],
    );
    if (!canTap) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onAuthorTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
        child: row,
      ),
    );
  }
}

/// 搜索 / 排行榜 / 作者主页共用的横排图片列表卡片。
class ImageListTileCard extends StatelessWidget {
  const ImageListTileCard({
    super.key,
    required this.post,
    required this.onTap,
    this.onAuthorTap,
    this.rank,
    this.highlightQuery = '',
    this.showDivider = true,
  });

  final ImagePostItem post;
  final VoidCallback onTap;
  final VoidCallback? onAuthorTap;
  final int? rank;
  final String highlightQuery;
  final bool showDivider;

  List<String> _buildNotableTagLabels(TagDictionaryService? dict) {
    if (post.tags.isEmpty) return const <String>[];
    return post.tags
        .map((t) {
          final raw = t.id.trim();
          if (raw.isEmpty) return '';
          final zh = dict?.translate(raw) ?? raw;
          return zh != raw ? zh : raw;
        })
        .where((s) => s.isNotEmpty)
        .take(2)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediaHeaders = _tryMediaHeaders(context);
    final dict = _tryWatchDict(context);
    final thumbUrl = post.thumbnailUrl;
    final dateText = FormatUtils.formatTimelineDate(post.createdAt);
    final tagLabels = _buildNotableTagLabels(dict);
    final canTapAuthor =
        onAuthorTap != null && (post.user?.id.trim().isNotEmpty ?? false);

    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: (MediaQuery.sizeOf(context).width * 0.34).clamp(
                      92.0,
                      140.0,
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
                                    Icons.photo_outlined,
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
                                  Icons.photo_outlined,
                                  size: 26,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (rank != null)
                            Positioned(
                              top: 0,
                              left: 0,
                              child: _RankBadge(rank: rank!),
                            ),
                          if (post.isEcchi)
                            Positioned(
                              top: 5,
                              left: rank == null ? 5 : null,
                              right: rank == null ? null : 5,
                              child: _ImageBadge(
                                text: 'R18',
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          if (post.effectiveImageCount > 1)
                            Positioned(
                              right: 5,
                              bottom: 5,
                              child: _ImageBadge(
                                text: '${post.effectiveImageCount} 图',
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
                          _HighlightedImageTitle(
                            title: post.displayTitle,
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
                          Align(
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
                                      child: _UpRow(
                                        name:
                                            post.user?.displayName ?? '未知作者',
                                      ),
                                    ),
                                  )
                                : _UpRow(
                                    name: post.user?.displayName ?? '未知作者',
                                  ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.remove_red_eye_outlined,
                                size: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                FormatUtils.formatCount(post.numViews),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                post.numComments > 0
                                    ? Icons.chat_bubble_outline_rounded
                                    : Icons.favorite_border_rounded,
                                size: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                FormatUtils.formatCount(
                                  post.numComments > 0
                                      ? post.numComments
                                      : post.numLikes,
                                ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (dateText.isNotEmpty)
                                Expanded(
                                  child: Text(
                                    ' · $dateText',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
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

class _UpRow extends StatelessWidget {
  const _UpRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
          decoration: BoxDecoration(
            border: Border.all(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              width: 0.9,
            ),
            borderRadius: BorderRadius.circular(3.5),
          ),
          child: Text(
            'UP',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _HighlightedImageTitle extends StatelessWidget {
  const _HighlightedImageTitle({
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
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: title.substring(cursor, m.start)));
      }
      spans.add(
        TextSpan(
          text: title.substring(m.start, m.end),
          style: baseStyle?.copyWith(color: highlightColor),
        ),
      );
      cursor = m.end;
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

class _ImageBadge extends StatelessWidget {
  const _ImageBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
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

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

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
