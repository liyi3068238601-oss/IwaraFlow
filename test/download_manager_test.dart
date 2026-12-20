import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/storage/app_database.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/download_task.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/video_source.dart';
import 'package:iwara_flow/data/services/download_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryDownloadTaskStore implements DownloadTaskStore {
  final Map<String, DownloadTask> _tasks = <String, DownloadTask>{};

  @override
  Future<void> delete(String id) async {
    _tasks.remove(id);
  }

  @override
  Future<List<DownloadTask>> loadAll() async => _tasks.values.toList();

  @override
  Future<void> upsert(DownloadTask task) async {
    _tasks[task.id] = task;
  }
}

void main() {
  group('DownloadManager HTTP Range resume & link refresh', () {
    late Directory tempDir;
    late SettingsStore settings;
    late Uint8List payload;
    late String expectedSha256;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
      tempDir = await Directory.systemTemp.createTemp('iwara_flow_dl_test_');
      payload = Uint8List.fromList(
        List<int>.generate(256 * 1024, (i) => (i * 31 + 7) & 0xff),
      );
      expectedSha256 = sha256.convert(payload).toString();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('supports partial download pause, .part persistence, and Range resume',
        () async {
      final rangeHeadersSeen = <String?>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((HttpRequest req) async {
        final rangeHeader = req.headers.value('range');
        rangeHeadersSeen.add(rangeHeader);

        var start = 0;
        if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
          final spec = rangeHeader.substring(6).split('-').first;
          start = int.tryParse(spec) ?? 0;
        }

        if (start > 0 && start < payload.length) {
          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set(
            'content-range',
            'bytes $start-${payload.length - 1}/${payload.length}',
          );
          req.response.headers.contentLength = payload.length - start;
        } else {
          start = 0;
          req.response.statusCode = HttpStatus.ok;
          req.response.headers.contentLength = payload.length;
        }

        const chunkSize = 16 * 1024;
        for (var offset = start; offset < payload.length; offset += chunkSize) {
          final end = (offset + chunkSize > payload.length)
              ? payload.length
              : offset + chunkSize;
          req.response.add(payload.sublist(offset, end));
          await req.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        await req.response.close();
      });

      final futureEpoch = DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch ~/
          1000;
      final url =
          'http://127.0.0.1:${server.port}/video.mp4?expires=$futureEpoch';

      final store = _InMemoryDownloadTaskStore();
      final manager = DownloadManager(
        store: store,
        settings: settings,
        downloadsDirectoryProvider: () async => tempDir,
      );
      addTearDown(manager.dispose);
      await manager.init();

      final midStreamCompleter = Completer<void>();
      final pausedCompleter = Completer<void>();
      final completedCompleter = Completer<void>();

      void listener() {
        if (manager.tasks.isEmpty) return;
        final t = manager.tasks.first;
        if (!midStreamCompleter.isCompleted &&
            t.status == DownloadStatus.downloading &&
            t.downloadedBytes >= 32 * 1024) {
          midStreamCompleter.complete();
        }
        if (!pausedCompleter.isCompleted && t.status == DownloadStatus.paused) {
          pausedCompleter.complete();
        }
        if (!completedCompleter.isCompleted &&
            t.status == DownloadStatus.completed) {
          completedCompleter.complete();
        }
      }

      manager.addListener(listener);

      final task = await manager.enqueueVideo(
        const VideoItem(id: 'v_range', title: 'Range Test'),
        VideoSource(id: 's1', name: 'Source', viewUrl: url, downloadUrl: url),
      );

      await midStreamCompleter.future.timeout(const Duration(seconds: 5));
      await manager.pauseTask(task.id);
      await pausedCompleter.future.timeout(const Duration(seconds: 5));

      final partFile = File(task.partPath);
      expect(await partFile.exists(), isTrue);
      final pausedBytes = await partFile.length();
      expect(pausedBytes, greaterThan(0));
      expect(pausedBytes, lessThan(payload.length));

      await manager.resumeTask(task.id);
      await completedCompleter.future.timeout(const Duration(seconds: 10));

      final finalTask = manager.tasks.first;
      expect(finalTask.status, DownloadStatus.completed);
      expect(await partFile.exists(), isFalse);

      final saveFile = File(finalTask.savePath);
      expect(await saveFile.exists(), isTrue);
      final diskBytes = await saveFile.readAsBytes();
      expect(diskBytes.length, payload.length);
      expect(sha256.convert(diskBytes).toString(), expectedSha256);

      // 第二次请求必须携带 Range: bytes=<pausedBytes>-
      expect(rangeHeadersSeen.length, greaterThanOrEqualTo(2));
      expect(rangeHeadersSeen[1], 'bytes=$pausedBytes-');
    });

    test('automatically refreshes expired download URL and completes', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((HttpRequest req) async {
        if (req.uri.path == '/stale.mp4') {
          req.response.statusCode = HttpStatus.gone;
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.ok;
        req.response.headers.contentLength = payload.length;
        req.response.add(payload);
        await req.response.close();
      });

      final futureEpoch = DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch ~/
          1000;
      final staleUrl =
          'http://127.0.0.1:${server.port}/stale.mp4?expires=$futureEpoch';
      final freshUrl =
          'http://127.0.0.1:${server.port}/fresh.mp4?expires=$futureEpoch';

      var resolveCalls = 0;
      final store = _InMemoryDownloadTaskStore();
      final manager = DownloadManager(
        store: store,
        settings: settings,
        downloadsDirectoryProvider: () async => tempDir,
        resolveUrlOverride: (String videoId, String quality, IwaraSite site) async {
          resolveCalls++;
          return freshUrl;
        },
      );
      addTearDown(manager.dispose);
      await manager.init();

      final done = Completer<void>();
      manager.addListener(() {
        if (manager.tasks.isNotEmpty &&
            manager.tasks.first.status == DownloadStatus.completed &&
            !done.isCompleted) {
          done.complete();
        }
      });

      await manager.enqueueVideo(
        const VideoItem(id: 'v_refresh', title: 'Refresh Test'),
        VideoSource(
          id: 's1',
          name: 'Source',
          viewUrl: staleUrl,
          downloadUrl: staleUrl,
        ),
      );

      await done.future.timeout(const Duration(seconds: 5));
      expect(resolveCalls, 1);
      final bytes = await File(manager.tasks.first.savePath).readAsBytes();
      expect(sha256.convert(bytes).toString(), expectedSha256);
    });
  });
}
