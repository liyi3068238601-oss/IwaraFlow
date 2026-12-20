import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/tag_entry.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 中英日标签词典服务：内置完整离线词典，并支持联网同步社区 3000+ 标签库。
class TagDictionaryService extends ChangeNotifier {
  TagDictionaryService({
    SettingsStore? settings,
    Future<String> Function()? assetLoader,
    Future<Directory> Function()? cacheDirectoryProvider,
  }) : _settings = settings,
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
        _loadFromJsonString(await cacheFile.readAsString());
      } on FileSystemException {
        // 无法读取缓存时使用内置词典。
      } on FormatException {
        // 缓存损坏时使用内置词典。
      }
    }

    final raw = _assetLoader != null
        ? await _assetLoader()
        : await rootBundle.loadString(IwaraConstants.bundledTagDictAsset);
    _loadFromJsonString(raw, onlyIfLarger: true);
    _loaded = true;
    notifyListeners();
  }

  void _loadFromJsonString(String raw, {bool onlyIfLarger = false}) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('标签词典 JSON 根节点格式无效');
    }
    final tagsRaw = decoded['tags'];
    if (tagsRaw is! Map<String, dynamic>) {
      throw const FormatException('标签词典缺少 tags 字段');
    }

    if (onlyIfLarger && tagsRaw.length <= count) return;
    final next = <String, TagEntry>{};
    for (final entry in tagsRaw.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;
      final names = value['n'];
      final namesMap = names is Map<String, dynamic>
          ? names
          : const <String, dynamic>{};
      final id = entry.key.trim();
      if (id.isEmpty) continue;
      next[id.toLowerCase()] = TagEntry(
        id: id,
        type: value['y']?.toString() ?? 'general',
        sensitive: value['s'] == 1,
        zhTw: namesMap['zh-TW']?.toString() ?? '',
        group: value['g']?.toString() ?? '',
        subGroup: value['u']?.toString() ?? '',
        rank: int.tryParse(value['r'].toString()) ?? 1,
        alias: value['a']?.toString(),
        hidden: value['h'] == 1,
        zhCn: namesMap['zh-CN']?.toString() ?? '',
        ja: namesMap['ja']?.toString() ?? '',
        en: namesMap['en']?.toString() ?? '',
      );
    }

    if (next.isEmpty) throw const FormatException('标签词典为空');
    if (onlyIfLarger && next.length <= count) return;
    _browsable = null;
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
    final trimmed = TagEntry.normalize(query);
    if (trimmed.isEmpty) return const <TagEntry>[];

    final scored = <({TagEntry entry, int score})>[];
    for (final entry in _entriesById.values) {
      final score = entry.scoreNormalized(trimmed);
      if (score > 0) {
        scored.add((entry: entry, score: score));
      }
    }

    scored.sort((a, b) {
      final scoreDiff = b.score.compareTo(a.score);
      if (scoreDiff != 0) return scoreDiff;
      return _compareRank(a.entry, b.entry);
    });

    return scored.take(limit).map((e) => e.entry).toList();
  }

  static int _compareRank(TagEntry a, TagEntry b) {
    final rankDiff = b.rank.compareTo(a.rank);
    if (rankDiff != 0) return rankDiff;
    if (a.isAlias != b.isAlias) return a.isAlias ? 1 : -1;
    return a.id.compareTo(b.id);
  }

  List<TagEntry>? _browsable;
  List<TagEntry> get _ranked =>
      _browsable ??= _entriesById.values.where((e) => e.isBrowsable).toList()
        ..sort(_compareRank);

  List<TagEntry> hotTags({int limit = 10}) {
    const curated = [
      'genshin_impact',
      'honkai_star_rail',
      'blue_archive',
      'hatsune_miku',
      'mikumikudance',
      'firefly',
      'raiden_shogun',
      'furina',
      'azur_lane',
      'zenless_zone_zero',
    ];
    final hot = curated
        .map(lookup)
        .whereType<TagEntry>()
        .where((e) => e.isBrowsable);
    return hot
        .followedBy(_ranked.where((e) => !curated.contains(e.id)))
        .take(limit)
        .toList();
  }

  List<TagEntry> discoverTags({int count = 10, int seed = 0}) {
    final candidates = [..._ranked]..shuffle(Random(seed));
    return candidates.take(count).toList();
  }

  void registerObservedTags(Iterable<TagItem> tags) {
    final previousCount = count;
    for (final tag in tags) {
      final id = tag.id.trim();
      if (id.isEmpty) continue;
      _entriesById.putIfAbsent(
        id.toLowerCase(),
        () => TagEntry(id: id, type: tag.type, sensitive: tag.sensitive),
      );
    }
    if (count != previousCount) notifyListeners();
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
