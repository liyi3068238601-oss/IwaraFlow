import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/models/user_library_models.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

abstract class DownloadTaskStore {
  Future<List<DownloadTask>> loadAll();
  Future<void> upsert(DownloadTask task);
  Future<void> delete(String id);
}

abstract class BlockRuleStore {
  Future<List<BlockRule>> loadAll();
  Future<void> upsert(BlockRule rule);
  Future<void> delete(String id);
}

abstract class SearchHistoryStore {
  Future<List<String>> loadAll({int limit = 20});
  Future<void> record(String query);
  Future<void> clear();
}

abstract class UserLibraryStore {
  Future<List<WatchHistoryEntry>> loadWatchHistory({int limit = 200});
  Future<void> upsertWatchHistory(WatchHistoryEntry entry);
  Future<void> trimWatchHistory(int maxCount);
  Future<void> deleteWatchHistory(String videoId);
  Future<void> clearWatchHistory();

  Future<List<FavoriteVideoEntry>> loadFavorites();
  Future<void> upsertFavorite(FavoriteVideoEntry entry);
  Future<void> deleteFavorite(String videoId);

  Future<List<FollowedAuthorEntry>> loadFollowedAuthors();
  Future<void> upsertFollowedAuthor(FollowedAuthorEntry entry);
  Future<void> deleteFollowedAuthor(String authorId);
}

class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static Future<void> _createV2LibraryTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS watch_history (
        video_id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author_id TEXT NOT NULL,
        author_name TEXT NOT NULL,
        author_username TEXT NOT NULL,
        author_avatar_id TEXT NOT NULL,
        author_avatar_name TEXT NOT NULL,
        file_id TEXT NOT NULL,
        thumbnail_index INTEGER NOT NULL,
        custom_thumb_id TEXT NOT NULL,
        custom_thumb_name TEXT NOT NULL,
        duration_seconds INTEGER,
        rating TEXT NOT NULL,
        num_views INTEGER NOT NULL,
        num_likes INTEGER NOT NULL,
        num_comments INTEGER NOT NULL,
        embed_url TEXT NOT NULL,
        site TEXT NOT NULL,
        watched_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorite_videos (
        video_id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author_id TEXT NOT NULL,
        author_name TEXT NOT NULL,
        author_username TEXT NOT NULL,
        author_avatar_id TEXT NOT NULL,
        author_avatar_name TEXT NOT NULL,
        file_id TEXT NOT NULL,
        thumbnail_index INTEGER NOT NULL,
        custom_thumb_id TEXT NOT NULL,
        custom_thumb_name TEXT NOT NULL,
        duration_seconds INTEGER,
        rating TEXT NOT NULL,
        num_views INTEGER NOT NULL,
        num_likes INTEGER NOT NULL,
        num_comments INTEGER NOT NULL,
        embed_url TEXT NOT NULL,
        site TEXT NOT NULL,
        saved_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS followed_authors (
        author_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        username TEXT NOT NULL,
        avatar_id TEXT NOT NULL,
        avatar_name TEXT NOT NULL,
        site TEXT NOT NULL,
        followed_at INTEGER NOT NULL
      )
    ''');
  }

  static Future<AppDatabase> open() async {
    final baseDir = await getDatabasesPath();
    final dbPath = p.join(baseDir, 'iwara_flow.db');
    final db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE download_tasks (
            id TEXT PRIMARY KEY,
            video_id TEXT NOT NULL,
            title TEXT NOT NULL,
            author_name TEXT NOT NULL,
            thumbnail_url TEXT NOT NULL,
            quality TEXT NOT NULL,
            tags_json TEXT NOT NULL,
            duration_seconds INTEGER,
            source_url TEXT NOT NULL,
            save_path TEXT NOT NULL,
            part_path TEXT NOT NULL,
            downloaded_bytes INTEGER NOT NULL,
            total_bytes INTEGER NOT NULL,
            status TEXT NOT NULL,
            error_message TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            site TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE block_rules (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            value TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE search_history (
            query TEXT PRIMARY KEY,
            updated_at INTEGER NOT NULL
          )
        ''');

        await _createV2LibraryTables(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await _createV2LibraryTables(db);
        }
      },
    );
    return AppDatabase._(db);
  }

  Future<void> close() => db.close();
}

class SqliteDownloadTaskStore implements DownloadTaskStore {
  SqliteDownloadTaskStore(this._appDb);

  final AppDatabase _appDb;

  @override
  Future<List<DownloadTask>> loadAll() async {
    final rows = await _appDb.db.query(
      'download_tasks',
      orderBy: 'created_at DESC',
    );
    return rows.map(DownloadTask.fromMap).toList();
  }

