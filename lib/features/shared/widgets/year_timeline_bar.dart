import 'package:flutter/material.dart';
import 'package:iwara_flow/data/models/timeline_filter.dart';

/// 横向年份时间线导航条：支持一键按年份检索（含自定义日期区间高亮胶囊）。
class YearTimelineBar extends StatelessWidget {
  const YearTimelineBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  final TimelineFilter selected;
  final ValueChanged<TimelineFilter> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final years = TimelineFilter.availableYears();
    final hasDetailFilter = selected.isCustomRange || selected.month != null;

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        children: <Widget>[
          if (hasDetailFilter) ...<Widget>[
            _TimelineChip(
              label: selected.shortLabel,
              selected: true,
              trailingIcon: Icons.cancel_outlined,
              onTap: () => onSelected(const TimelineFilter.all()),
            ),
            const SizedBox(width: 6),
          ],
          _TimelineChip(
            label: '全部',
            selected: !selected.isActive,
            showDot: false,
            onTap: () => onSelected(const TimelineFilter.all()),
          ),
          ...years.map((year) {
            final isYearSelected =
                selected.year == year && selected.month == null;
            final isYearWithMonth =
                selected.year == year && selected.month != null;
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _TimelineChip(
                label: '$year',
                selected: isYearSelected || isYearWithMonth,
                onTap: () {
                  if (isYearSelected) {
                    onSelected(const TimelineFilter.all());
                  } else {
                    onSelected(TimelineFilter.year(year));
                  }
                },
              ),
            );
          }),
          const SizedBox(width: 4),
          Center(
            child: Icon(
              Icons.history_rounded,
              size: 14,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineChip extends StatelessWidget {
  const _TimelineChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.showDot = true,
    this.trailingIcon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showDot;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primary.withValues(alpha: 0.14)
          : theme.colorScheme.onSurface.withValues(alpha: 0.045),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showDot) ...<Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.45,
                          ),
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface,
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: 4),
                Icon(trailingIcon, size: 13, color: theme.colorScheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
