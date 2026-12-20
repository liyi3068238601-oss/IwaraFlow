import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/player/widgets/gesture_video_player.dart';
import 'package:provider/provider.dart';

class LocalPlayerPage extends StatelessWidget {
  const LocalPlayerPage({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore>();
    final dict = context.watch<TagDictionaryService>();
    final theme = Theme.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: Column(
          children: <Widget>[
            Container(
              width: double.infinity,
              color: Colors.black,
              child: SafeArea(
                bottom: false,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: GestureVideoPlayer(
                    title: task.title,
                    localFilePath: task.savePath,
                    initialSpeed: settings.defaultPlaybackSpeed,
                    onBack: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Text(
                    task.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: <Widget>[
                      Chip(
                        avatar: const Icon(Icons.offline_pin_rounded, size: 16),
                        label: const Text('本地离线播放'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text(task.quality),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text(FormatUtils.formatBytes(task.totalBytes)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '作者：${task.authorName}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (task.tags.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: task.tags.map((id) {
                        final zh = dict.translate(id);
                        return Chip(
                          label: Text('# ${zh != id ? '$zh ($id)' : id}'),
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
