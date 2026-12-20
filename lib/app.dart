import 'package:iwara_flow/data/services/app_update_service.dart';
import 'package:flutter/material.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/theme/app_theme.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/discover/discover_controller.dart';
import 'package:iwara_flow/features/rankings/rankings_controller.dart';
import 'package:iwara_flow/features/search/search_controller.dart';
import 'package:iwara_flow/features/shell/app_shell.dart';
import 'package:provider/provider.dart';

class IwaraFlowApp extends StatelessWidget {
  const IwaraFlowApp({
    super.key,
    this.updateService,
    this.enableAutoUpdateCheck = false,
    required this.settingsStore,
    required this.apiClient,
    required this.tagDictionary,
    required this.blocklist,
    required this.downloadManager,
    required this.searchHistoryStore,
    this.userLibrary,
    this.authService,
  });

  final AppUpdateService? updateService;
  final bool enableAutoUpdateCheck;
  final SettingsStore settingsStore;
  final IwaraApiClient apiClient;
  final TagDictionaryService tagDictionary;
  final BlocklistService blocklist;
  final DownloadManager downloadManager;
  final SearchHistoryStore searchHistoryStore;
  final UserLibraryService? userLibrary;
  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        if (updateService != null)
          ChangeNotifierProvider<AppUpdateService>.value(value: updateService!),
        ChangeNotifierProvider<SettingsStore>.value(value: settingsStore),
        Provider<IwaraApiClient>.value(value: apiClient),
        ChangeNotifierProvider<TagDictionaryService>.value(
          value: tagDictionary,
        ),
        ChangeNotifierProvider<BlocklistService>.value(value: blocklist),
        ChangeNotifierProvider<DownloadManager>.value(value: downloadManager),
        if (userLibrary != null)
          ChangeNotifierProvider<UserLibraryService>.value(value: userLibrary!)
        else
          ChangeNotifierProvider<UserLibraryService>(
            create: (_) => UserLibraryService(InMemoryUserLibraryStore()),
          ),
        if (authService != null)
          ChangeNotifierProvider<AuthService>.value(value: authService!)
        else
          ChangeNotifierProvider<AuthService>(
            create: (context) {
              final library = context.read<UserLibraryService>();
              final service = AuthService(
                apiClient: apiClient,
                settings: settingsStore,
                userLibrary: library,
              );
              library.bindRemoteSync(
                apiClient: apiClient,
                authService: service,
              );
              return service..init();
            },
          ),
        ChangeNotifierProvider<DiscoverController>(
          create: (context) => DiscoverController(
            userLibrary: context.read<UserLibraryService>(),
            authService: context.read<AuthService>(),
            apiClient: apiClient,
            settings: settingsStore,
            tagDictionary: tagDictionary,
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
        ChangeNotifierProvider<RankingsController>(
          create: (_) => RankingsController(
            apiClient: apiClient,
            settings: settingsStore,
            tagDictionary: tagDictionary,
            blocklist: blocklist,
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
            home: AppShell(enableAutoUpdateCheck: enableAutoUpdateCheck),
          );
        },
      ),
    );
  }
}
