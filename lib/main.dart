import 'package:flutter/material.dart';
import 'package:iwara_flow/app.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settingsStore = await SettingsStore.create();
  final database = await AppDatabase.open();
  final apiClient = await IwaraApiClient.create(settings: settingsStore);

  final tagDictionary = TagDictionaryService(settings: settingsStore);
  final blocklist = BlocklistService(SqliteBlockRuleStore(database));
  final downloadManager = DownloadManager(
    store: SqliteDownloadTaskStore(database),
    settings: settingsStore,
    apiClient: apiClient,
  );
  final searchHistoryStore = SqliteSearchHistoryStore(database);

  await Future.wait(<Future<void>>[
    tagDictionary.init(),
    blocklist.init(),
    downloadManager.init(),
  ]);

  runApp(
    IwaraFlowApp(
      settingsStore: settingsStore,
      apiClient: apiClient,
      tagDictionary: tagDictionary,
      blocklist: blocklist,
      downloadManager: downloadManager,
      searchHistoryStore: searchHistoryStore,
    ),
  );
}
