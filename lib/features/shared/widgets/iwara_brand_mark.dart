import 'package:flutter/material.dart';

/// Pure-Flutter vector rendering of the IwaraFlow **P2-a · 绯樱连字 `if`** brand mark.
///
/// Coordinates follow the canonical `1024 × 1024` master in
/// `assets/brand/iwaraflow_icon.svg` with zero runtime asset decoding.
class IwaraBrandMark extends StatelessWidget {
  const IwaraBrandMark({
    super.key,
    this.size = 28,
    this.color,
    this.tightCrop = true,
  }) : _isTile = false,
       backgroundColor = null,
       foregroundColor = null,
       borderRadius = null;

  /// Rounded-square app icon tile matching the Android/iOS launcher icon.
  const IwaraBrandMark.tile({
    super.key,
    this.size = 36,
    this.backgroundColor = const Color(0xFFF25C8A),
    this.foregroundColor = Colors.white,
    this.borderRadius,
  }) : _isTile = true,
       color = null,
       tightCrop = false;

  static const Color brandPink = Color(0xFFF25C8A);
  static const Color brandPinkDark = Color(0xFFFF74A4);

  final double size;
  final Color? color;
  final bool tightCrop;
  final bool _isTile;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glyphColor = _isTile
        ? (foregroundColor ?? Colors.white)
        : (color ?? (isDark ? brandPinkDark : brandPink));

    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _IwaraBrandMarkPainter(
          glyphColor: glyphColor,
          backgroundColor: _isTile ? (backgroundColor ?? brandPink) : null,
          borderRadius: _isTile ? (borderRadius ?? size * 0.23) : 0,
          tightCrop: tightCrop,
        ),
      ),
    );
  }
}

class _IwaraBrandMarkPainter extends CustomPainter {
  const _IwaraBrandMarkPainter({
    required this.glyphColor,
    required this.backgroundColor,
    required this.borderRadius,
    required this.tightCrop,
  });

  static const double _canonicalSize = 1024.0;
  // Exact glyph bounds: x in [214, 806], y in [186, 828].
  static const double _glyphWidth = 592.0;
  static const double _glyphHeight = 642.0;
  static const double _glyphCenterX = 510.0;
  static const double _glyphCenterY = 507.0;

  final Color glyphColor;
  final Color? backgroundColor;
  final double borderRadius;
  final bool tightCrop;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final bg = backgroundColor;

    if (bg != null) {
      final rrect = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(borderRadius),
      );
      canvas.drawRRect(rrect, Paint()..color = bg);
      canvas.clipRRect(rrect);
    }

    canvas.save();
    if (tightCrop) {
      final scale = side / (_glyphHeight > _glyphWidth ? _glyphHeight : _glyphWidth);
      canvas.translate(
        size.width / 2 - _glyphCenterX * scale,
        size.height / 2 - _glyphCenterY * scale,
      );
      canvas.scale(scale);
    } else {
      final scale = side / _canonicalSize;
      canvas.translate(
        (size.width - side) / 2,
        (size.height - side) / 2,
      );
      canvas.scale(scale);
    }

    final paint = Paint()
      ..color = glyphColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawCircle(const Offset(324, 263), 77, paint);
    canvas.drawPath(_buildLigaturePath(), paint);
    canvas.restore();
  }

  Path _buildLigaturePath() {
    return Path()
      ..moveTo(240, 414)
      ..lineTo(496, 414)
      ..arcToPoint(
        const Offset(508, 402),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..lineTo(508, 352)
      ..cubicTo(508, 236, 570, 186, 678, 186)
      ..lineTo(786, 186)
      ..arcToPoint(
        const Offset(806, 206),
        radius: const Radius.circular(20),
        clockwise: true,
      )
      ..lineTo(806, 296)
      ..arcToPoint(
        const Offset(786, 316),
        radius: const Radius.circular(20),
        clockwise: true,
      )
      ..lineTo(694, 316)
      ..cubicTo(662, 316, 652, 330, 652, 362)
      ..lineTo(652, 402)
      ..arcToPoint(
        const Offset(664, 414),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..lineTo(752, 414)
      ..arcToPoint(
        const Offset(778, 440),
        radius: const Radius.circular(26),
        clockwise: true,
      )
      ..lineTo(778, 514)
      ..arcToPoint(
        const Offset(752, 540),
        radius: const Radius.circular(26),
        clockwise: true,
      )
      ..lineTo(664, 540)
      ..arcToPoint(
        const Offset(652, 552),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..lineTo(652, 794)
      ..arcToPoint(
        const Offset(618, 828),
        radius: const Radius.circular(34),
        clockwise: true,
      )
      ..lineTo(542, 828)
      ..arcToPoint(
        const Offset(508, 794),
        radius: const Radius.circular(34),
        clockwise: true,
      )
      ..lineTo(508, 552)
      ..arcToPoint(
        const Offset(496, 540),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..lineTo(408, 540)
      ..arcToPoint(
        const Offset(396, 552),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..lineTo(396, 794)
      ..arcToPoint(
        const Offset(362, 828),
        radius: const Radius.circular(34),
        clockwise: true,
      )
      ..lineTo(286, 828)
      ..arcToPoint(
        const Offset(252, 794),
        radius: const Radius.circular(34),
        clockwise: true,
      )
      ..lineTo(252, 552)
      ..arcToPoint(
        const Offset(240, 540),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..arcToPoint(
        const Offset(214, 514),
        radius: const Radius.circular(26),
        clockwise: true,
      )
      ..lineTo(214, 440)
      ..arcToPoint(
        const Offset(240, 414),
        radius: const Radius.circular(26),
        clockwise: true,
      )
      ..close();
  }

  @override
  bool shouldRepaint(covariant _IwaraBrandMarkPainter oldDelegate) {
    return oldDelegate.glyphColor != glyphColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.tightCrop != tightCrop;
  }
}
