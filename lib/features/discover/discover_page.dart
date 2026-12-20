import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/player/video_detail_page.dart';
import 'package:iwara_flow/features/search/widgets/blocklist_sheet.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/video_card.dart';
import 'package:provider/provider.dart';

class DiscoverPage extends StatefulWidget {
  const DiscoverPage({
    super.key,
    required this.onJumpToSearch,
    required this.onJumpToSearchTag,
    required this.onJumpToSettings,
  });

  final VoidCallback onJumpToSearch;
  final void Function(String tagId) onJumpToSearchTag;
  final VoidCallback onJumpToSettings;

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = context.read<DiscoverController>();
      if (controller.items.isEmpty && !controller.isLoading) {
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
      MaterialPageRoute<bool>(builder: (_) => const BrowserVerifyPage()),
    );
    if (verified == true && mounted) {
      await context.read<DiscoverController>().loadInitial();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DiscoverController>();
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width >= 900 ? 4 : (width >= 600 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    theme.colorScheme.primary,
                    theme.colorScheme.secondary,
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'IwaraFlow',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: SegmentedButton<IwaraSite>(
              showSelectedIcon: false,
              style: ButtonStyle(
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
      body: Column(
        children: <Widget>[
          _FilterHeader(
            controller: controller,
            onOpenBlocklist: () => showBlocklistSheet(context),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.loadInitial,
              child: _buildBody(context, controller, crossAxisCount),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DiscoverController controller,
    int crossAxisCount,
  ) {
    if (controller.isLoading && controller.items.isEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.96,
        ),
        itemCount: 8,
        itemBuilder: (_, _) => Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(color: Colors.white10),
              ),
              const Padding(
                padding: EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(height: 12, width: 120, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white10))),
                    SizedBox(height: 8),
                    SizedBox(height: 10, width: 70, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white10))),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.errorMessage != null && controller.items.isEmpty) {
      return ListView(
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

    if (controller.items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const <Widget>[
          SizedBox(height: 120),
          Center(child: Text('当前条件下没有可显示的视频')),
        ],
      );
    }

    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.96,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final video = controller.items[index];
                return VideoCard(
                  video: video,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VideoDetailPage(
                          video: video,
                          site: controller.site,
                          onTagSelected: (tagId) {
                            Navigator.of(context).pop();
                            widget.onJumpToSearchTag(tagId);
                          },
                        ),
                      ),
                    );
                  },
                );
              },
              childCount: controller.items.length,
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
    );
  }
}

class _FilterHeader extends StatelessWidget {
  const _FilterHeader({
    required this.controller,
    required this.onOpenBlocklist,
  });

  final DiscoverController controller;
  final VoidCallback onOpenBlocklist;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                ...VideoSort.values.map(
                  (sort) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(sort.label),
                      selected: controller.sort == sort,
                      onSelected: (_) => controller.setSort(sort),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                if (controller.hiddenCount > 0)
                  ActionChip(
                    avatar: Icon(
                      Icons.visibility_off_outlined,
                      size: 15,
                      color: theme.colorScheme.secondary,
                    ),
                    label: Text('已屏蔽 ${controller.hiddenCount} 条'),
                    onPressed: onOpenBlocklist,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              ...ContentRating.values.map(
                (rating) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(rating.label),
                    selected: controller.rating == rating,
                    onSelected: (_) => controller.setRating(rating),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
