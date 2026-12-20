import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/video_source.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/player/video_detail_controller.dart';
import 'package:iwara_flow/features/player/widgets/gesture_video_player.dart';
import 'package:iwara_flow/features/settings/browser_verify_page.dart';
import 'package:iwara_flow/features/shared/widgets/cloudflare_recovery_card.dart';
import 'package:iwara_flow/features/shared/widgets/video_card.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class VideoDetailPage extends StatefulWidget {
  const VideoDetailPage({
    super.key,
    required this.video,
    required this.site,
    this.onTagSelected,
  });

  final VideoItem video;
  final IwaraSite site;
  final void Function(String tagId)? onTagSelected;

  @override
  State<VideoDetailPage> createState() => _VideoDetailPageState();
}

class _VideoDetailPageState extends State<VideoDetailPage> {
  late final VideoDetailController _controller;
  bool _descExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoDetailController(
      initialVideo: widget.video,
      site: widget.site,
      apiClient: context.read<IwaraApiClient>(),
    )..load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openBrowserVerify() async {
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const BrowserVerifyPage()),
    );
    if (verified == true && mounted) {
      await _controller.load();
    }
  }

  void _showDownloadPicker(BuildContext context) {
    final sources = _controller.sources;
    if (sources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前没有可下载的直链清晰度')),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ListTile(
              title: Text(
                '选择下载清晰度',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('支持后台暂停与断点续传'),
            ),
            ...sources.map(
              (VideoSource src) => ListTile(
                leading: const Icon(Icons.download_rounded),
                title: Text(src.name),
                subtitle: Text(src.type ?? 'video/mp4'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await context.read<DownloadManager>().enqueueVideo(
                        _controller.video,
                        src,
                        site: widget.site,
                      );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('已加入下载队列（${src.name}）')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _blockAuthor(BuildContext context, IwaraUser author) async {
    final value = author.username.trim().isNotEmpty
        ? author.username.trim()
        : author.displayName;
    if (value.isEmpty) return;
    await context.read<BlocklistService>().addRule(BlockRuleType.author, value);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已屏蔽作者：$value')),
    );
  }

  Future<void> _blockTag(BuildContext context, String tagId) async {
    await context.read<BlocklistService>().addRule(BlockRuleType.tag, tagId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已屏蔽标签：$tagId')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore>();
    final dict = context.watch<TagDictionaryService>();
    final blocklist = context.watch<BlocklistService>();
    final theme = Theme.of(context);

    return ChangeNotifierProvider<VideoDetailController>.value(
      value: _controller,
      child: Consumer<VideoDetailController>(
        builder: (context, controller, _) {
          final video = controller.video;
          final visibleRelated =
              blocklist.filterVideos(controller.relatedVideos).visible;

          return Scaffold(
            body: SafeArea(
              child: Column(
                children: <Widget>[
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: _buildPlayerArea(context, controller, settings),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Material(
                            color: Colors.black54,
                            shape: const CircleBorder(),
                            child: IconButton(
                              color: Colors.white,
                              icon: const Icon(Icons.arrow_back_rounded),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: controller.isLoading && controller.sources.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : controller.errorMessage != null &&
                                controller.sources.isEmpty &&
                                !video.isExternalVideo
                            ? CloudflareRecoveryCard(
                                isCloudflare: controller.isCloudflareError,
                                message: controller.errorMessage!,
                                onRetry: controller.load,
                                onOpenBrowserVerify: _openBrowserVerify,
                                onOpenSettings: () => Navigator.of(context).pop(),
                              )
                            : ListView(
                                padding: const EdgeInsets.all(14),
                                children: <Widget>[
                                  Text(
                                    video.displayTitle,
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        FormatUtils.formatCount(video.numViews),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const SizedBox(width: 14),
                                      Icon(
                                        Icons.favorite_rounded,
                                        size: 15,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        FormatUtils.formatCount(video.numLikes),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const SizedBox(width: 14),
                                      if (video.createdAt != null)
                                        Text(
                                          FormatUtils.formatRelativeDate(
                                            video.createdAt,
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  if (video.user != null)
                                    _AuthorBar(
                                      author: video.user!,
                                      headers: controller.mediaHeaders,
                                      onBlockAuthor: () =>
                                          _blockAuthor(context, video.user!),
                                    ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      if (!video.isExternalVideo)
                                        FilledButton.icon(
                                          onPressed: () =>
                                              _showDownloadPicker(context),
                                          icon: const Icon(
                                            Icons.download_rounded,
                                          ),
                                          label: const Text('离线下载'),
                                        ),
                                      OutlinedButton.icon(
                                        onPressed: () => _openExternalUrl(
                                          '${widget.site.baseUrl}/video/${video.id}',
                                        ),
                                        icon: const Icon(
                                          Icons.open_in_new_rounded,
                                        ),
                                        label: const Text('原站打开'),
                                      ),
                                    ],
                                  ),
                                  if (video.tags.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 16),
                                    Text(
                                      '标签（点击搜同款，长按屏蔽）',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: video.tags.map((tag) {
                                        final zh = dict.translate(tag.id);
                                        final label = zh != tag.id
                                            ? '$zh (${tag.id})'
                                            : tag.id;
                                        return GestureDetector(
                                          onLongPress: () =>
                                              _blockTag(context, tag.id),
                                          child: ActionChip(
                                            label: Text('# $label'),
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => widget
                                                .onTagSelected
                                                ?.call(tag.id),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                  if ((video.body ?? '').trim().isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 16),
                                    InkWell(
                                      onTap: () => setState(
                                        () => _descExpanded = !_descExpanded,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              video.body!.trim(),
                                              maxLines: _descExpanded ? 50 : 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _descExpanded ? '收起简介' : '展开简介',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color:
                                                    theme.colorScheme.secondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (visibleRelated.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 20),
                                    Text(
                                      '相关推荐',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        mainAxisSpacing: 12,
                                        crossAxisSpacing: 12,
                                        childAspectRatio: 0.96,
                                      ),
                                      itemCount: visibleRelated.length,
                                      itemBuilder: (ctx, i) {
                                        final item = visibleRelated[i];
                                        return VideoCard(
                                          video: item,
                                          onTap: () {
                                            Navigator.of(context).pushReplacement(
                                              MaterialPageRoute<void>(
                                                builder: (_) => VideoDetailPage(
                                                  video: item,
                                                  site: widget.site,
                                                  onTagSelected:
                                                      widget.onTagSelected,
                                                ),
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPlayerArea(
    BuildContext context,
    VideoDetailController controller,
    SettingsStore settings,
  ) {
    final video = controller.video;
    if (video.isExternalVideo) {
      return Container(
        color: Colors.black,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.link_rounded, color: Colors.white70, size: 36),
            const SizedBox(height: 8),
            Text(
              '该视频为外链嵌入播放',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => _openExternalUrl(video.embedUrl!),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('在外部应用打开'),
            ),
          ],
        ),
      );
    }

    if (controller.sources.isEmpty) {
      return Container(
        color: Colors.black,
        child: Center(
          child: controller.isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : const Icon(
                  Icons.play_disabled_rounded,
                  color: Colors.white38,
                  size: 40,
                ),
        ),
      );
    }

    return GestureVideoPlayer(
      title: video.displayTitle,
      sources: controller.sources,
      mediaHeaders: controller.mediaHeaders,
      initialQuality: settings.defaultQuality,
      initialSpeed: settings.defaultPlaybackSpeed,
      onRequestFreshSources: controller.refreshSources,
    );
  }
}

class _AuthorBar extends StatelessWidget {
  const _AuthorBar({
    required this.author,
    required this.headers,
    required this.onBlockAuthor,
  });

  final IwaraUser author;
  final Map<String, String> headers;
  final VoidCallback onBlockAuthor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          if (author.avatarUrl.isNotEmpty)
            ClipOval(
              child: CachedNetworkImage(
                imageUrl: author.avatarUrl,
                httpHeaders: headers,
                width: 36,
                height: 36,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const CircleAvatar(
                  radius: 18,
                  child: Icon(Icons.person),
                ),
              ),
            )
          else
            const CircleAvatar(radius: 18, child: Icon(Icons.person)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  author.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (author.username.isNotEmpty)
                  Text(
                    '@${author.username}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onBlockAuthor,
            icon: const Icon(Icons.block_rounded, size: 16),
            label: const Text('屏蔽作者'),
          ),
        ],
      ),
    );
  }
}
