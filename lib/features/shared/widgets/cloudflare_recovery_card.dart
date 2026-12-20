import 'package:flutter/material.dart';

/// 当触发 Cloudflare 验证或网络异常时展示的恢复卡片，引导用户手动打开内置浏览器验证或配置镜像/代理。
class CloudflareRecoveryCard extends StatelessWidget {
  const CloudflareRecoveryCard({
    super.key,
    required this.isCloudflare,
    required this.message,
    required this.onRetry,
    required this.onOpenBrowserVerify,
    required this.onOpenSettings,
  });

  final bool isCloudflare;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onOpenBrowserVerify;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isCloudflare ? Icons.verified_user_outlined : Icons.wifi_off_rounded,
                  size: 46,
                  color: isCloudflare
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.error,
                ),
                const SizedBox(height: 14),
                Text(
                  isCloudflare ? '需要完成浏览器安全检查' : '加载失败',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: isCloudflare
                      ? <Widget>[
                          FilledButton.icon(
                            onPressed: onOpenBrowserVerify,
                            icon: const Icon(Icons.public_rounded),
                            label: const Text('浏览器验证'),
                          ),
                          OutlinedButton.icon(
                            onPressed: onOpenSettings,
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('配置镜像/代理'),
                          ),
                          TextButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('重试'),
                          ),
                        ]
                      : <Widget>[
                          FilledButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('重试'),
                          ),
                          OutlinedButton.icon(
                            onPressed: onOpenBrowserVerify,
                            icon: const Icon(Icons.public_rounded),
                            label: const Text('浏览器验证'),
                          ),
                          TextButton.icon(
                            onPressed: onOpenSettings,
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('配置镜像/代理'),
                          ),
                        ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
