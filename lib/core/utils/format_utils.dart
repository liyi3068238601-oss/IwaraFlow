import 'package:intl/intl.dart';

class FormatUtils {
  const FormatUtils._();

  static String formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    }
    if (count >= 10000) {
      return '${(count / 10000).toStringAsFixed(1)}万';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return count.toString();
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
    var value = bytes.toDouble();
    var unitIdx = 0;
    while (value >= 1024 && unitIdx < units.length - 1) {
      value /= 1024;
      unitIdx++;
    }
    final decimals = unitIdx == 0 ? 0 : (value >= 100 ? 0 : 1);
    return '${value.toStringAsFixed(decimals)} ${units[unitIdx]}';
  }

  static String formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '0 KB/s';
    return '${formatBytes(bytesPerSec.round())}/s';
  }

  static String formatDuration(Duration d) {
    final totalSeconds = d.inSeconds;
    if (totalSeconds < 0) return '00:00';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatSeconds(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    return formatDuration(Duration(seconds: seconds));
  }

  static String formatRelativeDate(DateTime? dt) {
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes}分钟前';
    if (diff.inDays < 1) return '${diff.inHours}小时前';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    return DateFormat('yyyy-MM-dd').format(dt.toLocal());
  }

  /// 时间线展示用日期：同年显示 `M月d日`，跨年显示 `yyyy-MM-dd` 便于辨识年份。
  static String formatTimelineDate(DateTime? dt, {DateTime? now}) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final ref = (now ?? DateTime.now()).toLocal();
    if (local.year == ref.year) {
      return '${local.month}月${local.day}日';
    }
    return DateFormat('yyyy-MM-dd').format(local);
  }
}
