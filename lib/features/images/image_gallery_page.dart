import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/image_post.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/images/image_detail_page.dart';
import 'package:iwara_flow/features/images/image_gallery_controller.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/bilibili_filter_panel.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/image_post_card.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_page_route.dart';
import 'package:provider/provider.dart';

class ImageGalleryPage extends StatefulWidget {
  const ImageGalleryPage({
    super.key,
    this.initialCategory,
    required this.onJumpToSearchTag,
    required this.onJumpToSettings,
  });
  final IwaraCategory? initialCategory;
  final ValueChanged<String> onJumpToSearchTag;
  final VoidCallback onJumpToSettings;
  @override
  State<ImageGalleryPage> createState() => _ImageGalleryPageState();
}

class _ImageGalleryPageState extends State<ImageGalleryPage> {
  bool _open = false;
  late final ImageGalleryController _gallery;

  @override
  void initState() {
    super.initState();
    UserLibraryService? library;
    AuthService? auth;
    try {
      library = context.read<UserLibraryService?>();
    } catch (_) {}
    try {
      auth = context.read<AuthService?>();
    } catch (_) {}
    _gallery = ImageGalleryController(
      apiClient: context.read<IwaraApiClient>(),
      settings: context.read<SettingsStore>(),
      blocklist: context.read<BlocklistService>(),
      tagDictionary: context.read<TagDictionaryService?>(),
      userLibrary: library,
      authService: auth,
      initialCategory: widget.initialCategory,
    )..loadInitial();
  }

  @override
  void dispose() {
    _gallery.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final ok = await Navigator.of(
      context,
    ).push(SakuraPageRoute<bool>(builder: (_) => const BrowserVerifyPage()));
    if (mounted && ok == true) await _gallery.loadInitial();
  }

  void _detail(ImagePostItem post) {
    final site = _gallery.site;
    Navigator.push(
      context,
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _gallery,
    builder: (context, _) {
      final gallery = _gallery;
      final category = gallery.selectedCategory;
      final options = [
        for (final tab in DiscoverFeedTab.values)
          SortOptionItem(value: tab, label: tab.label),
      ];
      final width = MediaQuery.sizeOf(context).width;
      final columns = width >= 720 ? 3 : 2;
      return SakuraPage(
        header: [
          (
            height: kToolbarHeight,
            child: Row(
              children: [
                const BackButton(),
                Expanded(
                  child: Text(
                    category == null ? '图片分区' : '图片 · ${category.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                SegmentedButton<IwaraSite>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(value: IwaraSite.main, label: Text('主站')),
                    ButtonSegment(value: IwaraSite.ai, label: Text('AI')),
                  ],
                  selected: {gallery.site},
                  onSelectionChanged: (sel) => gallery.setSite(sel.first),
                ),
                const SizedBox(width: 10),
              ],
            ),
          ),
          (
            height: 44.0,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (final option in [
                  null,
                  ...IwaraConstants.sidebarCategories,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text(option?.label ?? '全部'),
                      selected: category == option,
                      onSelected: (_) => gallery.selectCategory(option),
                    ),
                  ),
              ],
            ),
          ),
          (
            height: 42.0,
            child: BilibiliSortTabBar<DiscoverFeedTab>(
              options: options,
              selectedValue: gallery.feedTab,
              onSelected: gallery.setFeedTab,
              isFilterOpen: _open,
              hasActiveFilters: gallery.hasActiveFilters,
              onToggleFilter: () => setState(() => _open = !_open),
            ),
          ),
        ],
        panel: !_open
            ? null
            : BilibiliFilterPanel<DiscoverFeedTab>(
                sortOptions: options,
                selectedSort: gallery.feedTab,
                onSortSelected: gallery.setFeedTab,
                timeline: gallery.timeline,
                onTimelineChanged: gallery.setTimeline,
                rating: gallery.rating,
                onRatingSelected: gallery.setRating,
                onReset: gallery.resetFilters,
                onClose: () => setState(() => _open = false),
              ),
        body: (insets) => RefreshIndicator(
          edgeOffset: insets.top,
          onRefresh: gallery.feedTab == DiscoverFeedTab.recommended
              ? gallery.refreshRecommended
              : gallery.loadInitial,
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) {
              if (n.depth == 0 &&
                  n.metrics.extentAfter < 400 &&
                  gallery.errorMessage == null) {
                gallery.loadMore();
              }
              return false;
            },
            child: CustomScrollView(
              key: ValueKey((
                gallery.site,
                category,
                gallery.feedTab,
                gallery.rating,
                gallery.timeline,
              )),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: insets.copyWith(bottom: 0) + const EdgeInsets.all(8),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: width / columns * 1.05 + 62,
                    ),
                    itemCount: gallery.items.length,
                    itemBuilder: (context, index) {
                      final post = gallery.items[index];
                      final author = post.user;
                      return ImagePostCard(
                        post: post,
                        onTap: () => _detail(post),
                        onAuthorTap: author == null || author.id.isEmpty
                            ? null
                            : () => pushAuthorVideosPage(
                                context,
                                author: author,
                                site: gallery.site,
                                onTagSelected: widget.onJumpToSearchTag,
                              ),
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: insets.bottom + 24),
                    child: Column(
                      children: [
                        if (gallery.isLoading || gallery.isLoadingMore)
                          const CircularProgressIndicator()
                        else if (gallery.errorMessage != null)
                          CloudflareRecoveryCard(
                            isCloudflare: gallery.isCloudflareError,
                            message: gallery.errorMessage!,
                            onRetry: gallery.items.isEmpty
                                ? gallery.loadInitial
                                : gallery.loadMore,
                            onOpenBrowserVerify: _verify,
                            onOpenSettings: widget.onJumpToSettings,
                          )
                        else ...[
                          if (gallery.items.isEmpty)
                            const Text('当前条件下没有可显示的图片'),
                          if (gallery.hiddenCount > 0)
                            Text('已屏蔽 ${gallery.hiddenCount} 条'),
                          if (gallery.hasMore)
                            TextButton(
                              onPressed: gallery.loadMore,
                              child: const Text('加载更多'),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
