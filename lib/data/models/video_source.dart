import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/x_version_signer.dart';

class VideoSource {
  const VideoSource({
    required this.id,
    required this.name,
    required this.viewUrl,
    required this.downloadUrl,
    this.type,
  });

  final String id;
  final String name;
  final String viewUrl;
  final String downloadUrl;
  final String? type;

  String get preferredPlayUrl => viewUrl.isNotEmpty ? viewUrl : downloadUrl;

  String get preferredDownloadUrl =>
      downloadUrl.isNotEmpty ? downloadUrl : viewUrl;

  factory VideoSource.fromJson(Map<String, dynamic> json) {
    final src = json['src'];
    String rawView = '';
    String rawDownload = '';
    if (src is Map<String, dynamic>) {
      rawView = XVersionSigner.normalizeUrl(src['view']?.toString());
      rawDownload = XVersionSigner.normalizeUrl(src['download']?.toString());
    }
    return VideoSource(
      id: json['id']?.toString() ?? '',
      name: (json['name']?.toString() ?? 'unknown').trim(),
      viewUrl: rawView,
      downloadUrl: rawDownload,
      type: json['type']?.toString(),
    );
  }
}

/// 按清晰度优先级排序（Source > 720 > 540 > 360 > 其他 > preview）。
List<VideoSource> sortSourcesByQuality(List<VideoSource> sources) {
  int rankOf(String qualityName) {
    final lower = qualityName.trim().toLowerCase();
    for (var i = 0; i < IwaraConstants.qualityPriority.length; i++) {
      if (IwaraConstants.qualityPriority[i].toLowerCase() == lower) {
        // 将未知分辨率排在 preview 之前、360 之后。
        if (lower == 'preview') return IwaraConstants.qualityPriority.length + 1;
        return i;
      }
    }
    return IwaraConstants.qualityPriority.length;
  }

  final sorted = List<VideoSource>.from(sources);
  sorted.sort((a, b) => rankOf(a.name).compareTo(rankOf(b.name)));
  return sorted;
}
