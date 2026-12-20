import 'package:flutter/material.dart';
import 'package:iwara_flow/data/models/tag_entry.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/search/widgets/tag_browser_sheet.dart';
import 'package:iwara_flow/features/shared/widgets/year_timeline_bar.dart';
import 'package:provider/provider.dart';

class SearchLanding extends StatefulWidget {
  const SearchLanding({super.key, this.insets = EdgeInsets.zero});
  final EdgeInsets insets;

  @override
  State<SearchLanding> createState() => _SearchLandingState();
}

class _SearchLandingState extends State<SearchLanding> {
  int _seed = 0;
  bool _showDiscovery = true;
  bool _expandHistory = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<IwaraSearchController>();
    final dict = context.watch<TagDictionaryService>();
    final history = controller.history;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20) + widget.insets,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _header('热门标签', [
          TextButton(
            onPressed: () => TagBrowserSheet.show(context),
            style: TextButton.styleFrom(
              foregroundColor: colors.onSurfaceVariant,
              padding: EdgeInsets.zero,
            ),
            child: const Text('完整标签库 >'),
          ),
        ]),
        _tags(dict.hotTags(), hot: true),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 10),
          _header('搜索历史', [
            TextButton.icon(
              onPressed: controller.clearHistory,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('清空'),
              style: TextButton.styleFrom(
                foregroundColor: colors.onSurfaceVariant,
              ),
            ),
            if (history.length > 6)
              IconButton(
                tooltip: _expandHistory ? '收起历史' : '展开历史',
                onPressed: () =>
                    setState(() => _expandHistory = !_expandHistory),
                icon: Icon(
                  _expandHistory
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
              ),
          ]),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final query in history.take(
                _expandHistory ? history.length : 6,
              ))
                ActionChip(
                  label: Text(
                    query,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    controller.executeSearch(overrideQuery: query);
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        _header('搜索发现', [
          if (_showDiscovery)
            IconButton(
              tooltip: '换一批',
              onPressed: () => setState(() => _seed++),
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: _showDiscovery ? '隐藏搜索发现' : '显示搜索发现',
            onPressed: () => setState(() => _showDiscovery = !_showDiscovery),
            icon: Icon(
              _showDiscovery
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ]),
        if (_showDiscovery) _tags(dict.discoverTags(seed: _seed), hot: false),
        const SizedBox(height: 8),
        _header('时间线 · 按年份浏览', []),
        YearTimelineBar(
          selected: controller.timeline,
          onSelected: controller.setTimeline,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }

  Widget _header(String title, List<Widget> actions) => SizedBox(
    height: 42,
    child: IconTheme(
      data: IconThemeData(
        size: 19,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );

  Widget _tags(List<TagEntry> tags, {required bool hot}) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(8);
    const badges = [
      ('热', Color(0xFFF36061)),
      ('新', Color(0xFFF5A62B)),
      ('精', Color(0xFFEB6B9E)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = hot ? 22.0 : 8.0;
        return Wrap(
          spacing: gap,
          runSpacing: hot ? 0 : 6,
          children: [
            for (var i = 0; i < tags.length; i++)
              SizedBox(
                width: (constraints.maxWidth - gap) / 2,
                height: hot ? 33 : 34,
                child: Material(
                  color: hot
                      ? Colors.transparent
                      : colors.onSurface.withValues(alpha: 0.04),
                  borderRadius: radius,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      context.read<IwaraSearchController>().openTagExclusively(
                        tags[i].id,
                      );
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: hot ? 0 : 10),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              tags[i].shortLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (hot) ...[
                            const SizedBox(width: 5),
                            Container(
                              decoration: BoxDecoration(
                                color: badges[i % badges.length].$2,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 1,
                              ),
                              child: Text(
                                badges[i % badges.length].$1,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
