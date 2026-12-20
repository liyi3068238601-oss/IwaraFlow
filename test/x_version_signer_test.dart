import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/x_version_signer.dart';

void main() {
  group('XVersionSigner', () {
    test('calculates expected SHA-1 X-Version hash from fileUrl', () {
      const uuid = '581d12b5-46f4-4f15-beb2-cfe2cde5d13d';
      const expires = '1700000000';
      const url =
          'https://files.iwara.tv/file/$uuid?expires=$expires&hash=abc123';

      final expected = sha1
          .convert(
            utf8.encode(
              '${uuid}_${expires}_${IwaraConstants.defaultXVersionSalt}',
            ),
          )
          .toString();

      final actual = XVersionSigner.calculate(url);
      expect(actual, expected);
      expect(actual.length, 40);
    });

    test('throws ArgumentError when expires or path is missing', () {
      expect(
        () => XVersionSigner.calculate('https://files.iwara.tv/file/abc'),
        throwsArgumentError,
      );
      expect(
        () => XVersionSigner.calculate('https://files.iwara.tv?expires=123'),
        throwsArgumentError,
      );
    });

    test('normalizes protocol-relative URLs', () {
      expect(
        XVersionSigner.normalizeUrl('  //files.iwara.tv/file/123  '),
        'https://files.iwara.tv/file/123',
      );
      expect(
        XVersionSigner.normalizeUrl('https://files.iwara.tv/file/123'),
        'https://files.iwara.tv/file/123',
      );
      expect(XVersionSigner.normalizeUrl(null), '');
      expect(XVersionSigner.normalizeUrl('   '), '');
    });

    test('detects expired and near-expiry signed URLs', () {
      final now = DateTime.utc(2026, 12, 3, 12, 0, 0);
      final pastEpoch =
          now.subtract(const Duration(seconds: 10)).millisecondsSinceEpoch ~/
              1000;
      final nearEpoch =
          now.add(const Duration(seconds: 30)).millisecondsSinceEpoch ~/ 1000;
      final futureEpoch =
          now.add(const Duration(seconds: 180)).millisecondsSinceEpoch ~/ 1000;

      expect(
        XVersionSigner.isUrlExpired(
          'https://files.iwara.tv/v.mp4?expires=$pastEpoch',
          now: now,
        ),
        isTrue,
      );
      expect(
        XVersionSigner.isUrlExpired(
          'https://files.iwara.tv/v.mp4?expires=$nearEpoch',
          safetyBuffer: const Duration(seconds: 60),
          now: now,
        ),
        isTrue,
      );
      expect(
        XVersionSigner.isUrlExpired(
          'https://files.iwara.tv/v.mp4?expires=$futureEpoch',
          safetyBuffer: const Duration(seconds: 60),
          now: now,
        ),
        isFalse,
      );
      expect(
        XVersionSigner.isUrlExpired('https://files.iwara.tv/v.mp4', now: now),
        isFalse,
      );
    });
  });
}
