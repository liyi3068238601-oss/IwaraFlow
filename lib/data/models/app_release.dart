import '../../core/constants/iwara_constants.dart';

String _normalize(String v) => v.trim().replaceFirst(RegExp(r'^[vV]'), '');
int compareSemanticVersions(String a, String b) {
  final pattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:-([\w.-]+))?(?:\+([\w.-]+))?$',
  );
  final x = pattern.firstMatch(_normalize(a)),
      y = pattern.firstMatch(_normalize(b));
  if (x == null || y == null) throw const FormatException('无效版本号');
  for (var i = 1; i <= 3; i++) {
    final c = int.parse(x[i]!).compareTo(int.parse(y[i]!));
    if (c != 0) return c;
  }
  if (x[4] != y[4]) {
    if (x[4] == null) return 1;
    if (y[4] == null) return -1;
    final l = x[4]!.split('.'), r = y[4]!.split('.');
    for (var i = 0; i < l.length && i < r.length; i++) {
      if (l[i] == r[i]) continue;
      final m = int.tryParse(l[i]), n = int.tryParse(r[i]);
      return m == null
          ? (n == null ? l[i].compareTo(r[i]) : 1)
          : n == null
          ? -1
          : m.compareTo(n);
    }
    return l.length.compareTo(r.length);
  }
  return (int.tryParse(x[5] ?? '') ?? 0).compareTo(
    int.tryParse(y[5] ?? '') ?? 0,
  );
}

bool isNewerVersion({
  required String remoteVersion,
  required String currentVersion,
  int? currentBuildNumber,
}) =>
    compareSemanticVersions(
      remoteVersion,
      currentBuildNumber == null || currentVersion.contains('+')
          ? currentVersion
          : '$currentVersion+$currentBuildNumber',
    ) >
    0;

class AppReleaseInfo {
  const AppReleaseInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.body,
    required this.htmlUrl,
    this.publishedAt,
    this.assetName,
    this.downloadUrl,
    this.assetSizeBytes,
    this.sha256,
  });
  final String tagName, version, title, body, htmlUrl;
  final DateTime? publishedAt;
  final String? assetName, downloadUrl, sha256;
  final int? assetSizeBytes;
  factory AppReleaseInfo.fromGitHubJson(
    Map<String, dynamic> json, {
    String? preferredAbi,
  }) {
    final tag = json['tag_name'] as String;
    Map? best;
    var score = -1;
    for (final a in (json['assets'] as List? ?? []).whereType<Map>()) {
      final name = a['name'].toString().toLowerCase();
      if (!name.endsWith('.apk') || a['browser_download_url'] == null) continue;
      final rank =
          preferredAbi != null &&
              (name.contains(preferredAbi) ||
                  preferredAbi == 'arm64-v8a' && name.contains('arm64'))
          ? 5
          : name.contains('universal')
          ? 4
          : name.contains('x86')
          ? 0
          : name.contains('arm')
          ? 2
          : 3;
      if (rank > score) {
        best = a;
        score = rank;
      }
    }
    final digest = best?['digest']?.toString();
    return AppReleaseInfo(
      tagName: tag,
      version: _normalize(tag),
      title: json['name'] ?? tag,
      body: json['body'] ?? '',
      htmlUrl:
          json['html_url'] ?? '${IwaraConstants.githubRepoUrl}/releases/latest',
      publishedAt: DateTime.tryParse(json['published_at'] ?? '')?.toLocal(),
      assetName: best?['name'],
      downloadUrl: best?['browser_download_url'],
      assetSizeBytes: best?['size'],
      sha256: digest != null && digest.startsWith('sha256:')
          ? digest.substring(7).toLowerCase()
          : null,
    );
  }
}
