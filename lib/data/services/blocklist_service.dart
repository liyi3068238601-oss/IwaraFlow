import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/image_post.dart';

/// 本地内容屏蔽规则服务（关键词 / 标签 / 作者）。
class BlocklistService extends ChangeNotifier {
  BlocklistService(this._store);

  final BlockRuleStore _store;
  final List<BlockRule> _rules = <BlockRule>[];
  bool _loaded = false;

  List<BlockRule> get rules => List<BlockRule>.unmodifiable(_rules);
  bool get isLoaded => _loaded;

  Future<void> init() async {
    if (_loaded) return;
    final loaded = await _store.loadAll();
    _rules
      ..clear()
      ..addAll(loaded);
    _loaded = true;
    notifyListeners();
  }

  Future<bool> addRule(BlockRuleType type, String rawValue) async {
    final normalized = rawValue.trim();
    if (normalized.isEmpty) return false;

    final lower = normalized.toLowerCase();
    final exists = _rules.any(
      (r) => r.type == type && r.value.trim().toLowerCase() == lower,
    );
    if (exists) return false;

    final now = DateTime.now();
    final rule = BlockRule(
      id: '${type.name}_${now.microsecondsSinceEpoch}_$lower',
      type: type,
      value: normalized,
      createdAt: now,
    );

    _rules.insert(0, rule);
    await _store.upsert(rule);
    notifyListeners();
    return true;
  }

  Future<void> removeRule(String id) async {
    _rules.removeWhere((r) => r.id == id);
    await _store.delete(id);
    notifyListeners();
  }

  bool isBlocked(VideoItem video) {
    return _matches(video.title, video.body, video.tags, video.user);
  }

  ({List<ImagePostItem> visible, int hiddenCount}) filterImages(
    List<ImagePostItem> images,
  ) {
    final visible = images
        .where((item) => !_matches(item.title, item.body, item.tags, item.user))
        .toList();
    return (visible: visible, hiddenCount: images.length - visible.length);
  }

  bool _matches(
    String? title,
    String? body,
    List<TagItem> tags,
    IwaraUser? user,
  ) {
    if (_rules.isEmpty) return false;

    final titleLower = (title ?? '').toLowerCase();
    final bodyLower = (body ?? '').toLowerCase();
    final tagIdsLower = tags.map((t) => t.id.trim().toLowerCase()).toSet();

    final authorCandidates = <String>{
      if ((user?.id ?? '').trim().isNotEmpty) user!.id.trim().toLowerCase(),
      if ((user?.username ?? '').trim().isNotEmpty)
        user!.username.trim().toLowerCase(),
      if ((user?.name ?? '').trim().isNotEmpty) user!.name.trim().toLowerCase(),
    };

    for (final rule in _rules) {
      final needle = rule.value.trim().toLowerCase();
      if (needle.isEmpty) continue;

      switch (rule.type) {
        case BlockRuleType.keyword:
          if (titleLower.contains(needle) || bodyLower.contains(needle)) {
            return true;
          }
          break;
        case BlockRuleType.tag:
          if (tagIdsLower.contains(needle)) {
            return true;
          }
          break;
        case BlockRuleType.author:
          if (authorCandidates.contains(needle)) {
            return true;
          }
          break;
      }
    }
    return false;
  }

  ({List<VideoItem> visible, int hiddenCount}) filterVideos(
    List<VideoItem> videos,
  ) {
    if (_rules.isEmpty) {
      return (visible: videos, hiddenCount: 0);
    }
    final visible = <VideoItem>[];
    var hidden = 0;
    for (final video in videos) {
      if (isBlocked(video)) {
        hidden++;
      } else {
        visible.add(video);
      }
    }
    return (visible: visible, hiddenCount: hidden);
  }
}
