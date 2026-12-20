import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/features/images/image_detail_page.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/player/video_detail_page.dart';
import 'package:iwara_flow/features/rankings/rankings_controller.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/image_post_card.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_page_route.dart';
import 'package:iwara_flow/features/shared/widgets/video_actions_sheet.dart';
import 'package:iwara_flow/features/shared/widgets/video_list_tile_card.dart';
import 'package:provider/provider.dart';

/// 排行榜页面：支持日榜 / 周榜 / 月榜 / 年榜 / 总榜 × 综合热度 / 播放量 / 高赞榜。
class RankingsPage extends StatefulWidget {
  const RankingsPage({
    super.key,
    required this.isActive,
    required this.onJumpToSearchTag,
    required this.onJumpToSettings,
    this.onOpenDrawer,
  });

  final bool isActive;
  final void Function(String tagId) onJumpToSearchTag;
  final VoidCallback onJumpToSettings;
  final VoidCallback? onOpenDrawer;

  @override
  State<RankingsPage> createState() => _RankingsPageState();
}

class _RankingsPageState extends State<RankingsPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<RankingsController>().ensureLoaded();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant RankingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<RankingsController>().ensureLoaded();
        }
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (maxScroll - current < 420) {
      context.read<RankingsController>().loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openBrowserVerify() async {
    final verified = await Navigator.of(context).push<bool>(
      SakuraPageRoute<bool>(builder: (_) => const BrowserVerifyPage()),
    );
    if (verified == true && mounted) {
      await context.read<RankingsController>().loadInitial();
    }
  }

  void _openDetail(VideoItem video, IwaraSite site, {int initialTabIndex = 0}) {
    Navigator.of(context).push(
      SakuraPageRoute<void>(
        builder: (_) => VideoDetailPage(
          video: video,
          site: site,
          initialTabIndex: initialTabIndex,
          onTagSelected: (tagId) {
            Navigator.of(context).pop();
            widget.onJumpToSearchTag(tagId);
          },
        ),
      ),
    );
  }

  void _openImageDetail(ImagePostItem post, IwaraSite site) {
    Navigator.of(context).push(
      SakuraPageRoute<void>(
        builder: (_) => ImageDetailPage(
          post: post,
          site: site,
          onTagSelected: widget.onJumpToSearchTag,
          onJumpToSettings: widget.onJumpToSettings,
        ),
      ),
    );
  }

  void _openAuthor(IwaraUser author, IwaraSite site) {
    if (author.id.trim().isEmpty) return;
    pushAuthorVideosPage(
      context,
      author: author,
      site: site,
      onTagSelected: widget.onJumpToSearchTag,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RankingsController>();
    final theme = Theme.of(context);

    return SakuraPage(
      header: <({double height, Widget child})>[
        (
          height: 48.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                Tooltip(
                  message: '打开侧边栏',
                  excludeFromSemantics: true,
                  child: Semantics(
                    button: true,
                    label: '打开侧边栏',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap:
                          widget.onOpenDrawer ??
                          () => Scaffold.maybeOf(context)?.openDrawer(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.menu_rounded,
                              size: 20,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '排行榜',
                              style: TextStyle(
                                fontSize: 19.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      controller.period.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SegmentedButton<IwaraSite>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const <ButtonSegment<IwaraSite>>[
                    ButtonSegment<IwaraSite>(
                      value: IwaraSite.main,
                      label: Text('主站'),
                    ),
                    ButtonSegment<IwaraSite>(
                      value: IwaraSite.ai,
                      label: Text('AI'),
                    ),
                  ],
                  selected: <IwaraSite>{controller.site},
                  onSelectionChanged: (sel) => controller.setSite(sel.first),
                ),
              ],
            ),
          ),
        ),
        (
          height: 40.0,
          child: Row(
            children: <Widget>[
              Expanded(
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  itemCount: RankingPeriod.values.length,
                  itemBuilder: (context, index) {
                    final period = RankingPeriod.values[index];
                    final selected = period == controller.period;
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => controller.setPeriod(period),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              period.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: selected ? 24 : 0,
                              height: 3,
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.colorScheme.primary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                width: 0.8,
                height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: theme.colorScheme.outline.withValues(alpha: 0.55),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _MetricPill(
                  label: controller.mediaType.label,
                  selected: true,
                  horizontalPadding: 8,
                  trailingPadding: 0,
                  icon: controller.mediaType == MediaContentType.videos
                      ? Icons.movie_outlined
                      : Icons.photo_library_outlined,
                  trailingIcon: Icons.swap_horiz_rounded,
                  onTap: () => controller.setMediaType(
                    controller.mediaType == MediaContentType.videos
                        ? MediaContentType.images
                        : MediaContentType.videos,
                  ),
                ),
              ),
            ],
          ),
        ),
        (
          height: 40.0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: RankingSort.values
                        .map(
                          (metric) => _MetricPill(
                            label: metric.labelFor(controller.mediaType),
                            selected: controller.sort == metric,
                            onTap: () => controller.setSort(metric),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
                Container(
                  width: 0.8,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: theme.colorScheme.outline.withValues(alpha: 0.55),
                ),
                PopupMenuButton<ContentRating>(
                  key: const ValueKey<String>('rankings_rating_menu'),
                  tooltip: '内容分级筛选',
                  initialValue: controller.rating,
                  onSelected: controller.setRating,
                  itemBuilder: (_) => ContentRating.values
                      .map(
                        (r) => PopupMenuItem<ContentRating>(
                          value: r,
                          child: Row(
                            children: <Widget>[
                              if (r == controller.rating)
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                )
                              else
                                const SizedBox(width: 16),
                              const SizedBox(width: 8),
                              Text(r.label),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: controller.rating != ContentRating.all
                          ? theme.colorScheme.primary.withValues(alpha: 0.14)
                          : theme.colorScheme.onSurface.withValues(
                              alpha: 0.055,
                            ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '分级: ${controller.rating.label}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: controller.rating != ContentRating.all
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: controller.rating != ContentRating.all
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 16,
                          color: controller.rating != ContentRating.all
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      body: (insets) => _buildBody(context, controller, insets),
    );
  }

  Widget _buildBody(
    BuildContext context,
    RankingsController controller,
    EdgeInsets insets,
  ) {
    final isImages = controller.mediaType == MediaContentType.images;
    final itemCount = isImages
        ? controller.imageItems.length
        : controller.items.length;

    if (controller.isLoading && itemCount == 0) {
      return Padding(
        padding: insets,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (controller.errorMessage != null && itemCount == 0) {
      return ListView(
        padding: insets,
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          const SizedBox(height: 36),
          CloudflareRecoveryCard(
            isCloudflare: controller.isCloudflareError,
            message: controller.errorMessage!,
            onRetry: controller.loadInitial,
            onOpenBrowserVerify: _openBrowserVerify,
            onOpenSettings: widget.onJumpToSettings,
          ),
        ],
      );
    }

    if (itemCount == 0) {
      return ListView(
        padding: insets,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(child: Text(isImages ? '当前榜单暂无可显示的图片' : '当前榜单暂无可显示的视频')),
        ],
      );
    }

    return RefreshIndicator(
      edgeOffset: insets.top,
      onRefresh: controller.loadInitial,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: insets + const EdgeInsets.only(top: 4, bottom: 18),
        itemCount: itemCount + (controller.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == itemCount) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (isImages) {
            final post = controller.imageItems[index];
            final canOpenAuthor =
                post.user != null && post.user!.id.trim().isNotEmpty;
            return ImageListTileCard(
              post: post,
              rank: index + 1,
              showDivider: index < itemCount - 1,
              onTap: () => _openImageDetail(post, controller.site),
              onAuthorTap: canOpenAuthor
                  ? () => _openAuthor(post.user!, controller.site)
                  : null,
            );
          }
          final video = controller.items[index];
          final canOpenAuthor =
              video.user != null && video.user!.id.trim().isNotEmpty;
          return VideoListTileCard(
            video: video,
            rank: index + 1,
            showDivider: index < itemCount - 1,
            onTap: () => _openDetail(video, controller.site),
            onAuthorTap: canOpenAuthor
                ? () => _openAuthor(video.user!, controller.site)
                : null,
            onMorePressed: () => showVideoActionsSheet(
              context,
              video,
              controller.site,
              onComments: () =>
                  _openDetail(video, controller.site, initialTabIndex: 1),
              onViewAuthor: canOpenAuthor
                  ? () => _openAuthor(video.user!, controller.site)
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.trailingIcon,
    this.horizontalPadding = 11,
    this.trailingPadding = 8,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final IconData? trailingIcon;
  final double horizontalPadding;
  final double trailingPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: EdgeInsets.only(right: trailingPadding),
      child: Material(
        color: selected
            ? theme.colorScheme.primary.withValues(alpha: 0.15)
            : theme.colorScheme.onSurface.withValues(alpha: 0.055),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 13.5, color: fg),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    height: 1.1,
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 2),
                  Icon(trailingIcon, size: 13, color: fg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
