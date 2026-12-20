import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:provider/provider.dart';

/// 通用 Iwara 用户头像组件：优先加载 `/image/avatar/...`，失败自动回退 `/image/original/...`。
class IwaraAvatar extends StatelessWidget {
  const IwaraAvatar({
    super.key,
    required this.user,
    this.radius = 20,
    this.headers,
    this.site,
    this.borderColor,
    this.borderWidth = 0,
  });

  final IwaraUser? user;
  final double radius;
  final Map<String, String>? headers;
  final IwaraSite? site;
  final Color? borderColor;
  final double borderWidth;

  Map<String, String> _resolveHeaders(BuildContext context) {
    if (headers != null) return headers!;
    try {
      return context.read<IwaraApiClient?>()?.cachedMediaHeaders(site: site) ??
          const <String, String>{};
    } catch (_) {
      return const <String, String>{};
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = radius * 2;
    final primaryUrl = user?.avatarUrl ?? '';
    final fallbackUrl = user?.avatarFallbackUrl ?? '';
    final mediaHeaders = _resolveHeaders(context);

    Widget placeholder() => CircleAvatar(
      radius: radius,
      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
      child: Icon(
        Icons.person_rounded,
        size: radius * 1.05,
        color: theme.colorScheme.primary,
      ),
    );

    Widget image;
    if (primaryUrl.isEmpty) {
      image = placeholder();
    } else {
      image = ClipOval(
        child: CachedNetworkImage(
          imageUrl: primaryUrl,
          httpHeaders: mediaHeaders,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, _) => placeholder(),
          errorWidget: (_, _, _) {
            if (fallbackUrl.isEmpty || fallbackUrl == primaryUrl) {
              return placeholder();
            }
            return CachedNetworkImage(
              imageUrl: fallbackUrl,
              httpHeaders: mediaHeaders,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => placeholder(),
              errorWidget: (_, _, _) => placeholder(),
            );
          },
        ),
      );
    }

    if (borderWidth <= 0 || borderColor == null) {
      return SizedBox.square(dimension: size, child: image);
    }

    return Container(
      width: size + borderWidth * 2,
      height: size + borderWidth * 2,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: borderColor,
      ),
      child: image,
    );
  }
}
