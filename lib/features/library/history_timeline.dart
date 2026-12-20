import '../../core/constants/iwara_constants.dart';
import '../../data/models/user_library_models.dart';

class HistoryTimelineSection {
  const HistoryTimelineSection({
    required this.id,
    required this.label,
    required this.entries,
  });
  final String id, label;
  final List<WatchHistoryEntry> entries;
}

enum HistoryTimelineBucket {
  all('全部'),
  today('今天'),
  yesterday('昨天'),
  last7Days('近 7 天'),
  earlier('更早');

  const HistoryTimelineBucket(this.label);
  final String label;
}

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
String _pad(int n) => n.toString().padLeft(2, '0');
String _date(DateTime d) => '${d.year}-${_pad(d.month)}-${_pad(d.day)}';
String _short(DateTime d) => '${d.month}月${d.day}日';
List<WatchHistoryEntry> filterWatchHistory(
  List<WatchHistoryEntry> entries, {
  String query = '',
  HistoryTimelineBucket bucket = HistoryTimelineBucket.all,
  DateTime? now,
}) {
  final today = _day((now ?? DateTime.now()).toLocal());
  final tokens = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .toList();
  return entries.where((e) {
    final d = e.watchedAt.toLocal();
    final age = today.difference(_day(d)).inDays;
    final matches = switch (bucket) {
      HistoryTimelineBucket.all => true,
      HistoryTimelineBucket.today => age == 0,
      HistoryTimelineBucket.yesterday => age == 1,
      HistoryTimelineBucket.last7Days => age >= 0 && age < 7,
      HistoryTimelineBucket.earlier => age >= 7,
    };
    if (!matches || tokens.isEmpty) return matches;
    final text = [
      e.title,
      e.authorName,
      e.authorUsername,
      e.videoId,
      e.site.label,
      _date(d),
      _short(d),
    ].join(' ').toLowerCase();
    return tokens.every(text.contains);
  }).toList();
}

List<HistoryTimelineSection> groupHistoryByTimeline(
  List<WatchHistoryEntry> entries, {
  DateTime? now,
}) {
  final today = _day((now ?? DateTime.now()).toLocal());
  final groups = <String, List<WatchHistoryEntry>>{};
  for (final e
      in entries.toList()..sort((a, b) => b.watchedAt.compareTo(a.watchedAt))) {
    final d = e.watchedAt.toLocal();
    final label = switch (today.difference(_day(d)).inDays) {
      0 => '今天',
      1 => '昨天',
      >= 2 && <= 6 => '近 7 天',
      _ => d.year == today.year ? '${d.month}月' : '${d.year}年${d.month}月',
    };
    (groups[label] ??= []).add(e);
  }
  return [
    for (final g in groups.entries)
      HistoryTimelineSection(id: g.key, label: g.key, entries: g.value),
  ];
}

String formatHistoryWatchTime(DateTime watchedAt, {DateTime? now}) {
  final today = _day((now ?? DateTime.now()).toLocal()),
      d = watchedAt.toLocal();
  final time = '${_pad(d.hour)}:${_pad(d.minute)}';
  final age = today.difference(_day(d)).inDays;
  return age == 0 || age == 1
      ? time
      : '${today.year == d.year ? _short(d) : _date(d)} $time';
}
