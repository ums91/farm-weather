import 'dart:math' as math;
import 'package:flutter/material.dart';

class FarmLandscape extends StatelessWidget {
  const FarmLandscape({super.key, required this.isDay, required this.weatherCode, this.height = 255, this.borderRadius = 22, this.showTag = true});
  final bool isDay;
  final int weatherCode;
  final double height;
  final double borderRadius;
  final bool showTag;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _FarmPainter(isDay: isDay, weatherCode: weatherCode),
          child: Stack(
            children: [
              if (showTag) const Positioned(left: 22, top: 18, child: _LandscapeTag()),
              if (showTag) const Positioned(right: 20, bottom: 18, child: _LandscapeCredit()),
            ],
          ),
        ),
      ),
    );
  }
}

class _LandscapeTag extends StatelessWidget {
  const _LandscapeTag();
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .88),
      borderRadius: BorderRadius.circular(30),
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.location_on, size: 15, color: Color(0xFF315B43)),
        SizedBox(width: 5),
        Text('YOUR FARM LANDSCAPE', style: TextStyle(
          color: Color(0xFF315B43), fontSize: 10, letterSpacing: 1.2,
          fontWeight: FontWeight.w800)),
      ]),
    ),
  );
}

class _LandscapeCredit extends StatelessWidget {
  const _LandscapeCredit();
  @override
  Widget build(BuildContext context) => const Text('Illustrative farm scene',
    style: TextStyle(color: Colors.white, fontSize: 10, shadows: [
      Shadow(color: Colors.black54, blurRadius: 5),
    ]));
}

