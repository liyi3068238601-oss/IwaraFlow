import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/models/download_task.dart';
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

class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static Future<AppDatabase> open() async {
    final baseDir = await getDatabasesPath();
    final dbPath = p.join(baseDir, 'iwara_flow.db');
    final db = await openDatabase(
      dbPath,
      version: 1,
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
