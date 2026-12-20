import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/constants/iwara_constants.dart';
import '../../core/storage/settings_store.dart';
import '../models/app_release.dart';

enum UpdateCheckOutcome {
  updateAvailable,
  upToDate,
  noRelease,
  ignored,
  failed,
}

enum ApkInstallStatus { started, needsPermission, unsupportedPlatform, failed }

class UpdateCheckResult {
  const UpdateCheckResult(this.outcome, {this.release, this.message});
  final UpdateCheckOutcome outcome;
  final AppReleaseInfo? release;
  final String? message;
}

class AppUpdateService extends ChangeNotifier {
  AppUpdateService({
    required this.settings,
    Dio? dio,
    this.versionLoader,
    this.apkInstaller,
    this.tempDirProvider,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
             ),
           ) {
    if (dio == null) {
      _dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () => HttpClient()
          ..findProxy = (_) {
            final address = settings.proxyAddress.trim().replaceFirst(
              RegExp(r'^https?://'),
              '',
            );
            return address.isEmpty ? 'DIRECT' : 'PROXY $address';
          },
      );
    }
  }
  final SettingsStore settings;
  final Dio _dio;
  final Future<({String version, int buildNumber})> Function()? versionLoader;
  final Future<String> Function(String)? apkInstaller;
  final Future<Directory> Function()? tempDirProvider;
  static const _channel = MethodChannel('com.iwaraflow.iwara_flow/app_updater');
  String currentVersion = IwaraConstants.appVersion;
  int currentBuildNumber = IwaraConstants.appBuildNumber;
  String? _abi, lastError, downloadedApkPath;
  AppReleaseInfo? latestRelease;
  bool isChecking = false, isDownloading = false, hasAvailableUpdate = false;
  bool get canInstall => Platform.isAndroid || apkInstaller != null;
  int downloadedBytes = 0, totalBytes = 0;
  double? get downloadProgress =>
      totalBytes > 0 ? (downloadedBytes / totalBytes).clamp(0, 1) : null;
  CancelToken? _token;
  Future<void> _loadVersion() async {
    try {
      if (versionLoader != null) {
        final v = await versionLoader!();
        currentVersion = v.version;
        currentBuildNumber = v.buildNumber;
      } else if (Platform.isAndroid) {
        final info = await _channel.invokeMapMethod<String, dynamic>(
          'getAppVersion',
        );
        currentVersion = info?['versionName'] ?? currentVersion;
        currentBuildNumber = info?['versionCode'] ?? currentBuildNumber;
        _abi = info?['abi'];
      }
    } catch (_) {
      /* Keep bundled defaults on unsupported hosts. */
    }
  }

  Future<UpdateCheckResult> checkForUpdate({bool silent = false}) async {
    if (isChecking) {
      return const UpdateCheckResult(
        UpdateCheckOutcome.failed,
        message: '正在检查更新',
      );
    }
    isChecking = true;
    lastError = null;
    notifyListeners();
    try {
      await _loadVersion();
      final response = await _dio.get(
        IwaraConstants.githubLatestReleaseApiUrl,
        options: Options(
          headers: {
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
          },
        ),
      );
      final release = AppReleaseInfo.fromGitHubJson(
        response.data,
        preferredAbi: _abi,
      );
      latestRelease = release;
      hasAvailableUpdate = isNewerVersion(
        remoteVersion: release.version,
        currentVersion: currentVersion,
        currentBuildNumber: currentBuildNumber,
      );
      return UpdateCheckResult(
        !hasAvailableUpdate
            ? UpdateCheckOutcome.upToDate
            : silent && settings.ignoredUpdateVersion == release.tagName
            ? UpdateCheckOutcome.ignored
            : UpdateCheckOutcome.updateAvailable,
        release: release,
      );
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 404) {
        latestRelease = null;
        hasAvailableUpdate = false;
        return const UpdateCheckResult(UpdateCheckOutcome.noRelease);
      }
      if (!silent) lastError = '检查更新失败，请检查网络或稍后重试';
      return UpdateCheckResult(UpdateCheckOutcome.failed, message: lastError);
    } finally {
      isChecking = false;
      notifyListeners();
    }
  }

  Future<void> ignoreRelease(AppReleaseInfo release) =>
      settings.setIgnoredUpdateVersion(release.tagName);
  void cancelDownload() => _token?.cancel();
  Future<String?> downloadApk(AppReleaseInfo release) async {
    if (isDownloading || release.downloadUrl == null) return null;
    final token = _token = CancelToken();
    isDownloading = true;
    downloadedBytes = 0;
    totalBytes = release.assetSizeBytes ?? 0;
    lastError = null;
    downloadedApkPath = null;
    notifyListeners();
    File? part;
    try {
      final root = await (tempDirProvider ?? getTemporaryDirectory)();
      final dir = await Directory(
        '${root.path}/updates',
      ).create(recursive: true);
      final name = '${release.tagName}-${release.assetName}'.replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '_',
      );
      final file = File('${dir.path}/$name');
      part = File('${file.path}.part');
      Future<bool> valid(File f) async {
        final size = await f.length();
        return size > 0 &&
            (release.assetSizeBytes == null ||
                size == release.assetSizeBytes) &&
            (release.sha256 == null ||
                (await sha256.bind(f.openRead()).first).toString() ==
                    release.sha256);
      }

      if (!await file.exists() ||
          release.assetSizeBytes == null ||
          !await valid(file)) {
        if (await file.exists()) await file.delete();
        await _dio.download(
          release.downloadUrl!,
          part.path,
          cancelToken: token,
          onReceiveProgress: (n, t) {
            downloadedBytes = n;
            if (t > 0) totalBytes = t;
            notifyListeners();
          },
        );
        if (!await valid(part)) throw const FormatException();
        if (token.isCancelled) return null;
        await part.rename(file.path);
      }
      downloadedBytes = totalBytes = await file.length();
      if (token.isCancelled) return null;
      return downloadedApkPath = file.path;
    } catch (e) {
      if (!token.isCancelled) {
        lastError = e is FormatException
            ? '安装包校验失败，请重新下载'
            : '下载失败，请重试或前往 GitHub';
      }
      return null;
    } finally {
      try {
        if (part != null && await part.exists()) await part.delete();
      } on FileSystemException catch (_) {}
      _token = null;
      isDownloading = false;
      notifyListeners();
    }
  }

  Future<ApkInstallStatus> installDownloadedApk(String path) async {
    if (!canInstall) return ApkInstallStatus.unsupportedPlatform;
    try {
      final status =
          await (apkInstaller?.call(path) ??
              _channel.invokeMethod<String>('installApk', {'path': path}));
      return switch (status) {
        'started' => ApkInstallStatus.started,
        'needs_permission' => ApkInstallStatus.needsPermission,
        _ => ApkInstallStatus.failed,
      };
    } catch (_) {
      return ApkInstallStatus.failed;
    }
  }
}
