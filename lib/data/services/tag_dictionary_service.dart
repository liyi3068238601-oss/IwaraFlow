import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/tag_entry.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 中英日标签词典服务：内置离线精选词典，并支持联网同步社区 3000+ 标签库。
class TagDictionaryService extends ChangeNotifier {
  TagDictionaryService({
    SettingsStore? settings,
    Future<String> Function()? assetLoader,
    Future<Directory> Function()? cacheDirectoryProvider,
  })  : _settings = settings,
        _assetLoader = assetLoader,
        _cacheDirectoryProvider = cacheDirectoryProvider;

  final SettingsStore? _settings;
  final Future<String> Function()? _assetLoader;
  final Future<Directory> Function()? _cacheDirectoryProvider;

  final Map<String, TagEntry> _entriesById = <String, TagEntry>{};
  bool _loaded = false;
  bool _syncing = false;
  String? _lastSyncError;

  bool get isLoaded => _loaded;
  bool get isSyncing => _syncing;
  int get count => _entriesById.length;
  String? get lastSyncError => _lastSyncError;

  Future<File?> _cachedDictFile() async {
    try {
      final dir = _cacheDirectoryProvider != null
          ? await _cacheDirectoryProvider()
          : await getApplicationSupportDirectory();
      return File(p.join(dir.path, 'tags_dict_cache.json'));
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    if (_loaded) return;

    final cacheFile = await _cachedDictFile();
    if (cacheFile != null && await cacheFile.exists()) {
      try {
        final raw = await cacheFile.readAsString();
        _loadFromJsonString(raw);
        if (_entriesById.isNotEmpty) {
          _loaded = true;
          notifyListeners();
          return;
        }
      } catch (_) {}
    }

    try {
      final raw = _assetLoader != null
          ? await _assetLoader()
          : await rootBundle.loadString(IwaraConstants.bundledTagDictAsset);
      _loadFromJsonString(raw);
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  void _loadFromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('标签词典 JSON 根节点格式无效');
    }
    final tagsRaw = decoded['tags'];
    if (tagsRaw is! Map<String, dynamic>) {
      throw const FormatException('标签词典缺少 tags 字段');
    }

    final next = <String, TagEntry>{};
    for (final entry in tagsRaw.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;
      final names = value['n'];
      final namesMap =
          names is Map<String, dynamic> ? names : const <String, dynamic>{};
      final id = entry.key.trim();
      if (id.isEmpty) continue;
      next[id.toLowerCase()] = TagEntry(
        id: id,
        type: value['y']?.toString() ?? 'general',
        sensitive: (value['s'] as num?)?.toInt() == 1,
        zhCn: namesMap['zh-CN']?.toString() ?? '',
        ja: namesMap['ja']?.toString() ?? '',
        en: namesMap['en']?.toString() ?? '',
      );
    }

    _entriesById
      ..clear()
      ..addAll(next);
  }

  TagEntry? lookup(String tagId) {
    return _entriesById[tagId.trim().toLowerCase()];
  }

  /// 返回标签的中文译名，若词典未收录则原样返回英文标签 ID。
  String translate(String tagId) {
    final entry = lookup(tagId);
    if (entry != null && entry.zhCn.trim().isNotEmpty) {
      return entry.zhCn.trim();
    }
    return tagId;
  }

  /// 在本地词典中按英文 ID、中文、日文或英文全称进行模糊搜索。
  List<TagEntry> searchLocal(String query, {int limit = 20}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <TagEntry>[];

    final scored = <({TagEntry entry, int score})>[];
    for (final entry in _entriesById.values) {
      final score = entry.matchScore(trimmed);
      if (score > 0) {
        scored.add((entry: entry, score: score));
      }
    }

    scored.sort((a, b) {
      final scoreDiff = b.score.compareTo(a.score);
      if (scoreDiff != 0) return scoreDiff;
      return a.entry.id.compareTo(b.entry.id);
    });

    return scored.take(limit).map((e) => e.entry).toList();
  }

  /// 从 jsDelivr CDN 下载并更新完整社区多语言标签库（MIT 协议）。
  Future<int> syncFromCommunityCdn(Dio dio) async {
    _syncing = true;
    _lastSyncError = null;
    notifyListeners();

    try {
      final response = await dio.get<String>(
        IwaraConstants.communityTagDictCdnUrl,
        options: Options(
          responseType: ResponseType.plain,
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      final body = response.data;
      if (body == null || body.isEmpty) {
        throw const FormatException('标签词典下载为空');
      }

      _loadFromJsonString(body);

      final cacheFile = await _cachedDictFile();
      if (cacheFile != null) {
        await cacheFile.parent.create(recursive: true);
        await cacheFile.writeAsString(body);
      }

      await _settings?.setTagDictSyncedAt(DateTime.now());
      return _entriesById.length;
    } catch (e) {
      _lastSyncError = e.toString();
      rethrow;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }
}
