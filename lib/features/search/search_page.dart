import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/player/video_detail_page.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/search/widgets/blocklist_sheet.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/video_card.dart';
import 'package:provider/provider.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.onJumpToSettings,
  });

  final VoidCallback onJumpToSettings;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<IwaraSearchController>().init();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.maxScrollExtent -
            _scrollController.position.pixels <
        420) {
      context.read<IwaraSearchController>().loadMore();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openBrowserVerify() async {
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const BrowserVerifyPage()),
    );
    if (verified == true && mounted) {
      final controller = context.read<IwaraSearchController>();
      await controller.executeSearch(
        overrideQuery:
            controller.activeQuery.isNotEmpty ? controller.activeQuery : null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<IwaraSearchController>();
    final dict = context.watch<TagDictionaryService>();
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width >= 900 ? 4 : (width >= 600 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: TextField(
          controller: _textController,
          textInputAction: TextInputAction.search,
          onChanged: controller.onInputChanged,
          onSubmitted: (val) => controller.executeSearch(overrideQuery: val),
          decoration: InputDecoration(
            hintText: '搜索关键词或中文/英文标签（如 原神、舞蹈）',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: (_textController.text.isNotEmpty ||
                    controller.selectedTags.isNotEmpty)
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _textController.clear();
                      controller.clearSearch();
                    },
                  )
                : null,
          ),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: '屏蔽词 / 标签 / 作者管理',
            onPressed: () => showBlocklistSheet(context),
            icon: const Icon(Icons.block_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (controller.selectedTags.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: controller.selectedTags.map((tagId) {
                  final translated = dict.translate(tagId);
                  final label =
                      translated != tagId ? '$translated ($tagId)' : tagId;
                  return InputChip(
                    label: Text('# $label'),
                    onDeleted: () => controller.removeTagFilter(tagId),
                  );
                }).toList(),
              ),
            ),
          if (controller.tagSuggestions.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 168),
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.colorScheme.outline),
              ),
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
                            _textController.clear();
                            controller.switchToTagFilter(entry.id);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          if (controller.hasSearched)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    if (controller.isKeywordSearch)
                      ...SearchSort.values.map(
                        (sort) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(sort.label),
                            selected: controller.searchSort == sort,
                            onSelected: (_) => controller.setSearchSort(sort),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      )
                    else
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
                    if (controller.hiddenCount > 0)
                      ActionChip(
                        label: Text('已屏蔽 ${controller.hiddenCount} 条'),
                        onPressed: () => showBlocklistSheet(context),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            ),
          if (controller.hasSearched && controller.matchedQueryTags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      Text(
                        '按标签查看全部：',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ...controller.matchedQueryTags.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text('# ${entry.displayLabel}'),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              _textController.clear();
                              controller.switchToTagFilter(entry.id);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: _buildBody(context, controller, dict, crossAxisCount),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    IwaraSearchController controller,
    TagDictionaryService dict,
    int crossAxisCount,
  ) {
    final theme = Theme.of(context);

    if (!controller.hasSearched) {
      const quickTags = <String>[
        'mmd',
        'genshin_impact',
        'honkai_star_rail',
        'blue_archive',
        'dance',
        '60fps',
        '4k',
        'original',
      ];
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (controller.history.isNotEmpty) ...<Widget>[
            Row(
              children: <Widget>[
                Text(
                  '搜索历史',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: controller.clearHistory,
                  child: const Text('清空'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: controller.history
                  .map(
                    (q) => ActionChip(
                      label: Text(q),
                      onPressed: () {
                        _textController.text = q;
                        controller.executeSearch(overrideQuery: q);
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
          ],
          Text(
            '常用标签快捷筛选（已收录 ${dict.count} 个中英标签）',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: quickTags.map((id) {
              final zh = dict.translate(id);
              return ActionChip(
                label: Text(zh != id ? '$zh ($id)' : id),
                onPressed: () => controller.addTagFilter(id),
              );
            }).toList(),
          ),
        ],
      );
    }

    if (controller.isLoading && controller.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage != null && controller.items.isEmpty) {
      return CloudflareRecoveryCard(
        isCloudflare: controller.isCloudflareError,
        message: controller.errorMessage!,
        onRetry: () => controller.executeSearch(
          overrideQuery:
              controller.activeQuery.isNotEmpty ? controller.activeQuery : null,
        ),
        onOpenBrowserVerify: _openBrowserVerify,
        onOpenSettings: widget.onJumpToSettings,
      );
    }

    if (controller.items.isEmpty) {
      return const Center(child: Text('未找到匹配的视频'));
    }

    return CustomScrollView(
      controller: _scrollController,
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
                            controller.addTagFilter(tagId);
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