  @override
  Future<void> upsert(DownloadTask task) async {
    await _appDb.db.insert(
      'download_tasks',
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(String id) async {
    await _appDb.db.delete(
      'download_tasks',
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }
}

class SqliteBlockRuleStore implements BlockRuleStore {
  SqliteBlockRuleStore(this._appDb);

  final AppDatabase _appDb;

  @override
  Future<List<BlockRule>> loadAll() async {
    final rows = await _appDb.db.query(
      'block_rules',
      orderBy: 'created_at DESC',
    );
    return rows.map(BlockRule.fromMap).toList();
  }

  @override
  Future<void> upsert(BlockRule rule) async {
    await _appDb.db.insert(
      'block_rules',
      rule.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(String id) async {
    await _appDb.db.delete(
      'block_rules',
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }
}

class SqliteSearchHistoryStore implements SearchHistoryStore {
  SqliteSearchHistoryStore(this._appDb);

  final AppDatabase _appDb;

  @override
  Future<List<String>> loadAll({int limit = 20}) async {
    final rows = await _appDb.db.query(
      'search_history',
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    return rows.map((r) => r['query']?.toString() ?? '').where((q) => q.isNotEmpty).toList();
  }

  @override
  Future<void> record(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    await _appDb.db.insert(
      'search_history',
      <String, dynamic>{
        'query': trimmed,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> clear() async {
    await _appDb.db.delete('search_history');
  }
}

class SqliteUserLibraryStore implements UserLibraryStore {
  SqliteUserLibraryStore(this._appDb);

  final AppDatabase _appDb;

  @override
  Future<List<WatchHistoryEntry>> loadWatchHistory({int limit = 200}) async {
    final rows = await _appDb.db.query(
      'watch_history',
      orderBy: 'watched_at DESC',
      limit: limit,
    );
    return rows.map(WatchHistoryEntry.fromMap).toList();
  }

  @override
  Future<void> upsertWatchHistory(WatchHistoryEntry entry) async {
    await _appDb.db.insert(
      'watch_history',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> trimWatchHistory(int maxCount) async {
    await _appDb.db.rawDelete(
      '''
      DELETE FROM watch_history
      WHERE video_id NOT IN (
        SELECT video_id FROM watch_history
        ORDER BY watched_at DESC
        LIMIT ?
      )
      ''',
      <Object>[maxCount],
    );
  }

  @override
  Future<void> deleteWatchHistory(String videoId) async {
    await _appDb.db.delete(
      'watch_history',
      where: 'video_id = ?',
      whereArgs: <Object>[videoId],
    );
  }

  @override
  Future<void> clearWatchHistory() async {
    await _appDb.db.delete('watch_history');
  }

  @override
  Future<List<FavoriteVideoEntry>> loadFavorites() async {
    final rows = await _appDb.db.query(
      'favorite_videos',
      orderBy: 'saved_at DESC',
    );
    return rows.map(FavoriteVideoEntry.fromMap).toList();
  }

  @override
  Future<void> upsertFavorite(FavoriteVideoEntry entry) async {
    await _appDb.db.insert(
      'favorite_videos',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteFavorite(String videoId) async {
    await _appDb.db.delete(
      'favorite_videos',
      where: 'video_id = ?',
      whereArgs: <Object>[videoId],
    );
  }

  @override
  Future<List<FollowedAuthorEntry>> loadFollowedAuthors() async {
    final rows = await _appDb.db.query(
      'followed_authors',
      orderBy: 'followed_at DESC',
    );
    return rows.map(FollowedAuthorEntry.fromMap).toList();
  }

  @override
  Future<void> upsertFollowedAuthor(FollowedAuthorEntry entry) async {
    await _appDb.db.insert(
      'followed_authors',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteFollowedAuthor(String authorId) async {
    await _appDb.db.delete(
      'followed_authors',
      where: 'author_id = ?',
      whereArgs: <Object>[authorId],
    );
  }
}

class InMemoryUserLibraryStore implements UserLibraryStore {
  final List<WatchHistoryEntry> _history = <WatchHistoryEntry>[];
  final List<FavoriteVideoEntry> _favorites = <FavoriteVideoEntry>[];
  final List<FollowedAuthorEntry> _follows = <FollowedAuthorEntry>[];

  @override
  Future<List<WatchHistoryEntry>> loadWatchHistory({int limit = 200}) async =>
      List<WatchHistoryEntry>.from(_history.take(limit));

  @override
  Future<void> upsertWatchHistory(WatchHistoryEntry entry) async {
    _history.removeWhere((e) => e.videoId == entry.videoId);
    _history.insert(0, entry);
  }

  @override
  Future<void> trimWatchHistory(int maxCount) async {
    if (_history.length > maxCount) {
      _history.removeRange(maxCount, _history.length);
    }
  }

  @override
  Future<void> deleteWatchHistory(String videoId) async {
    _history.removeWhere((e) => e.videoId == videoId);
  }

  @override
  Future<void> clearWatchHistory() async => _history.clear();

  @override
  Future<List<FavoriteVideoEntry>> loadFavorites() async =>
      List<FavoriteVideoEntry>.from(_favorites);

  @override
  Future<void> upsertFavorite(FavoriteVideoEntry entry) async {
    _favorites.removeWhere((e) => e.videoId == entry.videoId);
    _favorites.insert(0, entry);
  }

  @override
  Future<void> deleteFavorite(String videoId) async {
    _favorites.removeWhere((e) => e.videoId == videoId);
  }

  @override
  Future<List<FollowedAuthorEntry>> loadFollowedAuthors() async =>
      List<FollowedAuthorEntry>.from(_follows);

  @override
  Future<void> upsertFollowedAuthor(FollowedAuthorEntry entry) async {
    _follows.removeWhere((e) => e.authorId == entry.authorId);
    _follows.insert(0, entry);
  }

  @override
  Future<void> deleteFollowedAuthor(String authorId) async {
    _follows.removeWhere((e) => e.authorId == authorId);
  }
}
