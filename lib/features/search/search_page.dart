import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/models/tag_entry.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/images/image_detail_page.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/player/video_detail_page.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/search/widgets/blocklist_sheet.dart';
import 'package:iwara_flow/features/search/widgets/search_landing.dart';
import 'package:iwara_flow/features/search/widgets/tag_browser_sheet.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/bilibili_filter_panel.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/image_post_card.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_page_route.dart';
import 'package:iwara_flow/features/shared/widgets/video_actions_sheet.dart';
import 'package:iwara_flow/features/shared/widgets/video_list_tile_card.dart';
import 'package:provider/provider.dart';

/// 搜索结果页副顶栏（类型切换 + 排序栏）上推隐藏与明显下滑呼出状态机。
class SearchHeaderScrollState {
  static const double hideThreshold = 16.0;
  static const double showThreshold = 36.0;
  static const double topPinExtent = 8.0;

  bool visible = true;
  double _lastPixels = 0.0;
  double _accumulator = 0.0;

  bool onScroll(
    double pixels, {
    required double maxScrollExtent,
    required bool lockedVisible,
  }) {
    if (pixels < 0 || pixels > maxScrollExtent) {
      return false;
    }
    final previous = visible;
    final delta = pixels - _lastPixels;
    _lastPixels = pixels;

    if (lockedVisible || pixels <= topPinExtent) {
      visible = true;
      _accumulator = 0.0;
      return visible != previous;
    }

    if (delta > 0) {
      _accumulator = _accumulator > 0 ? _accumulator + delta : delta;
      if (_accumulator >= hideThreshold) {
        visible = false;
        _accumulator = 0.0;
      }
    } else if (delta < 0) {
      _accumulator = _accumulator < 0 ? _accumulator + delta : delta;
      if (_accumulator <= -showThreshold) {
        visible = true;
        _accumulator = 0.0;
      }
    }
    return visible != previous;
  }

