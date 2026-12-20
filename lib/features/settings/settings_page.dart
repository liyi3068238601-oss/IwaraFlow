import 'package:iwara_flow/data/services/app_update_service.dart';
import 'package:iwara_flow/features/update/update_dialog.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:iwara_flow/features/auth/login_page.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/search/widgets/blocklist_sheet.dart';
import 'package:iwara_flow/features/shared/widgets/iwara_brand_mark.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _editTextDialog({
    required BuildContext context,
    required String title,
    required String hint,
    required String initialValue,
    required Future<void> Function(String value) onSave,
    String? helperText,
  }) async {
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(hintText: hint),
            ),
            if (helperText != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(helperText, style: Theme.of(ctx).textTheme.bodySmall),
            ],
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: const Text('恢复默认/清空'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) {
      await onSave(result);
    }
  }

  Future<void> _syncTagDictionary(BuildContext context) async {
    final dict = context.read<TagDictionaryService>();
    final apiClient = context.read<IwaraApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = await dict.syncFromCommunityCdn(apiClient.rawDio);
      messenger.showSnackBar(
        SnackBar(content: Text('已同步社区标签词典：共收录 $count 个标签')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('同步标签词典失败：$e')));
    }
  }

  Future<void> _clearImageCache(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory(p.join(tempDir.path, 'libCachedImageData'));
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
    messenger.showSnackBar(const SnackBar(content: Text('已清理图片封面缓存')));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final updater = context.watch<AppUpdateService?>();
    final dict = context.watch<TagDictionaryService>();
    final blocklist = context.watch<BlocklistService>();
    final apiClient = context.read<IwaraApiClient>();
    final theme = Theme.of(context);

    return SakuraPage(
      header: [
        (
          height: kToolbarHeight,
          child: AppBar(
            primary: false,
            backgroundColor: Colors.transparent,
            leading: Navigator.of(context).canPop()
                ? IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  )
                : null,
            title: const Text('设置与隐私'),
          ),
        ),
      ],
      body: (insets) => ListView(
        padding: insets,
        children: <Widget>[
          _SectionTitle('Iwara 账号'),
          const AccountCard(),
          const AccountActions(),
          _SectionTitle('网络与数据源'),
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: const Text('当前站点'),
            subtitle: Text('${settings.site.label} (${settings.site.host})'),
            trailing: SegmentedButton<IwaraSite>(
              showSelectedIcon: false,
              segments: const <ButtonSegment<IwaraSite>>[
                ButtonSegment<IwaraSite>(
                  value: IwaraSite.main,
                  label: Text('主站'),
                ),
                ButtonSegment<IwaraSite>(
                  value: IwaraSite.ai,
                  label: Text('AI'),
                ),
              ],
              selected: <IwaraSite>{settings.site},
              onSelectionChanged: (sel) => settings.setSite(sel.first),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('自定义 API / 镜像地址'),
            subtitle: Text(
              settings.customApiBaseUrl.isEmpty
                  ? '默认 (${IwaraConstants.defaultApiBaseUrl})'
                  : settings.customApiBaseUrl,
            ),
            onTap: () => _editTextDialog(
              context: context,
              title: '设置自定义 API / 反代镜像源',
              hint: '例如 https://apiq.iwara.tv 或你的镜像地址',
              helperText: '留空恢复官方 apiq.iwara.tv',
              initialValue: settings.customApiBaseUrl,
              onSave: settings.setCustomApiBaseUrl,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.vpn_key_outlined),
            title: const Text('HTTP 代理地址'),
            subtitle: Text(
              settings.proxyAddress.isEmpty ? '未配置（直连）' : settings.proxyAddress,
            ),
            onTap: () => _editTextDialog(
              context: context,
              title: '设置 HTTP 代理',
              hint: '例如 127.0.0.1:7890',
              helperText: '支持本地局域网代理，留空使用系统直连',
              initialValue: settings.proxyAddress,
              onSave: settings.setProxyAddress,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: const Text('浏览器验证与会话同步'),
            subtitle: const Text('遇到 Cloudflare 检查时手动打开网页并同步 Cookie'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => const BrowserVerifyPage(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.cookie_outlined),
            title: const Text('清除已保存的会话 Cookie'),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              await apiClient.clearCookies();
              messenger.showSnackBar(
                const SnackBar(content: Text('已清除会话 Cookie')),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.security_rounded),
            title: const Text('X-Version 签名盐值（高级）'),
            subtitle: Text(settings.xVersionSalt),
            onTap: () => _editTextDialog(
              context: context,
              title: '覆盖 X-Version 盐值',
              hint: IwaraConstants.defaultXVersionSalt,
              helperText: '仅当官网更新签名盐值且尚无新版本时手动调整',
              initialValue: settings.xVersionSalt,
              onSave: settings.setXVersionSalt,
            ),
          ),

          const Divider(),
          _SectionTitle('内容过滤与中文标签词典'),
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: const Text('默认内容分级'),
            trailing: DropdownButton<ContentRating>(
              value: settings.defaultRating,
              underline: const SizedBox.shrink(),
              items: ContentRating.values
                  .map(
                    (r) => DropdownMenuItem<ContentRating>(
                      value: r,
                      child: Text(r.label),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) settings.setDefaultRating(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.block_rounded),
            title: const Text('关键词 / 标签 / 作者屏蔽'),
            subtitle: Text('当前共 ${blocklist.rules.length} 条屏蔽规则'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showBlocklistSheet(context),
          ),
          ListTile(
            leading: const Icon(Icons.translate_rounded),
            title: const Text('同步社区中英标签词典'),
            subtitle: Text(
              '当前已收录 ${dict.count} 个标签'
              '${settings.tagDictSyncedAt != null ? ' · 更新于 ${FormatUtils.formatRelativeDate(settings.tagDictSyncedAt)}' : ' · 内置离线版'}',
            ),
            trailing: dict.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_download_outlined),
            onTap: dict.isSyncing ? null : () => _syncTagDictionary(context),
          ),

          const Divider(),
          _SectionTitle('播放、下载与外观'),
          ListTile(
            leading: const Icon(Icons.hd_outlined),
            title: const Text('默认播放画质'),
            trailing: DropdownButton<String>(
              value:
                  const <String>[
                    'Source',
                    '720',
                    '540',
                    '360',
                  ].contains(settings.defaultQuality)
                  ? settings.defaultQuality
                  : 'Source',
              underline: const SizedBox.shrink(),
              items: const <String>['Source', '720', '540', '360']
                  .map(
                    (q) => DropdownMenuItem<String>(value: q, child: Text(q)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) settings.setDefaultQuality(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.speed_rounded),
            title: const Text('默认播放倍速'),
            trailing: DropdownButton<double>(
              value:
                  const <double>[
                    1.0,
                    1.25,
                    1.5,
                    2.0,
                  ].contains(settings.defaultPlaybackSpeed)
                  ? settings.defaultPlaybackSpeed
                  : 1.0,
              underline: const SizedBox.shrink(),
              items: const <double>[1.0, 1.25, 1.5, 2.0]
                  .map(
                    (s) => DropdownMenuItem<double>(
                      value: s,
                      child: Text('${s}x'),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) settings.setDefaultPlaybackSpeed(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.downloading_rounded),
            title: const Text('最大同时下载数'),
            trailing: DropdownButton<int>(
              value: settings.maxConcurrentDownloads,
              underline: const SizedBox.shrink(),
              items: const <int>[1, 2, 3, 4]
                  .map(
                    (n) =>
                        DropdownMenuItem<int>(value: n, child: Text('$n 个任务')),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) settings.setMaxConcurrentDownloads(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('主题模式'),
            trailing: DropdownButton<ThemeMode>(
              value: settings.themeMode,
              underline: const SizedBox.shrink(),
              items: const <DropdownMenuItem<ThemeMode>>[
                DropdownMenuItem<ThemeMode>(
                  value: ThemeMode.dark,
                  child: Text('深色影院'),
                ),
                DropdownMenuItem<ThemeMode>(
                  value: ThemeMode.light,
                  child: Text('浅色'),
                ),
                DropdownMenuItem<ThemeMode>(
                  value: ThemeMode.system,
                  child: Text('跟随系统'),
                ),
              ],
              onChanged: (v) {
                if (v != null) settings.setThemeMode(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('清理封面图片缓存'),
            onTap: () => _clearImageCache(context),
          ),
          _SectionTitle('关于与软件更新'),
          ListTile(
            leading: Badge(
              isLabelVisible: updater?.hasAvailableUpdate ?? false,
              child: const Icon(Icons.system_update),
            ),
            title: const Text('检查更新'),
            subtitle: Text(
              '当前版本 v${updater?.currentVersion ?? IwaraConstants.appVersion}',
            ),
            onTap: updater == null || updater.isChecking
                ? null
                : () async {
                    final result = await updater.checkForUpdate();
                    if (!context.mounted) return;
                    if (result.outcome == UpdateCheckOutcome.updateAvailable) {
                      await showAppUpdateDialog(
                        context,
                        result.release!,
                        service: updater,
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            result.message ??
                                (result.outcome == UpdateCheckOutcome.noRelease
                                    ? '暂无已发布版本'
                                    : '当前已是最新版本 (v${updater.currentVersion})'),
                          ),
                        ),
                      );
                    }
                  },
          ),
          ListTile(
            leading: const Icon(Icons.code),
            title: const Text('GitHub 开源仓库'),
            onTap: () => launchUrl(
              Uri.parse(IwaraConstants.githubRepoUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Row(
              children: <Widget>[
                const IwaraBrandMark.tile(size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'IwaraFlow · 轻量化开源第三方客户端',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
