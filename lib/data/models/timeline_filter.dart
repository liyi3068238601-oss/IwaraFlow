import 'package:iwara_flow/data/models/video.dart';

/// 按年份、年月或自定义日期区间进行时间线检索的筛选条件。
class TimelineFilter {
  const TimelineFilter._({
    this.year,
    this.month,
    this.customStart,
    this.customEnd,
    this.exactTime = false,
  });

  const TimelineFilter.all() : this._();

  const TimelineFilter.year(int year, {int? month})
      : this._(
          year: year,
          month: month != null && month >= 1 && month <= 12 ? month : null,
        );

  factory TimelineFilter.range({
    required DateTime start,
    required DateTime end,
  }) {
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    if (s.isAfter(e)) {
      return TimelineFilter._(customStart: e, customEnd: s);
    }
    return TimelineFilter._(customStart: s, customEnd: e);
  }

  /// 按精确秒级起止时间筛选（供日榜/周榜/月榜等滚动时间窗使用）。
  factory TimelineFilter.exactRange({
    required DateTime start,
    required DateTime end,
  }) {
    final s = start.toUtc();
    final e = end.toUtc();
    if (s.isAfter(e)) {
      return TimelineFilter._(customStart: e, customEnd: s, exactTime: true);
    }
    return TimelineFilter._(customStart: s, customEnd: e, exactTime: true);
  }

  final int? year;
  final int? month;
  final DateTime? customStart;
  final DateTime? customEnd;
  final bool exactTime;

  bool get isActive =>
      year != null || (customStart != null && customEnd != null);

  bool get isCustomRange =>
      year == null && customStart != null && customEnd != null;

  /// 用于 `/videos` 接口的 `date` 参数（`'YYYY'` 或 `'YYYY-M'`），不限或自定义区间时返回 null。
  String? get videosApiDateParam {
    if (year == null) return null;
    if (month == null) return '$year';
    return '$year-$month';
  }

  /// 对应的 UTC 秒级闭区间 `[start, end]`，供 `/search` `{date: [start..end]}` 与本地兜底校验使用。
  ({int start, int end})? get epochRangeSeconds {
    if (year != null) {
      if (month != null) {
        final start = DateTime.utc(year!, month!, 1);
        final next = DateTime.utc(year!, month! + 1, 1);
        return (
          start: start.millisecondsSinceEpoch ~/ 1000,
          end: next.millisecondsSinceEpoch ~/ 1000 - 1,
        );
      }
      final start = DateTime.utc(year!, 1, 1);
      final next = DateTime.utc(year! + 1, 1, 1);
      return (
        start: start.millisecondsSinceEpoch ~/ 1000,
        end: next.millisecondsSinceEpoch ~/ 1000 - 1,
      );
    }
    if (customStart != null && customEnd != null) {
      if (exactTime) {
        return (
          start: customStart!.millisecondsSinceEpoch ~/ 1000,
          end: customEnd!.millisecondsSinceEpoch ~/ 1000,
        );
      }
      final start = DateTime.utc(
        customStart!.year,
        customStart!.month,
        customStart!.day,
      );
      final next = DateTime.utc(
        customEnd!.year,
        customEnd!.month,
        customEnd!.day + 1,
      );
      return (
        start: start.millisecondsSinceEpoch ~/ 1000,
        end: next.millisecondsSinceEpoch ~/ 1000 - 1,
      );
    }
    return null;
  }

  /// 组装 `/search` 花括号日期区间过滤块。
  String? get searchQueryBlock {
    final range = epochRangeSeconds;
    if (range == null) return null;
    return '{date: [${range.start}..${range.end}]}';
  }

  /// 判断视频的发布时间是否落在当前时间线条件内（缺失时间戳默认保留）。
  bool matchesVideo(VideoItem video) {
    final range = epochRangeSeconds;
    if (range == null || video.createdAt == null) return true;
    final seconds = video.createdAt!.toUtc().millisecondsSinceEpoch ~/ 1000;
    return seconds >= range.start && seconds <= range.end;
  }

  String get shortLabel {
    if (year != null) {
      return month != null ? '$year年$month月' : '$year年';
    }
    if (customStart != null && customEnd != null) {
      return '${customStart!.year}.${customStart!.month}.${customStart!.day}'
          '-${customEnd!.year}.${customEnd!.month}.${customEnd!.day}';
    }
    return '不限';
  }

  String get startDateLabel {
    if (customStart != null) {
      return '${customStart!.year}年${customStart!.month}月${customStart!.day}日';
    }
    if (year != null) {
      final m = month ?? 1;
      return '$year年$m月1日';
    }
    return '起始日期';
  }

  String get endDateLabel {
    if (customEnd != null) {
      return '${customEnd!.year}年${customEnd!.month}月${customEnd!.day}日';
    }
    if (year != null) {
      final m = month ?? 12;
      final lastDay = DateTime.utc(year!, m + 1, 0).day;
      return '$year年$m月$lastDay日';
    }
    return '结束日期';
  }

  static List<int> availableYears({int? nowYear, int startYear = 2010}) {
    final latest = nowYear ?? DateTime.now().year;
    if (latest < startYear) return <int>[latest];
    return <int>[
      for (var y = latest; y >= startYear; y--) y,
    ];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimelineFilter &&
        other.year == year &&
        other.month == month &&
        other.customStart == customStart &&
        other.customEnd == customEnd &&
        other.exactTime == exactTime;
  }

  @override
  int get hashCode =>
      Object.hash(year, month, customStart, customEnd, exactTime);
}
