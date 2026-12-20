import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';

/// Iwara 视频流解析 `X-Version` 签名与 URL 生命周期辅助工具。
class XVersionSigner {
  const XVersionSigner._();

  /// 根据 `fileUrl` 末段 UUID、`expires` 查询参数与盐值计算 `X-Version` SHA-1 摘要。
  static String calculate(
    String fileUrl, {
    String salt = IwaraConstants.defaultXVersionSalt,
  }) {
    final uri = Uri.parse(fileUrl);
    final expires = uri.queryParameters['expires'];
    if (expires == null || expires.isEmpty) {
      throw ArgumentError('fileUrl 缺少 expires 参数: $fileUrl');
    }

    final nonEmptySegments =
        uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
    if (nonEmptySegments.isEmpty) {
      throw ArgumentError('fileUrl 路径无效，无法提取文件 UUID: $fileUrl');
    }

    final uuid = nonEmptySegments.last;
    final payload = '${uuid}_${expires}_$salt';
    return sha1.convert(utf8.encode(payload)).toString();
  }

  /// 将 `//files.iwara.tv/...` 等协议相对 URL 规范化为 HTTPS URL。
  static String normalizeUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (trimmed.startsWith('//')) {
      return 'https:$trimmed';
    }
    return trimmed;
  }

  /// 判断带 `expires` 时间戳的签名直链是否已过期或临近过期。
  static bool isUrlExpired(
    String url, {
    Duration safetyBuffer = const Duration(seconds: 60),
    DateTime? now,
  }) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return true;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      return true;
    }

    final expiresRaw = uri.queryParameters['expires'];
    if (expiresRaw == null || expiresRaw.isEmpty) {
      return false;
    }

    final expiresEpochSeconds = int.tryParse(expiresRaw);
    if (expiresEpochSeconds == null) {
      return false;
    }

    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
      expiresEpochSeconds * 1000,
      isUtc: true,
    );
    final threshold = (now ?? DateTime.now()).toUtc().add(safetyBuffer);
    return !expiresAt.isAfter(threshold);
  }
}
