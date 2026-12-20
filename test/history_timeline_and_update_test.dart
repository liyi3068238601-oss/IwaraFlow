import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/user_library_models.dart';
import 'package:iwara_flow/data/models/app_release.dart';
import 'package:iwara_flow/data/services/app_update_service.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';
import 'package:iwara_flow/features/library/history_timeline.dart';
import 'package:iwara_flow/features/library/library_pages.dart';
import 'package:iwara_flow/features/update/update_dialog.dart';
import 'package:iwara_flow/features/shared/widgets/video_list_tile_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

WatchHistoryEntry entry(DateTime date, String title) =>
    WatchHistoryEntry.fromMap({
      'video_id': 'AB12',
      'author_name': 'Luna',
      'title': title,
      'watched_at': date.millisecondsSinceEpoch,
    });

class _Library extends ChangeNotifier implements UserLibraryService {
  @override
  final List<WatchHistoryEntry> history = [
    entry(DateTime.now(), 'Dance'),
    entry(DateTime.now().subtract(const Duration(days: 1)), 'Song'),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> release(String tag, {String? digest}) => {
  'tag_name': tag,
  'assets': [
    for (final name in ['a.txt', 'x86.apk', 'universal.apk', 'arm64.apk'])
      {
        'name': name,
        'browser_download_url': 'https://example.org/$name',
        'size': 3,
        'digest': digest,
      },
  ],
};

class _InstallTestService extends AppUpdateService {
  _InstallTestService({required super.settings, required super.apkInstaller});

  int downloads = 0;
  @override
  Future<String?> downloadApk(AppReleaseInfo release) async {
    downloads++;
    return '/updates/test.apk';
  }
}

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromBytes(
    [1, 2, 3],
    200,
    headers: {
      'content-length': ['3'],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingsStore settings;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await SettingsStore.create();
  });
  test('calendar groups, filters and token search', () {
    final now = DateTime(2026, 12, 20, 9);
    final items = [
      for (final i in [365, 30, 6, 1, 0])
        entry(now.subtract(Duration(days: i)), 'Dance'),
    ];
    expect(groupHistoryByTimeline(items, now: now).map((s) => s.label), [
      '今天',
      '昨天',
      '近 7 天',
      '11月',
      '2025年12月',
    ]);
    expect(
      filterWatchHistory(
        items,
        now: now,
        query: 'daNce luna AB12 12月20日',
        bucket: HistoryTimelineBucket.today,
      ),
      hasLength(1),
    );
    expect(
      filterWatchHistory(
        items,
        now: now,
        bucket: HistoryTimelineBucket.last7Days,
      ),
      hasLength(3),
    );
    expect(formatHistoryWatchTime(now, now: now), '09:00');
  });
  testWidgets('320px history live search and reset', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider<UserLibraryService>.value(
        value: _Library(),
        child: const MaterialApp(home: WatchHistoryPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('昨天'), findsOneWidget);
    final field = find.byKey(const ValueKey<String>('history_search_field'));
    await tester.enterText(field, 'Dance');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<VideoListTileCard>(find.byType(VideoListTileCard))
          .highlightQuery,
      'Dance',
    );
    final highlighted = tester.widget<Text>(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == 'Dance',
      ),
    );
    final match = (highlighted.textSpan! as TextSpan).children!.single;
    expect(match.style?.color, isNotNull);
    await tester.enterText(field, 'missing');
    await tester.pumpAndSettle();
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(find.byType(VideoListTileCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
  test('version precedence and assets', () {
    for (final pair in [
      ('v1.0.1', '1.0.0'),
      ('1.2.0', '1.1.9'),
      ('1.0.0', '1.0.0-beta.1'),
      ('V1.0.0+2', '1.0.0+1'),
    ]) {
      expect(compareSemanticVersions(pair.$1, pair.$2), greaterThan(0));
    }
    expect(
      AppReleaseInfo.fromGitHubJson(release('v2.0.0')).assetName,
      'universal.apk',
    );
    expect(
      AppReleaseInfo.fromGitHubJson(
        release('v2.0.0'),
        preferredAbi: 'arm64-v8a',
      ).assetName,
      'arm64.apk',
    );
  });
  AppUpdateService mock(String Function() tag) {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          expect(
            o.headers.keys.map((s) => s.toLowerCase()),
            isNot(anyElement(isIn(['authorization', 'cookie', 'x-site']))),
          );
          final value = tag();
          if (value == '404' || value == 'offline') {
            h.reject(
              DioException(
                requestOptions: o,
                response: value == '404'
                    ? Response(requestOptions: o, statusCode: 404)
                    : null,
              ),
            );
            return;
          }
          h.resolve(
            Response(requestOptions: o, data: release(value), statusCode: 200),
          );
        },
      ),
    );
    return AppUpdateService(settings: settings, dio: dio);
  }