  void reset() {
    visible = true;
    _lastPixels = 0.0;
    _accumulator = 0.0;
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.onJumpToSettings});

  final VoidCallback onJumpToSettings;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SearchHeaderScrollState _scrollHeader = SearchHeaderScrollState();
  bool _filterPanelOpen = false;
  bool _showTags = false;
  late final IwaraSearchController _controller;

  void _syncQuery() {
    if (_controller.query != _textController.text) {
      _textController.value = TextEditingValue(
        text: _controller.query,
        selection: TextSelection.collapsed(offset: _controller.query.length),
      );
    }
    if (!_controller.isKeywordSearch) _showTags = false;
    if (!_controller.hasSearched) {
      _filterPanelOpen = false;
      _scrollHeader.reset();
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = context.read<IwaraSearchController>()
      ..addListener(_syncQuery);
    _syncQuery();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.init();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels < 420) {
      context.read<IwaraSearchController>().loadMore();
    }
    if (_controller.hasSearched && !(_showTags && _controller.isKeywordSearch)) {
      final changed = _scrollHeader.onScroll(
        position.pixels,
        maxScrollExtent: position.maxScrollExtent,
        lockedVisible: _filterPanelOpen,
      );
      if (changed && mounted) {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncQuery);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openBrowserVerify() async {
    final verified = await Navigator.of(context).push<bool>(
      SakuraPageRoute<bool>(builder: (_) => const BrowserVerifyPage()),
    );
    if (verified == true && mounted) {
      final controller = context.read<IwaraSearchController>();
      await controller.executeSearch(
        overrideQuery: controller.activeQuery.isNotEmpty
            ? controller.activeQuery
            : null,
      );
    }
  }

  void _submitSearch(IwaraSearchController controller) {
    FocusScope.of(context).unfocus();
    setState(() {
      _filterPanelOpen = false;
      _showTags = false;
      _scrollHeader.reset();
    });
    controller.executeSearch(overrideQuery: _textController.text);
  }

  void _openVideoDetail(
    BuildContext context,
    VideoItem video,
    IwaraSearchController controller, {
    int initialTabIndex = 0,
  }) {
    Navigator.of(context).push(
      SakuraPageRoute<void>(
        builder: (_) => VideoDetailPage(
          video: video,
          site: controller.site,
          initialTabIndex: initialTabIndex,
          onTagSelected: (tagId) {
            Navigator.of(context).pop();
            setState(() {
              _filterPanelOpen = false;
              _scrollHeader.reset();
            });
            controller.openTagExclusively(tagId);
          },
        ),
      ),
    );
  }

  void _openImageDetail(
    BuildContext context,
    ImagePostItem post,
    IwaraSearchController controller,
  ) {
    Navigator.of(context).push(
      SakuraPageRoute<void>(
        builder: (_) => ImageDetailPage(
          post: post,
          site: controller.site,
          onTagSelected: (tagId) {
            setState(() {
              _filterPanelOpen = false;
              _scrollHeader.reset();
            });
            controller.openTagExclusively(tagId);
          },
          onJumpToSettings: widget.onJumpToSettings,
        ),
      ),
    );
  }

  void _openAuthor(
    BuildContext context,
    IwaraUser author,
    IwaraSearchController controller,
  ) {
    if (author.id.trim().isEmpty) return;
    pushAuthorVideosPage(
      context,
      author: author,
      site: controller.site,
      onTagSelected: (tagId) {
        setState(() {
          _filterPanelOpen = false;
          _scrollHeader.reset();
        });
        controller.openTagExclusively(tagId);
      },
    );
  }

  void _showVideoMoreSheet(
    BuildContext context,
    VideoItem video,
    IwaraSearchController controller,
  ) {
    final canOpenAuthor =
        video.user != null && video.user!.id.trim().isNotEmpty;
    showVideoActionsSheet(
      context,
      video,
      controller.site,
      onComments: () =>
          _openVideoDetail(context, video, controller, initialTabIndex: 1),
      onViewAuthor: canOpenAuthor
          ? () => _openAuthor(context, video.user!, controller)
          : null,
    );
  }

  Widget _buildSearchBarRow(
    BuildContext context,
    IwaraSearchController controller,
    TagDictionaryService dict,
    ThemeData theme,
  ) {
    final hasClearable =
        controller.hasSearched ||
        _textController.text.isNotEmpty ||
        controller.selectedTags.isNotEmpty ||
        controller.timeline.isActive;
    final selectedTags = controller.selectedTags;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 2, 9),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxTagArea = constraints.maxWidth * 0.56;
                return Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.055),
                    borderRadius: BorderRadius.circular(24),
                    border: selectedTags.isNotEmpty
                        ? Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.25,
                            ),
                            width: 0.8,
                          )
                        : null,
                  ),
                  child: Row(
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 12, right: 6),
                        child: Icon(Icons.search_rounded, size: 19),
                      ),
                      if (selectedTags.isNotEmpty)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxTagArea),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(right: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final tagId in selectedTags)
                                  _InlineSearchTagChip(
                                    label: _formatTagLabel(dict, tagId),
                                    onDeleted: () {
                                      setState(() => _scrollHeader.reset());
                                      controller.removeTagFilter(tagId);
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          textInputAction: TextInputAction.search,
                          onChanged: controller.onInputChanged,
                          onSubmitted: (_) => _submitSearch(controller),
                          style: theme.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            hintText: selectedTags.isEmpty
                                ? '搜索视频、图片或标签'
                                : '继续搜索…',
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 9,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      if (hasClearable)
                        IconButton(
                          tooltip: '清空',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 34,
                            height: 34,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _textController.clear();
                            setState(() {
                              _filterPanelOpen = false;
                              _scrollHeader.reset();
                            });
                            controller.clearSearch();
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(44, 36),
            ),
            onPressed: () => _submitSearch(controller),
            child: const Text(
              '搜索',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: '屏蔽词 / 标签 / 作者管理',
            onPressed: () => showBlocklistSheet(context),
            icon: Badge(
              isLabelVisible: controller.hiddenCount > 0,
              backgroundColor: theme.colorScheme.secondary,
              label: Text('${controller.hiddenCount}'),
              child: const Icon(Icons.block_rounded),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTagLabel(TagDictionaryService dict, String tagId) {
    final translated = dict.translate(tagId);
    return translated != tagId ? '$translated ($tagId)' : tagId;
  }

  Widget _buildMediaTypeTabs(
    IwaraSearchController controller,
    ThemeData theme,
  ) {
    Widget tab({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(56, 34),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
        ),
        onPressed: onTap,
        child: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          tab(
            label: '视频',
            selected:
                !_showTags && controller.mediaType == MediaContentType.videos,
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() {
                _showTags = false;
                _filterPanelOpen = false;
                _scrollHeader.reset();
              });
              controller.setMediaType(MediaContentType.videos);
            },
          ),
          tab(
            label: '图片',
            selected:
                !_showTags && controller.mediaType == MediaContentType.images,
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() {
                _showTags = false;
                _filterPanelOpen = false;
                _scrollHeader.reset();
              });
              controller.setMediaType(MediaContentType.images);
            },
          ),
          if (controller.isKeywordSearch)
            tab(
              label: '标签',
              selected: _showTags,
              onTap: () {
                FocusScope.of(context).unfocus();
                setState(() {
                  _showTags = true;
                  _filterPanelOpen = false;
                  _scrollHeader.reset();
                });
                controller.searchAllTags(controller.activeQuery);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<IwaraSearchController>();
    final dict = context.watch<TagDictionaryService>();
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final suggestions = controller.tagSuggestions.isEmpty
        ? null
        : _suggestions(controller, theme);
    const searchBarHeight = 58.0;

    if (!controller.hasSearched) {
      return SakuraPage(
        header: [
          (
            height: searchBarHeight,
            child: _buildSearchBarRow(context, controller, dict, theme),
          ),
        ],
        suggestions: suggestions,
        body: (insets) => SearchLanding(insets: insets),
      );
    }

    if (_showTags && controller.isKeywordSearch) {
      return SakuraPage(
        header: [
          (
            height: searchBarHeight,
            child: _buildSearchBarRow(context, controller, dict, theme),
          ),
          (height: 34.0, child: _buildMediaTypeTabs(controller, theme)),
        ],
        suggestions: suggestions,
        body: (insets) => TagResultsList(
          insets: insets,
          onSelected: (tagId) {
            setState(() => _scrollHeader.reset());
            controller.openTagExclusively(tagId);
          },
        ),
      );
    }

    return controller.usesSearchEndpoint
        ? _resultsScaffold<SearchSort>(
            controller: controller,
            dict: dict,
            theme: theme,
            width: width,
            suggestions: suggestions,
            options: SearchSort.values
                .map((s) => SortOptionItem(value: s, label: s.label))
                .toList(),
            selected: controller.searchSort,
            onSelected: controller.setSearchSort,
          )
        : _resultsScaffold<VideoSort>(
            controller: controller,
            dict: dict,
            theme: theme,
            width: width,
            suggestions: suggestions,
            options: VideoSort.values
                .map((s) => SortOptionItem(value: s, label: s.label))
                .toList(),
            selected: controller.sort,
            onSelected: controller.setSort,
          );
  }

  Widget _suggestions(IwaraSearchController controller, ThemeData theme) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: SakuraGlassCard(
          child: Container(
            constraints: const BoxConstraints(maxHeight: 168),
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '标签筛选建议（点击添加标签条件）',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: controller.tagSuggestions.map((entry) {
                      return ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 16),
                        label: Text(entry.displayLabel),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _filterPanelOpen = false;
                            _scrollHeader.reset();
                          });
                          controller.switchToTagFilter(entry.id);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _resultsScaffold<T>({
    required IwaraSearchController controller,
    required TagDictionaryService dict,
    required ThemeData theme,
    required double width,
    required Widget? suggestions,
    required List<SortOptionItem<T>> options,
    required T selected,
    required ValueChanged<T> onSelected,
  }) {
    final safe = MediaQuery.paddingOf(context);
    const searchBarHeight = 58.0;
    const typeTabsHeight = 34.0;
    const sortBarHeight = 42.0;
    final matched = controller.matchedQueryTags;
    final matchedHeight = matched.isNotEmpty ? 38.0 : 0.0;
    final subHeaderHeight = typeTabsHeight + sortBarHeight + matchedHeight;
    final topInset = safe.top + searchBarHeight + subHeaderHeight;
    final bodyInsets = EdgeInsets.only(top: topInset, bottom: safe.bottom);
    final panelTop = safe.top + searchBarHeight + subHeaderHeight;

    final subHeaderContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: typeTabsHeight,
          child: _buildMediaTypeTabs(controller, theme),
        ),
        SizedBox(
          height: sortBarHeight,
          child: BilibiliSortTabBar<T>(
            options: options,
            selectedValue: selected,
            onSelected: onSelected,
            isFilterOpen: _filterPanelOpen,
            hasActiveFilters: controller.hasActiveFilters,
            onToggleFilter: () {
              setState(() {
                _filterPanelOpen = !_filterPanelOpen;
                if (_filterPanelOpen) {
                  _scrollHeader.visible = true;
                }
              });
            },
          ),
        ),
        if (matched.isNotEmpty)
          SizedBox(
            height: matchedHeight,
            child: _MatchedTagsRow(
              matched: matched,
              onSelectTag: (tagId) {
                setState(() => _scrollHeader.reset());
                controller.openTagExclusively(tagId);
              },
            ),
          ),
      ],
    );

    return SakuraAmbientBackground(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildBody(context, controller, width, bodyInsets),
            // 可上推隐藏的副顶栏（类型切换 + 排序栏）
            Positioned(
              top: safe.top + searchBarHeight,
              left: 0,
              right: 0,
              child: ClipRect(
                child: IgnorePointer(
                  ignoring: !_scrollHeader.visible,
                  child: AnimatedSlide(
                    key: const ValueKey<String>(
                      'search_collapsible_sub_header',
                    ),
                    offset: _scrollHeader.visible
                        ? Offset.zero
                        : const Offset(0, -1),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: SakuraGradientBlurBar.top(
                      fadeTail: 14,
                      child: subHeaderContent,
                    ),
                  ),
                ),
              ),
            ),
            // 始终固定的搜索栏
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SakuraGradientBlurBar.top(
                fadeTail: 8,
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: searchBarHeight,
                    child: _buildSearchBarRow(context, controller, dict, theme),
                  ),
                ),
              ),
            ),
            // 漏斗综合筛选面板
            IgnorePointer(
              ignoring: !_filterPanelOpen,
              child: Padding(
                padding: EdgeInsets.only(top: panelTop, bottom: safe.bottom),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, -0.04),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: !_filterPanelOpen
                      ? const SizedBox.shrink(
                          key: ValueKey<String>('search_panel_empty'),
                        )
                      : BilibiliFilterPanel<T>(
                          allowCustomRange: true,
                          sortOptions: options,
                          selectedSort: selected,
                          onSortSelected: onSelected,
                          timeline: controller.timeline,
                          onTimelineChanged: controller.setTimeline,
                          rating: controller.rating,
                          onRatingSelected: controller.setRating,
                          onReset: () {
                            setState(() => _scrollHeader.reset());
                            controller.resetFilters();
                          },
                          onClose: () =>
                              setState(() => _filterPanelOpen = false),
                        ),
                ),
              ),
            ),
            if (suggestions != null)
              Positioned(
                top: safe.top + searchBarHeight,
                left: 0,
                right: 0,
                child: suggestions,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    IwaraSearchController controller,
    double width,
    EdgeInsets insets,
  ) {
    final isImages = controller.mediaType == MediaContentType.images;
    final itemCount = isImages
        ? controller.imageItems.length
        : controller.items.length;

    if (controller.isLoading && itemCount == 0) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage != null && itemCount == 0) {
      return Padding(
        padding: insets,
        child: SingleChildScrollView(
          child: CloudflareRecoveryCard(
            isCloudflare: controller.isCloudflareError,
            message: controller.errorMessage!,
            onRetry: () => controller.executeSearch(
              overrideQuery: controller.activeQuery.isNotEmpty
                  ? controller.activeQuery
                  : null,
            ),
            onOpenBrowserVerify: _openBrowserVerify,
            onOpenSettings: widget.onJumpToSettings,
          ),
        ),
      );
    }

    if (itemCount == 0) {
      return Padding(
        padding: insets,
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(isImages ? '未找到匹配的图片' : '未找到匹配的视频'),
                if (controller.hasActiveFilters) ...<Widget>[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _scrollHeader.reset());
                      controller.resetFilters();
                    },
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                    label: const Text('清除时间线与分级筛选'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final isWide = width >= 760;

    return RefreshIndicator(
      edgeOffset: insets.top,
      onRefresh: () {
        setState(() => _scrollHeader.reset());
        return controller.executeSearch(overrideQuery: controller.activeQuery);
      },
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(child: SizedBox(height: insets.top)),
          if (isWide)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 132,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (isImages) {
                    final post = controller.imageItems[index];
                    final canOpenAuthor =
                        post.user != null && post.user!.id.trim().isNotEmpty;
                    return ImageListTileCard(
                      post: post,
                      highlightQuery: controller.activeQuery,
                      showDivider: false,
                      onTap: () => _openImageDetail(context, post, controller),
                      onAuthorTap: canOpenAuthor
                          ? () => _openAuthor(context, post.user!, controller)
                          : null,
                    );
                  }
                  final video = controller.items[index];
                  final canOpenAuthor =
                      video.user != null && video.user!.id.trim().isNotEmpty;
                  return VideoListTileCard(
                    video: video,
                    highlightQuery: controller.activeQuery,
                    showDivider: false,
                    onTap: () => _openVideoDetail(context, video, controller),
                    onAuthorTap: canOpenAuthor
                        ? () => _openAuthor(context, video.user!, controller)
                        : null,
                    onMorePressed: () =>
                        _showVideoMoreSheet(context, video, controller),
                  );
                }, childCount: itemCount),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (isImages) {
                  final post = controller.imageItems[index];
                  final canOpenAuthor =
                      post.user != null && post.user!.id.trim().isNotEmpty;
                  return ImageListTileCard(
                    post: post,
                    highlightQuery: controller.activeQuery,
                    showDivider: index < itemCount - 1,
                    onTap: () => _openImageDetail(context, post, controller),
                    onAuthorTap: canOpenAuthor
                        ? () => _openAuthor(context, post.user!, controller)
                        : null,
                  );
                }
                final video = controller.items[index];
                final canOpenAuthor =
                    video.user != null && video.user!.id.trim().isNotEmpty;
                return VideoListTileCard(
                  video: video,
                  highlightQuery: controller.activeQuery,
                  showDivider: index < itemCount - 1,
                  onTap: () => _openVideoDetail(context, video, controller),
                  onAuthorTap: canOpenAuthor
                      ? () => _openAuthor(context, video.user!, controller)
                      : null,
                  onMorePressed: () =>
                      _showVideoMoreSheet(context, video, controller),
                );
              }, childCount: itemCount),
            ),
          if (controller.isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: insets.bottom + 12)),
        ],
      ),
    );
  }
}

class _InlineSearchTagChip extends StatelessWidget {
  const _InlineSearchTagChip({
    required this.label,
    required this.onDeleted,
  });

  final String label;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: theme.colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 3, 4, 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '# $label',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 2),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onDeleted,
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchedTagsRow extends StatelessWidget {
  const _MatchedTagsRow({
    required this.matched,
    required this.onSelectTag,
  });

  final List<TagEntry> matched;
  final ValueChanged<String> onSelectTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Text(
            '按标签查看全部：',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(width: 4),
          ...matched.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                label: Text('# ${entry.displayLabel}'),
                visualDensity: VisualDensity.compact,
                onPressed: () => onSelectTag(entry.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
