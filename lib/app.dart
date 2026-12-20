import 'package:flutter/material.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/theme/app_theme.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/shell/app_shell.dart';
import 'package:provider/provider.dart';

class IwaraFlowApp extends StatelessWidget {
  const IwaraFlowApp({
    super.key,
    required this.settingsStore,
    required this.apiClient,
    required this.tagDictionary,
    required this.blocklist,
    required this.downloadManager,
    required this.searchHistoryStore,
  });

  final SettingsStore settingsStore;
  final IwaraApiClient apiClient;
  final TagDictionaryService tagDictionary;
  final BlocklistService blocklist;
  final DownloadManager downloadManager;
  final SearchHistoryStore searchHistoryStore;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsStore>.value(value: settingsStore),
        Provider<IwaraApiClient>.value(value: apiClient),
        ChangeNotifierProvider<TagDictionaryService>.value(
          value: tagDictionary,
        ),
        ChangeNotifierProvider<BlocklistService>.value(value: blocklist),
        ChangeNotifierProvider<DownloadManager>.value(value: downloadManager),
        ChangeNotifierProvider<DiscoverController>(
          create: (_) => DiscoverController(
            apiClient: apiClient,
            settings: settingsStore,
            blocklist: blocklist,
          ),
        ),
        ChangeNotifierProvider<IwaraSearchController>(
          create: (_) => IwaraSearchController(
            apiClient: apiClient,
            settings: settingsStore,
            tagDictionary: tagDictionary,
            blocklist: blocklist,
            historyStore: searchHistoryStore,
          ),
        ),
      ],
      child: Consumer<SettingsStore>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: 'IwaraFlow',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            home: const AppShell(),
          );
        },
      ),
    );
  }
}
