import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('IwaraApiClient external cookie & UA sync', () {
    late SettingsStore settings;
    late CookieJar cookieJar;
    late IwaraApiClient client;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      settings = await SettingsStore.create();
      cookieJar = CookieJar();
      client = IwaraApiClient(
        settings: settings,
        dio: Dio(),
        cookieJar: cookieJar,
      );
    });

    test('persists Android-style cookies across API paths and media hosts',
        () async {
      const customUa =
          'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 Chrome/134.0.0.0 Mobile Safari/537.36';
      final sourceUri = Uri.parse(
        'https://apiq.iwara.tv/videos?sort=trending&limit=1',
      );

      final incomingCookies = <Cookie>[
        // 模拟 Android CookieManager 返回的空 domain / 空 path Cookie
        Cookie('cf_clearance', 'clear_token_123'),
        Cookie('__cf_bm', 'bm_token_456')..domain = '.iwara.tv',
      ];

      await client.saveExternalCookies(
        sourceUri,
        incomingCookies,
        userAgent: customUa,
      );

      expect(settings.userAgent, customUa);

      // 1. 检查 apiq.iwara.tv 不同路径（非 /videos）
      final videoDetailCookies = await cookieJar.loadForRequest(
        Uri.parse('https://apiq.iwara.tv/video/abc123'),
      );
      expect(
        videoDetailCookies.map((c) => '${c.name}=${c.value}'),
        containsAll(<String>[
          'cf_clearance=clear_token_123',
          '__cf_bm=bm_token_456',
        ]),
      );

      final searchCookies = await cookieJar.loadForRequest(
        Uri.parse('https://apiq.iwara.tv/search?type=videos&query=mmd'),
      );
      expect(
        searchCookies.any((c) => c.name == 'cf_clearance'),
        isTrue,
      );

      // 2. 检查图片与文件域名以及 buildMediaHeaders / cachedMediaHeaders
      final imgHeaders = await client.buildMediaHeaders(
        targetUri: Uri.parse('https://i.iwara.tv/image/thumbnail/123/00.jpg'),
      );
      expect(imgHeaders['Cookie'], contains('cf_clearance=clear_token_123'));
      expect(imgHeaders['User-Agent'], customUa);

      final fileHeaders = await client.buildMediaHeaders(
        targetUri: Uri.parse('https://files.iwara.tv/file/123?expires=999'),
      );
      expect(fileHeaders['Cookie'], contains('cf_clearance=clear_token_123'));

      final cachedHeaders = client.cachedMediaHeaders();
      expect(cachedHeaders['Cookie'], contains('cf_clearance=clear_token_123'));
      expect(cachedHeaders['User-Agent'], customUa);
    });

    test('updates User-Agent even when external cookie list is empty',
        () async {
      const realWebViewUa = 'Mozilla/5.0 (Linux; Android 15) CustomWebView/1.0';
      await client.saveExternalCookies(
        Uri.parse('https://apiq.iwara.tv/videos?sort=trending&limit=1'),
        const <Cookie>[],
        userAgent: realWebViewUa,
      );

      expect(settings.userAgent, realWebViewUa);
      expect(client.cachedMediaHeaders()['User-Agent'], realWebViewUa);
    });
  });
}
