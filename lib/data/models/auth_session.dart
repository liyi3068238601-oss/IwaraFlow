import 'dart:convert';

DateTime? parseJwtExpiry(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map) return null;
    final exp = num.tryParse('${payload['exp']}');
    if (exp == null || !exp.isFinite) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      (exp * 1000).floor(),
      isUtc: true,
    );
  } catch (_) {
    return null;
  }
}

// Opaque tokens have no local expiry. Let the API decide their validity.
bool isJwtExpired(
  String token, {
  Duration buffer = const Duration(minutes: 2),
}) {
  final expiry = parseJwtExpiry(token);
  return token.trim().isEmpty ||
      (expiry != null && !expiry.isAfter(DateTime.now().add(buffer)));
}
