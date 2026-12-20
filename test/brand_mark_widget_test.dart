import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/core/theme/app_theme.dart';
import 'package:iwara_flow/data/models/block_rule.dart';
import 'package:iwara_flow/data/services/blocklist_service.dart';
import 'package:iwara_flow/data/services/tag_dictionary_service.dart';
import 'package:iwara_flow/features/settings/settings_page.dart';
import 'package:iwara_flow/features/shared/widgets/iwara_brand_mark.dart';
import 'package:iwara_flow/features/shell/widgets/sakura_navigation_drawer.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemBlockStore implements BlockRuleStore {
  @override
  Future<void> delete(String id) async {}

  @override
  Future<List<BlockRule>> loadAll() async => const <BlockRule>[];

  @override
  Future<void> upsert(BlockRule rule) async {}
}

void main() {
  testWidgets('IwaraBrandMark and tile paint cleanly in light and dark themes', (
    WidgetTester tester,
  ) async {
    for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IwaraBrandMark(size: 28),
                  SizedBox(width: 12),
                  IwaraBrandMark(size: 28, tightCrop: false),
                  SizedBox(width: 12),
                  IwaraBrandMark.tile(size: 36),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(IwaraBrandMark), findsNWidgets(3));
    }
  });

  testWidgets(
    'SakuraNavigationDrawer displays enlarged user area and stats without top brand header',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SakuraNavigationDrawer(
              onOpenSettings: () {},
              onOpenTag: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(IwaraBrandMark), findsNothing);
      expect(find.text('IwaraFlow'), findsNothing);
      expect(find.text('个人片库与偏好'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('drawer_user_header')),
        findsOneWidget,
      );
      expect(find.text('关注的 UP'), findsOneWidget);
      expect(find.text('收藏夹'), findsOneWidget);
      expect(find.text('历史记录'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('video_blender')), findsNothing);
      expect(find.byKey(const ValueKey<String>('image_hmv')), findsNothing);
    },
  );

  testWidgets('SettingsPage displays IwaraBrandMark tile in brand footer', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    late SettingsStore settings;
    late IwaraApiClient apiClient;
    late TagDictionaryService dict;
    late BlocklistService blocklist;

    await tester.runAsync(() async {
      final tempDir = await Directory.systemTemp.createTemp('iwara_brand_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      settings = await SettingsStore.create();
      apiClient = IwaraApiClient(settings: settings, dio: Dio());
      dict = TagDictionaryService(
        settings: settings,
        assetLoader: () async =>
            File('assets/data/tags_zh_en.json').readAsStringSync(),
        cacheDirectoryProvider: () async => tempDir,
      );
      blocklist = BlocklistService(_MemBlockStore());
      await dict.init();
      await blocklist.init();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsStore>.value(value: settings),
          Provider<IwaraApiClient>.value(value: apiClient),
          ChangeNotifierProvider<TagDictionaryService>.value(value: dict),
          ChangeNotifierProvider<BlocklistService>.value(value: blocklist),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SettingsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('IwaraFlow · 轻量化开源第三方客户端'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.byType(IwaraBrandMark), findsOneWidget);
    expect(find.text('IwaraFlow · 轻量化开源第三方客户端'), findsOneWidget);
  });
}
