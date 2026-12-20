import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';

/// 排序选项数据描述，供 [BilibiliSortTabBar] 与 [BilibiliFilterPanel] 共用。
class SortOptionItem<T> {
  const SortOptionItem({
    required this.value,
    required this.label,
    this.badgeCount = 0,
  });

  final T value;
  final int badgeCount;
  final String label;
}

/// 仿 Bilibili 顶部平铺排序 Tab 栏 + 右侧漏斗筛选按钮。
class BilibiliSortTabBar<T> extends StatelessWidget {
  const BilibiliSortTabBar({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
    required this.isFilterOpen,
    required this.hasActiveFilters,
    required this.onToggleFilter,
  });

  final List<SortOptionItem<T>> options;
  final T selectedValue;
  final ValueChanged<T> onSelected;
  final bool isFilterOpen;
  final bool hasActiveFilters;
  final VoidCallback onToggleFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filterHighlighted = isFilterOpen || hasActiveFilters;

    return SizedBox(
      height: 42,
      child: Row(
        children: <Widget>[
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: options.length,
              itemBuilder: (context, index) {
                final option = options[index];
                final selected = option.value == selectedValue;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelected(option.value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Badge(
                          isLabelVisible: option.badgeCount > 0,
                          backgroundColor: theme.colorScheme.primary,
                          label: Text(
                            option.badgeCount > 99
                                ? '99+'
                                : '${option.badgeCount}',
                          ),
                          child: Text(
                            option.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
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
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Container(
              width: 0.8,
              height: 16,
              color: theme.colorScheme.outline.withValues(alpha: 0.6),
            ),
          ),
          InkWell(
            key: const ValueKey<String>('bilibili_filter_funnel_button'),
            onTap: onToggleFilter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 5, 14, 12),
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Icon(
                    filterHighlighted
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                    size: 19.5,
                    color: filterHighlighted
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  if (hasActiveFilters)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 仿 Bilibili 顶部下拉综合筛选面板：排序方式 · 发布时间（按年份/月份/日期范围）· 内容分级。
class BilibiliFilterPanel<T> extends StatefulWidget {
  const BilibiliFilterPanel({
    super.key,
    required this.sortOptions,
    required this.selectedSort,
    required this.onSortSelected,
    required this.timeline,
    required this.onTimelineChanged,
    this.rating = ContentRating.all,
    this.onRatingSelected,
    this.showRating = true,
    required this.onReset,
    required this.onClose,
    this.allowCustomRange = false,
  });

  final List<SortOptionItem<T>> sortOptions;
  final T selectedSort;
  final ValueChanged<T> onSortSelected;
  final TimelineFilter timeline;
  final ValueChanged<TimelineFilter> onTimelineChanged;
  final ContentRating rating;
  final ValueChanged<ContentRating>? onRatingSelected;
  final bool showRating;
  final VoidCallback onReset;
  final VoidCallback onClose;
  final bool allowCustomRange;

  @override
  State<BilibiliFilterPanel<T>> createState() => _BilibiliFilterPanelState<T>();
}

class _BilibiliFilterPanelState<T> extends State<BilibiliFilterPanel<T>> {
  bool _showAllYears = false;

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final firstDate = DateTime(2010, 1, 1);
    final current = widget.timeline;
    DateTime initialDate;
    if (isStart) {
      initialDate =
          current.customStart ??
          (current.year != null
              ? DateTime(current.year!, current.month ?? 1, 1)
              : DateTime(now.year, 1, 1));
    } else {
      initialDate =
          current.customEnd ??
          (current.year != null
              ? DateTime(
                  current.year!,
                  current.month ?? 12,
                  DateTime(current.year!, (current.month ?? 12) + 1, 0).day,
                )
              : now);
    }
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(now)) initialDate = now;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: now,
    );
    if (picked == null || !mounted) return;

    final otherStart =
        current.customStart ??
        (current.year != null
            ? DateTime(current.year!, current.month ?? 1, 1)
            : picked);
    final otherEnd =
        current.customEnd ??
        (current.year != null
            ? DateTime(
                current.year!,
                current.month ?? 12,
                DateTime(current.year!, (current.month ?? 12) + 1, 0).day,
              )
            : now);

    final nextFilter = isStart
        ? TimelineFilter.range(start: picked, end: otherEnd)
        : TimelineFilter.range(start: otherStart, end: picked);
    widget.onTimelineChanged(nextFilter);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allYears = TimelineFilter.availableYears();
    final compactYears = allYears.take(7).toList(growable: false);
    final activeYear = widget.timeline.year;
    final visibleYears =
        _showAllYears ||
            (activeYear != null && !compactYears.contains(activeYear))
        ? allYears
        : compactYears;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = math.min(constraints.maxHeight * 0.88, 540.0);
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey<String>('bilibili_filter_scrim'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onClose,
                child: Container(color: const Color(0x48271524)),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SakuraGlassSurface(
                blur: 22,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '排序方式',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _PillGrid(
                          columns: 4,
                          children: widget.sortOptions
                              .map(
                                (opt) => _FilterPill(
                                  label: opt.label,
                                  selected: opt.value == widget.selectedSort,
                                  onTap: () => widget.onSortSelected(opt.value),
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Text(
                              '发布时间',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (widget.timeline.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  widget.timeline.shortLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            const Spacer(),
                            if (allYears.length > compactYears.length)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => setState(
                                  () => _showAllYears = !_showAllYears,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    _showAllYears ? '收起年份 ▴' : '更多年份 ▾',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.secondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _PillGrid(
                          columns: 4,
                          children: <Widget>[
                            _FilterPill(
                              label: '不限',
                              selected: !widget.timeline.isActive,
                              onTap: () => widget.onTimelineChanged(
                                const TimelineFilter.all(),
                              ),
                            ),
                            ...visibleYears.map(
                              (year) => _FilterPill(
                                label: '$year年',
                                selected: widget.timeline.year == year,
                                onTap: () => widget.onTimelineChanged(
                                  TimelineFilter.year(year),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (activeYear != null) ...<Widget>[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 32,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: <Widget>[
                                _MonthChip(
                                  label: '全年',
                                  selected: widget.timeline.month == null,
                                  onTap: () => widget.onTimelineChanged(
                                    TimelineFilter.year(activeYear),
                                  ),
                                ),
                                for (var m = 1; m <= 12; m++)
                                  _MonthChip(
                                    label: '$m月',
                                    selected: widget.timeline.month == m,
                                    onTap: () => widget.onTimelineChanged(
                                      TimelineFilter.year(activeYear, month: m),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        if (widget.allowCustomRange) ...<Widget>[
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _DateRangeField(
                                  label: widget.timeline.startDateLabel,
                                  active: widget.timeline.isActive,
                                  onTap: () => _pickDate(isStart: true),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                child: Text(
                                  '至',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _DateRangeField(
                                  label: widget.timeline.endDateLabel,
                                  active: widget.timeline.isActive,
                                  onTap: () => _pickDate(isStart: false),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (widget.showRating) ...<Widget>[
                          const SizedBox(height: 16),
                          Text(
                            '内容分级',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _PillGrid(
                            columns: 3,
                            children: ContentRating.values
                                .map(
                                  (rating) => _FilterPill(
                                    label: rating.label,
                                    selected: widget.rating == rating,
                                    onTap: () =>
                                        widget.onRatingSelected?.call(rating),
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: widget.onReset,
                                child: const Text('重置'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                onPressed: widget.onClose,
                                child: const Text('完成'),
                              ),
                            ),
                          ],
                        ),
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

class _PillGrid extends StatelessWidget {
  const _PillGrid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const spacing = 8.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: children
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(growable: false),
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primary.withValues(alpha: 0.14)
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthChip extends StatelessWidget {
  const _MonthChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primary.withValues(alpha: 0.14)
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            border: selected
                ? Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.55),
                  )
                : null,
          ),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _DateRangeField extends StatelessWidget {
  const _DateRangeField({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: active
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