  test('silent outcomes and manual override', () async {
    var tag = '';
    final service = mock(() => tag);
    for (final pair in {
      '404': UpdateCheckOutcome.noRelease,
      'offline': UpdateCheckOutcome.failed,
      'v1.0.0': UpdateCheckOutcome.upToDate,
      'v1.0.1': UpdateCheckOutcome.upToDate,
      'v1.0.2': UpdateCheckOutcome.upToDate,
      'v1.0.3': UpdateCheckOutcome.upToDate,
      'v1.1.0': UpdateCheckOutcome.updateAvailable,
    }.entries) {
      tag = pair.key;
      expect((await service.checkForUpdate(silent: true)).outcome, pair.value);
      expect(service.lastError, isNull);
    }
    await service.ignoreRelease(service.latestRelease!);
    expect(
      (await service.checkForUpdate(silent: true)).outcome,
      UpdateCheckOutcome.ignored,
    );
    expect(
      (await service.checkForUpdate()).outcome,
      UpdateCheckOutcome.updateAvailable,
    );
  });
  test('download, install, cancel and reject incorrect digest', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final service = AppUpdateService(
      settings: settings,
      dio: Dio()..httpClientAdapter = _Adapter(),
      tempDirProvider: () async => dir,
      apkInstaller: (path) async => 'started',
    );
    final apk = AppReleaseInfo.fromGitHubJson(release('v2.0.0'));
    final path = await service.downloadApk(apk);
    expect(await File(path!).readAsBytes(), [1, 2, 3]);
    expect(service.downloadProgress, 1);
    expect(await service.installDownloadedApk(path), ApkInstallStatus.started);
    expect(
      await service.downloadApk(
        AppReleaseInfo.fromGitHubJson(release('v2.0.0', digest: 'sha256:bad')),
      ),
      isNull,
    );
    final pending = service.downloadApk(apk);
    service.cancelDownload();
    expect(await pending, isNull);
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });
  testWidgets('retry after Android permission uses the downloaded package', (
    tester,
  ) async {
    var attempts = 0;
    final updater = _InstallTestService(
      settings: settings,
      apkInstaller: (path) async {
        expect(path, '/updates/test.apk');
        attempts++;
        return attempts == 1 ? 'needs_permission' : 'started';
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showAppUpdateDialog(
              ctx,
              AppReleaseInfo.fromGitHubJson(release('v2.0.0')),
              service: updater,
            ),
            child: const Text('start'),
          ),
        ),
      ),
    );
    for (final label in ['start', '下载并更新', '重新安装']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(find.byType(AlertDialog), findsNothing);
    expect(attempts, 2);
    expect(updater.downloads, 1);
  });

  for (final tag in ['offline', 'v1.0.0', 'v1.0.1', 'v1.0.2', 'v1.0.3', 'v2.0.0', 'v2.1.0']) {
    testWidgets('startup dialog $tag', (tester) async {
      final service = mock(() => tag);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: service,
          child: MaterialApp(
            home: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => checkStartupUpdate(ctx),
                child: const Text('start'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('start'));
      await tester.pumpAndSettle();
      if (tag.startsWith('v2')) {
        expect(find.text('发现新版本'), findsOneWidget);
        await tester.tap(find.text(tag == 'v2.0.0' ? '暂不更新' : '忽略此版本'));
        await tester.pumpAndSettle();
        if (tag == 'v2.1.0') expect(settings.ignoredUpdateVersion, tag);
      }
      expect(find.byType(AlertDialog), findsNothing);
    });
  }
}
