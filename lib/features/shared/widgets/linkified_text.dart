import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 文本切分片段：普通文本或可点击外部链接。
class LinkTextPart {
  const LinkTextPart({required this.text, this.uri});

  final String text;
  final Uri? uri;

  bool get isLink => uri != null;
}

final RegExp _urlPattern = RegExp(
  r'(?:https?://|www\.)[^\s<>"`，。！？；：、（）【】《》「」『』\u3000-\u303F\uFF00-\uFFEF]+',
  caseSensitive: false,
);

const Set<String> _trailingTrimChars = <String>{
  '.',
  ',',
  '!',
  '?',
  ';',
  ':',
  ']',
  '}',
  '。',
  '，',
  '！',
  '？',
  '；',
  '：',
  '）',
  '》',
  '】',
  '、',
  '\'',
  '"',
};

/// 自动识别文本中的 `http(s)://` 与 `www.` 链接，并剥离末尾标点（保留成对括号）。
List<LinkTextPart> parseLinkifiedParts(String text) {
  if (text.isEmpty) return const <LinkTextPart>[];
  final parts = <LinkTextPart>[];
  var cursor = 0;

  for (final match in _urlPattern.allMatches(text)) {
    if (match.start > cursor) {
      parts.add(LinkTextPart(text: text.substring(cursor, match.start)));
    }
    var rawUrl = match.group(0)!;
    var suffix = '';
    while (rawUrl.isNotEmpty) {
      final last = rawUrl[rawUrl.length - 1];
      if (_trailingTrimChars.contains(last)) {
        suffix = '$last$suffix';
        rawUrl = rawUrl.substring(0, rawUrl.length - 1);
        continue;
      }
      if (last == ')') {
        final opens = '('.allMatches(rawUrl).length;
        final closes = ')'.allMatches(rawUrl).length;
        if (closes > opens) {
          suffix = '$last$suffix';
          rawUrl = rawUrl.substring(0, rawUrl.length - 1);
          continue;
        }
      }
      break;
    }

    final normalized = rawUrl.toLowerCase().startsWith('www.')
        ? 'https://$rawUrl'
        : rawUrl;
    final uri = Uri.tryParse(normalized);
    if (uri != null && uri.host.isNotEmpty) {
      parts.add(LinkTextPart(text: rawUrl, uri: uri));
    } else {
      parts.add(LinkTextPart(text: rawUrl));
    }
    if (suffix.isNotEmpty) {
      parts.add(LinkTextPart(text: suffix));
    }
    cursor = match.end;
  }

  if (cursor < text.length) {
    parts.add(LinkTextPart(text: text.substring(cursor)));
  }
  return parts;
}

/// 通用可选中富文本组件：自动高亮并允许点击链接在外部浏览器或对应应用打开。
class LinkifiedSelectableText extends StatefulWidget {
  const LinkifiedSelectableText({
    super.key,
    required this.text,
    this.style,
    this.linkStyle,
    this.maxLines,
    this.onOpenUri,
  });

  final String text;
  final TextStyle? style;
  final TextStyle? linkStyle;
  final int? maxLines;
  final Future<void> Function(Uri uri)? onOpenUri;

  @override
  State<LinkifiedSelectableText> createState() =>
      _LinkifiedSelectableTextState();
}

class _LinkifiedSelectableTextState extends State<LinkifiedSelectableText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  Future<void> _open(Uri uri) async {
    if (widget.onOpenUri != null) {
      await widget.onOpenUri!(uri);
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('无法打开链接：${uri.toString()}')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('无法打开链接：${uri.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final theme = Theme.of(context);
    final baseStyle = widget.style ?? theme.textTheme.bodyMedium;
    final effectiveLinkStyle =
        widget.linkStyle ??
        baseStyle?.copyWith(
          color: theme.colorScheme.primary,
          decoration: TextDecoration.underline,
          decorationColor: theme.colorScheme.primary.withValues(alpha: 0.7),
          fontWeight: FontWeight.w500,
        );

    final parts = parseLinkifiedParts(widget.text);
    final spans = <InlineSpan>[];
    for (final part in parts) {
      if (part.isLink) {
        final uri = part.uri!;
        final recognizer = TapGestureRecognizer()..onTap = () => _open(uri);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: part.text,
            style: effectiveLinkStyle,
            recognizer: recognizer,
          ),
        );
      } else {
        spans.add(TextSpan(text: part.text));
      }
    }

    final rootSpan = TextSpan(style: baseStyle, children: spans);
    if (widget.maxLines != null) {
      return Text.rich(
        rootSpan,
        maxLines: widget.maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    return SelectableText.rich(rootSpan);
  }
}
