import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/player/local_player_page.dart';
import 'package:iwara_flow/features/shared/widgets/sakura_glass.dart';
import 'package:provider/provider.dart';

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  String _libraryFilter = '';

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<DownloadManager>();
    final dict = context.watch<TagDictionaryService>();

    final queueTasks = manager.activeQueueTasks;
    final completedTasks = manager.completedTasks.where((t) {
      final q = _libraryFilter.trim().toLowerCase();
      if (q.isEmpty) return true;
      if (t.title.toLowerCase().contains(q)) return true;
      if (t.authorName.toLowerCase().contains(q)) return true;
      for (final tag in t.tags) {
        if (tag.toLowerCase().contains(q)) return true;
        if (dict.translate(tag).toLowerCase().contains(q)) return true;
      }
      return false;
    }).toList();

    return DefaultTabController(
      length: 2,
      child: SakuraPage(
        header: [
          (
            height: kToolbarHeight,
            child: AppBar(
              primary: false,
              backgroundColor: Colors.transparent,
              title: const Text('离线与本地库'),
            ),
          ),
          (
            height: 48,
            child: TabBar(
              tabs: <Widget>[
                Tab(text: '下载队列 (${queueTasks.length})'),
                Tab(text: '本地视频库 (${manager.completedTasks.length})'),
              ],
            ),
          ),
        ],
        body: (insets) => TabBarView(
          children: <Widget>[
            _QueueTab(tasks: queueTasks, insets: insets),
            _LocalLibraryTab(
              insets: insets,
              tasks: completedTasks,
              totalCount: manager.completedTasks.length,
              totalBytes: manager.totalLocalStorageBytes,
              onFilterChanged: (v) => setState(() => _libraryFilter = v),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueTab extends StatelessWidget {
  const _QueueTab({required this.tasks, required this.insets});
  final EdgeInsets insets;

  final List<DownloadTask> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Center(child: Text('暂无进行中或等待中的下载任务\n可在视频详情页点击「离线下载」添加'));
    }

    final manager = context.read<DownloadManager>();
    final headers =
        context.read<IwaraApiClient?>()?.cachedMediaHeaders() ??
        const <String, String>{};
    final theme = Theme.of(context);

    return ListView.separated(
      padding: const EdgeInsets.all(12) + insets,
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final task = tasks[index];
        final isRunning = task.status.isActive;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _ThumbBox(url: task.thumbnailUrl, headers: headers),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: <Widget>[
                              _MiniTag(task.quality),
                              _MiniTag(task.status.label),
                              if (task.status == DownloadStatus.downloading &&
                                  task.speedBytesPerSec > 0)
                                _MiniTag(
                                  FormatUtils.formatSpeed(
                                    task.speedBytesPerSec,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isRunning ? '暂停' : '继续/重试',
                      icon: Icon(
                        isRunning
                            ? Icons.pause_circle_outline_rounded
                            : Icons.play_circle_outline_rounded,
                      ),
                      onPressed: () {
                        if (isRunning) {
                          manager.pauseTask(task.id);
                        } else {
                          manager.resumeTask(task.id);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: '取消并删除',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => manager.cancelAndDeleteTask(task.id),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value:
                      (task.status == DownloadStatus.fetchingUrl ||
                          (task.status == DownloadStatus.downloading &&
                              task.totalBytes <= 0))
                      ? null
                      : task.progress,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Text(
                      task.totalBytes > 0
                          ? '${FormatUtils.formatBytes(task.downloadedBytes)} / '
                                '${FormatUtils.formatBytes(task.totalBytes)}'
                          : FormatUtils.formatBytes(task.downloadedBytes),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    if (task.totalBytes > 0)
                      Text(
                        '${(task.progress * 100).toStringAsFixed(1)}%',
                        style: theme.textTheme.labelSmall,
                      ),
                  ],
                ),
                if (task.errorMessage != null &&
                    task.errorMessage!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    task.errorMessage!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LocalLibraryTab extends StatelessWidget {
  final EdgeInsets insets;
  const _LocalLibraryTab({
    required this.insets,
    required this.tasks,
    required this.totalCount,
    required this.totalBytes,
    required this.onFilterChanged,
  });

  final List<DownloadTask> tasks;
  final int totalCount;
  final int totalBytes;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final manager = context.read<DownloadManager>();
    final headers =
        context.read<IwaraApiClient?>()?.cachedMediaHeaders() ??
        const <String, String>{};
    final theme = Theme.of(context);

    return Column(
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(12, 12 + insets.top, 12, 6),
          child: Column(
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.folder_zip_outlined,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 10),
                    Text('已缓存 $totalCount 部视频'),
                    const Spacer(),
                    Text(
                      '占用 ${FormatUtils.formatBytes(totalBytes)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                onChanged: onFilterChanged,
                decoration: const InputDecoration(
                  hintText: '搜索本地视频标题、作者或标签...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: tasks.isEmpty
              ? const Center(child: Text('本地视频库暂无内容'))
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + insets.bottom),
                  itemCount: tasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    final exists = File(task.savePath).existsSync();
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => LocalPlayerPage(task: task),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: <Widget>[
                              _ThumbBox(
                                url: task.thumbnailUrl,
                                headers: headers,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      task.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${task.authorName} · ${task.quality} · '
                                      '${FormatUtils.formatBytes(task.totalBytes)}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                    if (!exists)
                                      Text(
                                        '文件已从存储中移除',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: theme.colorScheme.error,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: '删除本地文件',
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () =>
                                    _confirmDelete(context, manager, task),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DownloadManager manager,
    DownloadTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除离线视频'),
        content: Text('确定删除「${task.title}」的本地文件吗？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await manager.cancelAndDeleteTask(task.id);
    }
  }
}

class _ThumbBox extends StatelessWidget {
  const _ThumbBox({required this.url, required this.headers});

  final String url;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 108,
        height: 62,
        child: url.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url,
                httpHeaders: headers,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: Colors.white10,
                  child: const Icon(Icons.movie_outlined),
                ),
              )
            : Container(
                color: Colors.white10,
                child: const Icon(Icons.movie_outlined),
              ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
