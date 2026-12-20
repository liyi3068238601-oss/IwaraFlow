import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:provider/provider.dart';

enum _VerifyPageStatus {
  loading,
  challenge,
  ready,
}

/// 可见交互式浏览器验证页：供用户在需要时自行完成网页检查并同步真实浏览器 UA 与会话 Cookie。
class BrowserVerifyPage extends StatefulWidget {
  const BrowserVerifyPage({super.key, this.initialUrl});

  final String? initialUrl;

  @override
  State<BrowserVerifyPage> createState() => _BrowserVerifyPageState();
}

class _BrowserVerifyPageState extends State<BrowserVerifyPage> {
  InAppWebViewController? _webViewController;
  double _progress = 0;
  bool _syncing = false;
  _VerifyPageStatus _status = _VerifyPageStatus.loading;
  late String _currentUrl;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsStore>();
    _currentUrl = widget.initialUrl ?? _defaultApiTestUrl(settings);
  }

  String _defaultApiTestUrl(SettingsStore settings) =>
      '${settings.effectiveApiBaseUrl}/videos?sort=trending&limit=1';

  Future<void> _inspectPageStatus() async {
    try {
      final raw = await _webViewController?.evaluateJavascript(
        source:
            'JSON.stringify({title: document.title || "", text: (document.body && document.body.innerText || "").slice(0, 600)})',
      );
      if (!mounted) return;
      String title = '';
      String text = '';
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          title = decoded['title']?.toString() ?? '';
          text = decoded['text']?.toString() ?? '';
        }
      }

      final combined = '$title\n$text';
      final lower = combined.toLowerCase();
      final isChallenge = lower.contains('just a moment') ||
          lower.contains('cf_chl_opt') ||
          lower.contains('challenge-platform') ||
          lower.contains('verify you are human');

      setState(() {
        if (isChallenge) {
          _status = _VerifyPageStatus.challenge;
        } else if (text.contains('"results"') ||
            text.contains('"errors.notFound"') ||
            combined.trim().isNotEmpty) {
          _status = _VerifyPageStatus.ready;
        }
      });
    } catch (_) {
      if (mounted && _progress >= 1.0) {
        setState(() => _status = _VerifyPageStatus.ready);
      }
    }
  }

  Future<void> _loadUrl(String url) async {
    setState(() {
      _currentUrl = url;
      _status = _VerifyPageStatus.loading;
      _progress = 0;
    });
    await _webViewController?.loadUrl(
      urlRequest: URLRequest(url: WebUri(url)),
    );
  }

  Future<void> _syncSessionAndClose() async {
    if (_syncing) return;
    setState(() => _syncing = true);

    final settings = context.read<SettingsStore>();
    final apiClient = context.read<IwaraApiClient>();
    final cookieManager = CookieManager.instance();

    try {
      String? userAgent;
      final uaResult = await _webViewController?.evaluateJavascript(
        source: 'navigator.userAgent',
      );
      if (uaResult is String && uaResult.trim().isNotEmpty) {
        userAgent = uaResult.trim();
      }

      final urlsToRead = <String>{
        _currentUrl,
        settings.effectiveApiBaseUrl,
        settings.site.baseUrl,
        IwaraConstants.imageBaseUrl,
        IwaraConstants.fileBaseUrl,
      };

      final cookiesByName = <String, io.Cookie>{};
      for (final rawUrl in urlsToRead) {
        final uri = Uri.tryParse(rawUrl);
        if (uri == null || !uri.hasScheme) continue;
        final webCookies = await cookieManager.getCookies(url: WebUri(rawUrl));
        for (final c in webCookies) {
          final name = c.name.trim();
          if (name.isEmpty) continue;
          final cookie = io.Cookie(name, c.value?.toString() ?? '')
            ..path = '/'
            ..httpOnly = c.isHttpOnly ?? false
            ..secure = c.isSecure ?? false;
          if (c.domain != null && c.domain!.trim().isNotEmpty) {
            cookie.domain = c.domain!.trim();
          }
          cookiesByName[name] = cookie;
        }
      }

      final dedupedCookies = cookiesByName.values.toList();
      final apiUri = Uri.parse(settings.effectiveApiBaseUrl);
      await apiClient.saveExternalCookies(
        apiUri,
        dedupedCookies,
        userAgent: userAgent,
      );

      final hasClearance = cookiesByName.containsKey('cf_clearance');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            dedupedCookies.isEmpty
                ? '已同步真实浏览器 UA（当前页面无需额外验证 Cookie）'
                : hasClearance
                    ? '已同步 ${dedupedCookies.length} 条 Cookie（含 cf_clearance）与浏览器 UA'
                    : '已同步 ${dedupedCookies.length} 条会话 Cookie 与浏览器 UA',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('同步会话失败：$e')),
      );
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore>();
    final theme = Theme.of(context);
    final apiTestUrl = _defaultApiTestUrl(settings);
    final siteHomeUrl = settings.site.baseUrl;

    return Scaffold(
      appBar: AppBar(
        title: const Text('浏览器验证'),
        actions: <Widget>[
          IconButton(
            tooltip: '刷新页面',
            onPressed: () => _webViewController?.reload(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              onPressed: _syncing ? null : _syncSessionAndClose,
              icon: _syncing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded, size: 17),
              label: const Text('完成同步'),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_progress > 0 && _progress < 1)
            LinearProgressIndicator(value: _progress, minHeight: 2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _StatusIndicatorRow(status: _status),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    ActionChip(
                      label: const Text('API 测试页'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _loadUrl(apiTestUrl),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      label: const Text('官网首页'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _loadUrl(siteHomeUrl),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _currentUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(_currentUrl)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
              ),
              onWebViewCreated: (controller) {
                _webViewController = controller;
              },
              onLoadStart: (_, url) {
                if (!mounted) return;
                setState(() {
                  _status = _VerifyPageStatus.loading;
                  if (url != null) {
                    _currentUrl = url.toString();
                  }
                });
              },
              onProgressChanged: (_, progress) {
                if (mounted) {
                  setState(() => _progress = progress / 100.0);
                }
              },
              onLoadStop: (_, url) async {
                if (mounted && url != null) {
                  setState(() => _currentUrl = url.toString());
                }
                await _inspectPageStatus();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusIndicatorRow extends StatelessWidget {
  const _StatusIndicatorRow({required this.status});

  final _VerifyPageStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    switch (status) {
      case _VerifyPageStatus.loading:
        return Row(
          children: <Widget>[
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '正在加载页面...',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        );
      case _VerifyPageStatus.challenge:
        return Row(
          children: <Widget>[
            Icon(
              Icons.security_rounded,
              size: 16,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '检测到安全检查，请在下方手动完成验证后点击「完成同步」',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      case _VerifyPageStatus.ready:
        return Row(
          children: <Widget>[
            const Icon(
              Icons.check_circle_rounded,
              size: 16,
              color: Color(0xFF4ADE80),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '已连通服务器！请点击右上角「完成同步」返回刷新',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF4ADE80),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
    }
  }
}
