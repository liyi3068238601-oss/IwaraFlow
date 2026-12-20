import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/app_release.dart';
import '../../data/services/app_update_service.dart';
import '../shared/widgets/linkified_text.dart';

Future<void> checkStartupUpdate(BuildContext context) async {
  final service = context.read<AppUpdateService?>();
  if (service == null) return;
  final result = await service.checkForUpdate(silent: true);
  if (context.mounted &&
      result.outcome == UpdateCheckOutcome.updateAvailable &&
      result.release != null) {
    await showAppUpdateDialog(context, result.release!, service: service);
  }
}

String _size(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} MB';
Future<void> showAppUpdateDialog(
  BuildContext context,
  AppReleaseInfo release, {
  AppUpdateService? service,
}) async {
  final updater = service ?? context.read<AppUpdateService>();
  String? path, tip;
  bool failed = false;
  void open() => launchUrl(
    Uri.parse(release.htmlUrl),
    mode: LaunchMode.externalApplication,
  );
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        Future<void> install() async {
          path ??= await updater.downloadApk(release);
          if (path == null || !ctx.mounted) return;
          final status = await updater.installDownloadedApk(path!);
          if (!ctx.mounted) return;
          if (status == ApkInstallStatus.started) {
            Navigator.pop(ctx);
            return;
          }
          refresh(() {
            failed = status != ApkInstallStatus.needsPermission;
            tip = failed ? '无法启动安装程序' : '请允许此应用安装未知来源的应用，返回后点击「重新安装」。';
          });
        }

        return ListenableBuilder(
          listenable: updater,
          builder: (ctx, _) {
            final busy = updater.isDownloading;
            final progress = updater.downloadProgress;
            return PopScope(
              canPop: !busy,
              child: AlertDialog(
                title: const Text('发现新版本'),
                content: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Chip(
                        label: Text(
                          'v${updater.currentVersion} → v${release.version}',
                        ),
                      ),
                      Text(
                        [
                          if (release.publishedAt != null)
                            release.publishedAt.toString().split(' ').first,
                          if (release.assetSizeBytes != null)
                            _size(release.assetSizeBytes!),
                        ].join(' · '),
                      ),
                      const SizedBox(height: 12),
                      LinkifiedSelectableText(
                        text: release.body.isEmpty
                            ? release.title
                            : release.body,
                      ),
                      if (busy) ...[
                        LinearProgressIndicator(value: progress),
                        Text(
                          '${_size(updater.downloadedBytes)} / ${progress == null ? "未知" : _size(updater.totalBytes)} ${progress == null ? "" : "${(progress * 100).round()}%"}',
                        ),
                      ],
                      if (tip != null || updater.lastError != null)
                        Text(tip ?? updater.lastError!),
                    ],
                  ),
                ),
                actions: busy
                    ? [
                        TextButton(
                          onPressed: updater.cancelDownload,
                          child: const Text('取消下载'),
                        ),
                      ]
                    : [
                        TextButton(
                          onPressed: () async {
                            await updater.ignoreRelease(release);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('忽略此版本'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('暂不更新'),
                        ),
                        if (updater.canInstall &&
                            release.downloadUrl != null) ...[
                          TextButton(
                            onPressed: open,
                            child: Text(
                              failed ? '在浏览器中打开 Release 页面' : '前往 GitHub',
                            ),
                          ),
                          FilledButton(
                            onPressed: install,
                            child: Text(path == null ? '下载并更新' : '重新安装'),
                          ),
                        ] else
                          FilledButton(
                            onPressed: open,
                            child: const Text('前往下载'),
                          ),
                      ],
              ),
            );
          },
        );
      },
    ),
  );
}
