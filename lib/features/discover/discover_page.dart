import 'package:iwara_flow/features/auth/login_page.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/images/image_detail_page.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/player/video_detail_page.dart';
import 'package:iwara_flow/features/search/widgets/blocklist_sheet.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/bilibili_filter_panel.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/image_post_card.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_page_route.dart';
import 'package:iwara_flow/features/shared/widgets/video_actions_sheet.dart';
import 'package:iwara_flow/features/shared/widgets/video_card.dart';
import 'package:provider/provider.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    super.key,
    required this.onJumpToSearch,
    required this.onJumpToSearchTag,
    required this.onJumpToSettings,
    this.onOpenDrawer,
  });

  final VoidCallback onJumpToSearch;
  final void Function(String tagId) onJumpToSearchTag;
  final VoidCallback onJumpToSettings;
  final VoidCallback? onOpenDrawer;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final ScrollController _scrollController = ScrollController();
  bool _filterPanelOpen = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = context.read<DiscoverController>();
      final isImages = controller.mediaType == MediaContentType.images;
      final isEmpty = isImages
          ? controller.imageItems.isEmpty
          : controller.items.isEmpty;
      if (isEmpty && !controller.isLoading) {
        controller.loadInitial();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (maxScroll - current < 420) {
      context.read<DiscoverController>().loadMore();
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
      await context.read<DiscoverController>().loadInitial();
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

  void _openAuthor(IwaraUser author, IwaraSite site) {
    if (author.id.trim().isEmpty) return;
    pushAuthorVideosPage(
      context,
      author: author,
      site: site,
      onTagSelected: widget.onJumpToSearchTag,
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

  static SliverGridDelegateWithFixedCrossAxisCount _buildImageGridDelegate(
    double viewportWidth,
  ) {
    final crossAxisCount = viewportWidth >= 720 ? 3 : 2;
    final cardWidth =
        math.max(
          120.0,
          viewportWidth -
              _gridPadding * 2 -
              _gridSpacing * (crossAxisCount - 1),
        ) /
        crossAxisCount;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: _gridSpacing,
      crossAxisSpacing: _gridSpacing,
      mainAxisExtent: cardWidth * 1.05 + 62,
    );
  }

  static const double _gridPadding = 6;
  static const double _gridSpacing = 6;
  static const double _cardCoverAspectRatio = 16 / 10;
  static const double _cardFooterHeight = 64;
  static const _padding = EdgeInsets.fromLTRB(6, 6, 6, 16);

  static SliverGridDelegateWithFixedCrossAxisCount _buildGridDelegate(
    double viewportWidth,
  ) {
    final crossAxisCount = viewportWidth >= 720 ? 3 : 2;
    final cardWidth =
        math.max(
          120.0,
          viewportWidth -
              _gridPadding * 2 -
              _gridSpacing * (crossAxisCount - 1),
        ) /
        crossAxisCount;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: _gridSpacing,
      crossAxisSpacing: _gridSpacing,
      mainAxisExtent: (cardWidth / _cardCoverAspectRatio) + _cardFooterHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DiscoverController>();
    final theme = Theme.of(context);
    final sortOptions = DiscoverFeedTab.values
        .map(
          (s) => SortOptionItem<DiscoverFeedTab>(
            value: s,
            label: s.label,
            badgeCount: s == DiscoverFeedTab.following
                ? controller.unreadFollowingCount
                : 0,
          ),
        )
        .toList(growable: false);

    return SakuraPage(
      header: [
        (
          height: 48.0,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Tooltip(
                      message: '打开侧边栏',
                      excludeFromSemantics: true,
                      child: Semantics(
                        button: true,
                        label: '打开侧边栏',
                        child: InkWell(
                          key: const ValueKey<String>(
                            'discover_drawer_trigger',
                          ),
                          borderRadius: BorderRadius.circular(10),
                          onTap:
                              widget.onOpenDrawer ??
                              () => Scaffold.maybeOf(context)?.openDrawer(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.menu_rounded,
                                  size: 22,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'IwaraFlow',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: SegmentedButton<IwaraSite>(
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
                ),
                IconButton(
                  tooltip: '搜索与标签筛选',
                  onPressed: widget.onJumpToSearch,
                  icon: const Icon(Icons.search_rounded),
                ),
              ],
            ),
          ),
        ),
        (
          height: 42.0,
          child: Row(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 10, bottom: 7),
                child: _DiscoverMediaToggle(
                  value: controller.mediaType,
                  onChanged: controller.setMediaType,
                ),
              ),
              Expanded(
                child: BilibiliSortTabBar<DiscoverFeedTab>(
                  options: sortOptions,
                  selectedValue: controller.feedTab,
                  onSelected: controller.setFeedTab,
                  isFilterOpen: _filterPanelOpen,
                  hasActiveFilters: controller.hasActiveFilters,
                  onToggleFilter: () =>
                      setState(() => _filterPanelOpen = !_filterPanelOpen),
                ),
              ),
            ],
          ),
        ),
        if (controller.selectedCategory != null || controller.hiddenCount > 0)
          (
            height: 38.0,
            child: _DiscoverCompactStatusRow(
              controller: controller,
              onOpenBlocklist: () => showBlocklistSheet(context),
            ),
          ),
      ],
      body: (insets) => RefreshIndicator(
        edgeOffset: insets.top,
        onRefresh: controller.feedTab == DiscoverFeedTab.recommended
            ? controller.refreshRecommended
            : controller.loadInitial,
        child: _buildBody(context, controller, insets),
      ),
      panel: !_filterPanelOpen
          ? null
          : BilibiliFilterPanel<DiscoverFeedTab>(
              allowCustomRange: false,
              sortOptions: sortOptions,
              selectedSort: controller.feedTab,
              onSortSelected: controller.setFeedTab,
              timeline: controller.timeline,
              onTimelineChanged: controller.setTimeline,
              rating: controller.rating,
              onRatingSelected: controller.setRating,
              onReset: controller.resetFilters,
              onClose: () => setState(() => _filterPanelOpen = false),
            ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DiscoverController controller,
    EdgeInsets insets,
  ) {
    final isImages = controller.mediaType == MediaContentType.images;
    final listCount = isImages
        ? controller.imageItems.length
        : controller.items.length;

    if (controller.isLoading && listCount == 0) {
      return LayoutBuilder(
        builder: (context, constraints) => GridView.builder(
          padding: _padding + insets,
          gridDelegate: isImages
              ? _buildImageGridDelegate(constraints.maxWidth)
              : _buildGridDelegate(constraints.maxWidth),
          itemCount: 8,
          itemBuilder: (_, _) =>
              const SakuraGlassCard(borderRadius: 10, child: SizedBox.expand()),
        ),
      );
    }

    if (controller.errorMessage != null && listCount == 0) {
      return ListView(
        padding: insets,
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          const SizedBox(height: 40),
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

    final following = controller.feedTab == DiscoverFeedTab.following;
    final noLocal =
        following &&
        !controller.isUsingCloudFollowing &&
        controller.followedAuthorIds.isEmpty;
    return LayoutBuilder(
      builder: (context, constraints) => CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: insets.top, left: 10, right: 10),
              child: Column(
                children: [
                  if (!following &&
                      !isImages &&
                      controller.unreadFollowingCount > 0 &&
                      !controller.followingBannerDismissed)
                    _FollowingUpdatesBanner(controller),
                  if (noLocal) ...[
                    const SizedBox(height: 64),
                    const Icon(Icons.people_outline_rounded, size: 42),
                    const Text('还没有关注的创作者'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => openLogin(context),
                      child: const Text('登录 Iwara 同步关注'),
                    ),
                    TextButton(
                      onPressed: () =>
                          controller.setFeedTab(DiscoverFeedTab.recommended),
                      child: const Text('返回推荐'),
                    ),
                  ] else if (following && !controller.isUsingCloudFollowing)
                    Row(
                      children: [
                        const Expanded(child: Text('正在展示本地关注的最新作品')),
                        TextButton(
                          onPressed: () => openLogin(context),
                          child: const Text('登录同步'),
                        ),
                      ],
                    ),
                  if (!noLocal && listCount == 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 72),
                      child: Text(isImages ? '当前条件下没有可显示的图片' : '当前条件下没有可显示的视频'),
                    ),
                  if (controller.errorMessage != null)
                    CloudflareRecoveryCard(
                      isCloudflare: controller.isCloudflareError,
                      message: controller.errorMessage!,
                      onRetry: controller.loadInitial,
                      onOpenBrowserVerify: _openBrowserVerify,
                      onOpenSettings: widget.onJumpToSettings,
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: _padding + EdgeInsets.only(bottom: insets.bottom),
            sliver: SliverGrid(
              gridDelegate: isImages
                  ? _buildImageGridDelegate(constraints.maxWidth)
                  : _buildGridDelegate(constraints.maxWidth),
              delegate: SliverChildBuilderDelegate((context, index) {
                if (isImages) {
                  final post = controller.imageItems[index];
                  final canOpenAuthor =
                      post.user != null && post.user!.id.trim().isNotEmpty;
                  return ImagePostCard(
                    post: post,
                    onTap: () => _openImageDetail(post, controller.site),
                    onAuthorTap: canOpenAuthor
                        ? () => _openAuthor(post.user!, controller.site)
                        : null,
                  );
                }
                final video = controller.items[index];
                final canOpenAuthor =
                    video.user != null && video.user!.id.trim().isNotEmpty;
                return VideoCard(
                  video: video,
                  highlightBadge:
                      !following &&
                          controller.followingUpdates.any(
                            (v) => v.id == video.id,
                          )
                      ? '关注更新'
                      : null,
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
              }, childCount: listCount),
            ),
          ),
          if (controller.hasMore &&
              !controller.isLoadingMore &&
              controller.errorMessage == null &&
              listCount < 6)
            SliverToBoxAdapter(
              child: Center(
                child: TextButton(
                  onPressed: controller.loadMore,
                  child: const Text('加载更多'),
                ),
              ),
            ),
          if (controller.isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}

class _DiscoverCompactStatusRow extends StatelessWidget {
  const _DiscoverCompactStatusRow({
    required this.controller,
    required this.onOpenBlocklist,
  });

  final DiscoverController controller;
  final VoidCallback onOpenBlocklist;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: SizedBox(
        height: 32,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: <Widget>[
            if (controller.selectedCategory case final category?)
              _StatusPillButton(
                label: '分区: ${category.label}',
                selected: true,
                trailingIcon: Icons.close_rounded,
                onTap: controller.clearCategory,
              ),
            if (controller.hiddenCount > 0)
              _StatusPillButton(
                icon: Icons.visibility_off_outlined,
                iconColor: theme.colorScheme.secondary,
                label: '已屏蔽 ${controller.hiddenCount} 条',
                selected: false,
                onTap: onOpenBlocklist,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusPillButton extends StatelessWidget {
  const _StatusPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.trailingIcon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = selected
        ? theme.colorScheme.primary.withValues(alpha: 0.16)
        : theme.colorScheme.onSurface.withValues(alpha: 0.055);
    final fg = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 13.5, color: iconColor ?? fg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    height: 1.1,
                  ),
                ),
                if (trailingIcon != null) ...<Widget>[
                  const SizedBox(width: 4),
                  Icon(trailingIcon, size: 13.5, color: fg),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscoverMediaToggle extends StatelessWidget {
  const _DiscoverMediaToggle({
    required this.value,
    required this.onChanged,
  });

  final MediaContentType value;
  final ValueChanged<MediaContentType> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = value == MediaContentType.videos
        ? MediaContentType.images
        : MediaContentType.videos;
    return Material(
      color: theme.colorScheme.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey<String>('discover_media_toggle'),
        onTap: () => onChanged(next),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                value == MediaContentType.videos
                    ? Icons.movie_outlined
                    : Icons.photo_library_outlined,
                size: 13.5,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 3),
              Text(
                value.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              Icon(
                Icons.swap_horiz_rounded,
                size: 12.5,
                color: theme.colorScheme.primary.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FollowingUpdatesBanner extends StatelessWidget {
  const _FollowingUpdatesBanner(this.controller);
  final DiscoverController controller;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = controller.followingUpdates
        .map((v) => v.user?.displayName ?? v.displayTitle)
        .toSet()
        .take(6);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SakuraGlassCard(
        child: Padding(
          padding: const EdgeInsets.only(left: 14, right: 6, bottom: 6),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '你关注的创作者更新了 ${controller.unreadFollowingCount} 个新视频',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭关注提醒',
                    onPressed: controller.dismissFollowingBanner,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        names.join('  ·  '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () =>
                        controller.setFeedTab(DiscoverFeedTab.following),
                    child: const Text('立即查看'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
