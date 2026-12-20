import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/services/auth_service.dart';
import 'package:provider/provider.dart';

class WebLoginSyncPage extends StatefulWidget {
  const WebLoginSyncPage({super.key});
  @override
  State<WebLoginSyncPage> createState() => _WebLoginSyncPageState();
}

class _WebLoginSyncPageState extends State<WebLoginSyncPage> {
  InAppWebViewController? _web;
  late final SettingsStore _settings = context.read<SettingsStore>();
  late final String _origin = _settings.site.baseUrl;
  bool _ready = false, _syncing = false;
  String? _error;
  Timer? _timer;
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Only export credentials after a user gesture on the selected site's origin.
  Future<String?> _read({bool export = false}) async {
    final raw = await _web?.evaluateJavascript(
      source:
          '''
 (() => {
 if (location.origin !== ${jsonEncode(_origin)}) return null;
 const read = key => {
 const value = localStorage.getItem(key);
 if (!value || value === 'null' || value === 'undefined') return '';
 try {const parsed = JSON.parse(value); return typeof parsed === 'string' ? parsed : '';} catch {return value;}
 };
 const refresh = read('token');
 const token = refresh || read('accessToken') || Object.keys(localStorage).map(read).find(v=>/^[a-zA-Z0-9_-]+[.][a-zA-Z0-9_-]+[.][a-zA-Z0-9_-]+\$/.test(v));
 if(!token) return null;
 return ${export ? "JSON.stringify({token,access:!refresh && !!read('accessToken'),ua:navigator.userAgent})" : "'ready'"};
 })()
 ''',
    );
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  Future<void> _inspect() async {
    if (_syncing) return;
    try {
      final ready = await _read() != null;
      if (mounted && ready != _ready) setState(() => _ready = ready);
    } catch (_) {
      /* A navigation may have replaced the current document. */
    }
  }

  Future<void> _finish() async {
    if (_syncing) return;
    final api = context.read<IwaraApiClient>();
    final auth = context.read<AuthService>();
    setState(() {
      _syncing = true;
      _error = null;
    });
    try {
      final raw = await _read(export: true);
      if (raw == null) {
        if (mounted) setState(() => _error = '请先在当前站点完成登录');
        return;
      }
      final session = jsonDecode(raw) as Map<String, dynamic>;
      final cookies = <String, io.Cookie>{};
      for (final origin in {
        _origin,
        _settings.effectiveApiBaseUrl,
        IwaraConstants.imageBaseUrl,
        IwaraConstants.fileBaseUrl,
      }) {
        for (final cookie in await CookieManager.instance().getCookies(
          url: WebUri(origin),
        )) {
          cookies[cookie.name] =
              io.Cookie(cookie.name, cookie.value?.toString() ?? '')
                ..path = '/'
                ..domain = cookie.domain
                ..httpOnly = cookie.isHttpOnly ?? false
                ..secure = cookie.isSecure ?? false;
        }
      }
      if (!mounted) return;
      await api.saveExternalCookies(
        Uri.parse(_origin),
        cookies.values.toList(),
        userAgent: session['ua'] as String,
      );
      if (!mounted) return;
      final ok = await auth.loginWithToken(
        token: session['token'] as String,
        isAccessToken: session['access'] == true,
      );
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        setState(() => _error = auth.lastError ?? '同步登录失败');
      }
    } catch (_) {
      if (mounted) setState(() => _error = '未能同步登录，请刷新网页后重试');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('网页登录'),
      actions: [
        IconButton(
          onPressed: () => _web?.reload(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri('$_origin/login')),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
              ),
              onWebViewCreated: (web) {
                _web = web;
                _timer = Timer.periodic(
                  const Duration(seconds: 2),
                  (_) => _inspect(),
                );
              },
              onLoadStop: (_, _) => _inspect(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              _error ?? (_ready ? '已检测到登录信息，请确认同步' : '请在官网完成登录，再同步到应用'),
            ),
          ),
          FilledButton(
            onPressed: _syncing ? null : _finish,
            child: Text(_syncing ? '同步中…' : '完成登录同步'),
          ),
        ],
      ),
    ),
  );
}