class _FarmPainter extends CustomPainter {
  _FarmPainter({required this.isDay, required this.weatherCode});
  final bool isDay;
  final int weatherCode;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rainy = (weatherCode >= 51 && weatherCode <= 82) || weatherCode >= 95;
    final cloudy = weatherCode != 0;
    final sky = Paint()..shader = LinearGradient(
      colors: isDay
        ? (rainy ? [const Color(0xFF8FA6A8), const Color(0xFFD2D9D1)] : [const Color(0xFF8BC7D6), const Color(0xFFE4E8D4)])
        : [const Color(0xFF233C4A), const Color(0xFF71858A)],
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    final sunPaint = Paint()..color = const Color(0xFFFFD77A).withValues(alpha: cloudy ? .65 : 1);
    canvas.drawCircle(Offset(w * .79, h * .22), 27, sunPaint);
    final cloudPaint = Paint()..color = const Color(0xFFF5F5EE).withValues(alpha: rainy ? .88 : .9);
    _cloud(canvas, Offset(w * .55, h * .23), cloudPaint);
    _cloud(canvas, Offset(w * .18, h * .34), cloudPaint..color = cloudPaint.color.withValues(alpha: .72));

    final farHill = Paint()..color = const Color(0xFF8FAF83);
    final path = Path()..moveTo(0, h * .57)
      ..quadraticBezierTo(w * .25, h * .36, w * .48, h * .57)
      ..quadraticBezierTo(w * .73, h * .38, w, h * .55)
      ..lineTo(w, h)..lineTo(0, h)..close();
    canvas.drawPath(path, farHill);

    final field = Paint()..color = const Color(0xFF6F9659);
    canvas.drawRect(Rect.fromLTWH(0, h * .68, w, h * .32), field);
    final rows = Paint()..color = const Color(0xFFB7A071)..strokeWidth = 3;
    for (var i = 0; i < 8; i++) {
      final x = w * (.48 + i * .075);
      canvas.drawLine(Offset(x, h * .68), Offset(x - 28, h), rows);
    }
    final crop = Paint()..color = const Color(0xFFB6C77A)..strokeWidth = 2;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 5; c++) {
        final x = w * (.53 + c * .075) - r * 9;
        final y = h * (.76 + r * .075);
        canvas.drawLine(Offset(x, y + 5), Offset(x, y - 4), crop);
        canvas.drawCircle(Offset(x - 4, y - 2), 3, crop);
        canvas.drawCircle(Offset(x + 4, y - 1), 3, crop);
      }
    }

    _barn(canvas, Rect.fromLTWH(w * .34, h * .43, w * .18, h * .28));
    _tree(canvas, Offset(w * .13, h * .59), 1.0);
    _tree(canvas, Offset(w * .88, h * .56), .9);
    _tree(canvas, Offset(w * .25, h * .64), .65);
    _windmill(canvas, Offset(w * .72, h * .54));

    if (rainy) {
      final rain = Paint()..color = const Color(0xFFDCE9EF).withValues(alpha: .65)..strokeWidth = 1.5;
      for (var i = 0; i < 45; i++) {
        final x = (i * 37.0) % w;
        final y = (i * 19.0) % (h * .62);
        canvas.drawLine(Offset(x, y), Offset(x - 4, y + 10), rain);
      }
    }
  }

  void _cloud(Canvas canvas, Offset p, Paint paint) {
    canvas.drawCircle(p, 17, paint);
    canvas.drawCircle(p.translate(18, -7), 22, paint);
    canvas.drawCircle(p.translate(39, 1), 15, paint);
    canvas.drawRect(Rect.fromLTWH(p.dx - 1, p.dy, 42, 16), paint);
  }

  void _barn(Canvas canvas, Rect r) {
    final body = Paint()..color = const Color(0xFF9E5142);
    final roof = Paint()..color = const Color(0xFF573A35);
    canvas.drawRect(r, body);
    final roofPath = Path()..moveTo(r.left - 7, r.top + 3)
      ..lineTo(r.center.dx, r.top - 23)..lineTo(r.right + 7, r.top + 3)..close();
    canvas.drawPath(roofPath, roof);
    final door = Paint()..color = const Color(0xFFF2E8D4);
    canvas.drawRect(Rect.fromLTWH(r.left + r.width*.25, r.top+r.height*.48, r.width*.5, r.height*.52), door);
    final red = Paint()..color = const Color(0xFF9E5142);
    canvas.drawRect(Rect.fromLTWH(r.left+r.width*.29, r.top+r.height*.52, r.width*.42, r.height*.48), red);
    final trim = Paint()..color = const Color(0xFFF4EBDD)..strokeWidth = 2;
    canvas.drawLine(Offset(r.left+r.width*.3, r.bottom-2), Offset(r.right-r.width*.3, r.top+r.height*.54), trim);
    canvas.drawLine(Offset(r.right-r.width*.3, r.bottom-2), Offset(r.left+r.width*.3, r.top+r.height*.54), trim);
  }

  void _tree(Canvas canvas, Offset p, double scale) {
    canvas.drawRect(Rect.fromCenter(center: p.translate(0, 17*scale), width: 7*scale, height: 29*scale),
      Paint()..color = const Color(0xFF70533B));
    final leaves = Paint()..color = const Color(0xFF3F704A);
    canvas.drawCircle(p.translate(0, -4*scale), 22*scale, leaves);
    canvas.drawCircle(p.translate(-13*scale, 5*scale), 15*scale, leaves..color = const Color(0xFF568253));
    canvas.drawCircle(p.translate(13*scale, 5*scale), 15*scale, leaves..color = const Color(0xFF4D7C4C));
  }

  void _windmill(Canvas canvas, Offset p) {
    final hub = Paint()..color = const Color(0xFFEDE9D8);
    final blade = Paint()..color = const Color(0xFFF3F0E5)..strokeWidth = 3;
    canvas.drawLine(p, p.translate(0, 38), Paint()..color = const Color(0xFFE5E0D0)..strokeWidth = 5);
    for (var i = 0; i < 4; i++) {
      final a = i * 1.5708 + .35;
      canvas.drawLine(p, p.translate(23 * _cos(a), 23 * _sin(a)), blade);
    }
    canvas.drawCircle(p, 4, hub);
  }

  double _cos(double x) => math.cos(x);
  double _sin(double x) => math.sin(x);

  @override
  bool shouldRepaint(covariant _FarmPainter oldDelegate) =>
      oldDelegate.isDay != isDay || oldDelegate.weatherCode != weatherCode;
}

