import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/farm_simulation.dart';

/// A responsive, animated top-down farm illustration inspired by cozy
/// pixel-art farm management games. Taps are mapped to the illustrated zones.
class PixelFarmMap extends StatelessWidget {
  const PixelFarmMap({
    super.key,
    required this.phase,
    required this.selectedZone,
    required this.crops,
    required this.animals,
    required this.weatherCode,
    required this.isDay,
    required this.onZoneSelected,
  });

  final double phase;
  final String selectedZone;
  final List<FarmCrop> crops;
  final List<FarmAnimal> animals;
  final int weatherCode;
  final bool isDay;
  final ValueChanged<String> onZoneSelected;

  String _zoneAt(Offset p, Size size) {
    final x = p.dx / size.width;
    final y = p.dy / size.height;
    if (y < .34) return x < .49 ? 'Farmhouse' : 'Tomato Field';
    if (y < .67) return x < .49 ? 'Vegetable Field' : 'Corn Field';
    return x < .49 ? 'Animal Area' : 'Water Tank';
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 360 / 300,
    child: LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => onZoneSelected(_zoneAt(details.localPosition, size)),
        child: CustomPaint(
          size: size,
          painter: _PixelFarmPainter(
            phase: phase,
            selectedZone: selectedZone,
            crops: crops,
            animals: animals,
            weatherCode: weatherCode,
            isDay: isDay,
          ),
        ),
      );
    }),
  );
}

class _PixelFarmPainter extends CustomPainter {
  _PixelFarmPainter({
    required this.phase,
    required this.selectedZone,
    required this.crops,
    required this.animals,
    required this.weatherCode,
    required this.isDay,
  });

  final double phase;
  final String selectedZone;
  final List<FarmCrop> crops;
  final List<FarmAnimal> animals;
  final int weatherCode;
  final bool isDay;

  bool get _isSnow => weatherCode >= 71 && weatherCode <= 86;
  bool get _isRain => (weatherCode >= 51 && weatherCode <= 67) || (weatherCode >= 80 && weatherCode <= 82) || weatherCode >= 95;
  bool get _isCloudy => weatherCode >= 2;

  static const _outline = Color(0xFF47744B);
  static const _grass = Color(0xFF9BCB75);
  static const _grassLight = Color(0xFFB7D98C);
  static const _soil = Color(0xFF79533B);
  static const _path = Color(0xFFD9C89A);

  void _rect(Canvas c, double x, double y, double w, double h, Color color, {double r = 0}) {
    final p = Paint()..color = color;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), p);
  }

  void _circle(Canvas c, double x, double y, double radius, Color color) {
    c.drawCircle(Offset(x, y), radius, Paint()..color = color);
  }

  void _oval(Canvas c, Rect rect, Color color) { c.drawOval(rect, Paint()..color = color); }

  void _line(Canvas c, Offset a, Offset b, Color color, double width) {
    c.drawLine(a, b, Paint()..color = color..strokeWidth = width..strokeCap = StrokeCap.square);
  }

  void _text(Canvas c, String text, double x, double y, {double size = 8, Color color = const Color(0xFF31553A)}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color, letterSpacing: .1)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 100);
    tp.paint(c, Offset(x, y));
  }

  void _tree(Canvas c, double x, double y, double s) {
    _rect(c, x - 2*s, y + 4*s, 4*s, 8*s, const Color(0xFF8C6542), r: 1);
    _circle(c, x, y, 8*s, const Color(0xFF39794B));
    _circle(c, x - 5*s, y + 2*s, 5*s, const Color(0xFF55975A));
    _circle(c, x + 5*s, y + 3*s, 5*s, const Color(0xFF72A95E));
    _circle(c, x - 2*s, y - 3*s, 2*s, const Color(0xFF9CCB73));
  }

  void _house(Canvas c, Rect r) {
    _rect(c, r.left, r.top + 17, r.width, r.height - 17, const Color(0xFFE8D6A8), r: 3);
    _rect(c, r.left - 3, r.top + 12, r.width + 6, r.height * .42, const Color(0xFFB94E3D), r: 3);
    final roof = Path()..moveTo(r.left - 4, r.top + 14)..lineTo(r.center.dx, r.top - 2)..lineTo(r.right + 4, r.top + 14)..close();
    c.drawPath(roof, Paint()..color = const Color(0xFF873E35));
    _rect(c, r.center.dx - 7, r.bottom - 22, 14, 22, const Color(0xFF70452F), r: 2);
    _rect(c, r.left + 7, r.top + 27, 10, 10, const Color(0xFF9DD5D4), r: 1);
    _rect(c, r.right - 17, r.top + 27, 10, 10, const Color(0xFF9DD5D4), r: 1);
    _line(c, Offset(r.left + 7, r.top + 32), Offset(r.left + 17, r.top + 32), Colors.white, 1);
    _line(c, Offset(r.left + 12, r.top + 27), Offset(r.left + 12, r.top + 37), Colors.white, 1);
  }

  void _plot(Canvas c, Rect r, {required Color leaf, required int rows, required int cols, required double growth, required bool selected}) {
    c.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(0, 3)).inflate(4), const Radius.circular(10)),
      Paint()..color = const Color(0xFF486D42).withValues(alpha: .20)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    _rect(c, r.left - 4, r.top - 4, r.width + 8, r.height + 8, const Color(0xFF8A6845), r: 10);
    _rect(c, r.left, r.top, r.width, r.height, const Color(0xFF986A49), r: 7);
    final cellW = r.width / cols, cellH = r.height / rows;
    for (var row = 0; row < rows; row++) {
      final rowY = r.top + cellH * row;
      _line(c, Offset(r.left + 3, rowY + cellH * .92), Offset(r.right - 3, rowY + cellH * .92), const Color(0xFF704B36).withValues(alpha: .4), 1);
      for (var col = 0; col < cols; col++) {
        final x = r.left + cellW * (col + .5), y = rowY + cellH * .53;
        final sway = math.sin(phase * math.pi * 2 + row * .8 + col * .6) * (growth > 0 ? 1.0 : .2);
        final h = 2.5 + growth * 5.5;
        _circle(c, x, y + 1, 3.4, const Color(0xFF533F2F).withValues(alpha: .18));
        _line(c, Offset(x, y + 1), Offset(x, y - h + sway), const Color(0xFF477A3F), 1.5);
        _oval(c, Rect.fromCenter(center: Offset(x - 2.2, y - h * .62 + sway), width: 5.5 + growth * 2, height: 3.6 + growth * 1.7), leaf);
        _oval(c, Rect.fromCenter(center: Offset(x + 2.2, y - h * .78 + sway), width: 5.2 + growth * 2, height: 3.5 + growth * 1.7), Color.lerp(leaf, const Color(0xFFD8E99B), .24)!);
        if (growth > .78 && (row + col) % 4 == 0) _circle(c, x + 1, y - h - 2, 1.8, const Color(0xFFE7C65C));
      }
    }
    if (selected) c.drawRRect(RRect.fromRectAndRadius(r.inflate(6), const Radius.circular(10)), Paint()..color = const Color(0xFF245C3D)..style = PaintingStyle.stroke..strokeWidth = 2.4);
  }

  void _animal(Canvas c, double x, double y, double s, Color body, {required String type}) {
    if (type == 'Chicken') {
      _circle(c, x, y, 4.2*s, const Color(0xFFC87943));
      _circle(c, x + 3*s, y - 3*s, 3.1*s, const Color(0xFFE0A65B));
      _circle(c, x + 2*s, y - 6*s, 1.7*s, const Color(0xFFB94D3B));
      _line(c, Offset(x + 5*s, y - 3*s), Offset(x + 8*s, y - 2*s), const Color(0xFFE8A33D), 1.5*s);
      _line(c, Offset(x - 1*s, y + 3*s), Offset(x - 1*s, y + 6*s), const Color(0xFF9B6839), 1*s);
      _line(c, Offset(x + 2*s, y + 3*s), Offset(x + 2*s, y + 6*s), const Color(0xFF9B6839), 1*s);
      _circle(c, x + 4*s, y - 4*s, .65*s, const Color(0xFF28372D));
      return;
    }
    if (type == 'Sheep') {
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        _circle(c, x + math.cos(a) * 3.3*s, y + math.sin(a) * 3*s, 3.1*s, body);
      }
      _circle(c, x + 5*s, y - 2*s, 2.6*s, const Color(0xFF8A6B52));
      _circle(c, x + 6*s, y - 2.5*s, .65*s, const Color(0xFF26382E));
    } else {
      _circle(c, x, y, 5.2*s, body);
      _circle(c, x + 4.5*s, y - 2*s, 2.7*s, body);
      _circle(c, x + 6*s, y - 3*s, .8*s, const Color(0xFF29382D));
      if (type == 'Cow') {
        _circle(c, x - 2*s, y - 1*s, 2*s, const Color(0xFF3B3C35));
        _circle(c, x + 3*s, y + 1*s, 1.5*s, const Color(0xFF3B3C35));
        _line(c, Offset(x + 3*s, y - 5*s), Offset(x + 5*s, y - 7*s), const Color(0xFFEDE5D4), 1.1*s);
      } else if (type == 'Goat') {
        _line(c, Offset(x + 2*s, y - 4*s), Offset(x + 1*s, y - 8*s), const Color(0xFFE5D4B5), 1.2*s);
        _line(c, Offset(x + 5*s, y - 4*s), Offset(x + 7*s, y - 8*s), const Color(0xFFE5D4B5), 1.2*s);
        _line(c, Offset(x + 7*s, y), Offset(x + 8*s, y + 3*s), const Color(0xFF8A6344), 1*s);
      }
      _rect(c, x - 3*s, y + 3*s, 1.5*s, 4*s, const Color(0xFF5B4637), r: .5);
      _rect(c, x + 1*s, y + 3*s, 1.5*s, 4*s, const Color(0xFF5B4637), r: .5);
    }
  }

  void _zoneLabel(Canvas c, String label, Rect r, bool active) {
    final bg = active ? const Color(0xFF245C3D) : const Color(0xFFF8F3E5);
    final fg = active ? Colors.white : const Color(0xFF31553A);
    final width = (label.length * 5.4 + 18).clamp(54.0, r.width - 8).toDouble();
    _rect(c, r.left + 5, r.top + 5, width, 17, bg, r: 8);
    _text(c, label, r.left + 12, r.top + 9, size: 7, color: fg);
  }

  FarmCrop? _pickFirst(Iterable<FarmCrop> items) => items.isEmpty ? null : items.first;

  void _weatherScene(Canvas c) {
    if (isDay && !_isCloudy) {
      final pulse = .92 + .08 * math.sin(phase * math.pi * 2);
      final center = const Offset(309, 48);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + phase * .12;
        _line(c, center + Offset(math.cos(a) * 13, math.sin(a) * 13),
          center + Offset(math.cos(a) * 17, math.sin(a) * 17),
          const Color(0xFFFFE5A0), 2);
      }
      _circle(c, center.dx, center.dy, 10 * pulse, const Color(0xFFFFD66E));
      _circle(c, center.dx - 3, center.dy - 3, 3, const Color(0xFFFFEAA9));
    } else if (!isDay) {
      _circle(c, 309, 48, 10, const Color(0xFFF2E9B9));
      _circle(c, 314, 44, 9, const Color(0xFF9BCB75));
      for (var i = 0; i < 5; i++) {
        final x = 285 + (i * 17.0);
        final y = 25.0 + ((i * 13) % 25);
        _circle(c, x, y, 1.1, const Color(0xFFF7F0D1));
      }
    }

    if (_isCloudy) {
      for (var i = 0; i < 3; i++) {
        final x = 225 + i * 39.0 + math.sin(phase * math.pi * 2 + i) * 5;
        final y = 77 + (i % 2) * 12.0;
        final cloud = _isRain ? const Color(0xFF718B91) : const Color(0xFFE9F0E7);
        _circle(c, x, y, 8, cloud);
        _circle(c, x + 8, y - 4, 10, cloud);
        _circle(c, x + 17, y, 7, cloud);
        _rect(c, x - 1, y, 19, 7, cloud, r: 4);
      }
    }

    if (_isRain || _isSnow) {
      for (var i = 0; i < 34; i++) {
        final x = (i * 53.0 + phase * 360 * (1 + (i % 3) * .12)) % 360;
        final y = (i * 79.0 + phase * 520 * (1 + (i % 4) * .08)) % 520;
        if (_isSnow) {
          _circle(c, x, y, 1.1 + (i % 3) * .45, const Color(0xFFF8FFFF).withValues(alpha: .86));
        } else {
          _line(c, Offset(x, y), Offset(x - 3, y + 8), const Color(0xFFB8E1ED).withValues(alpha: .72), 1.15);
        }
      }
      if (_isSnow) {
        _rect(c, 8, 8, 344, 3, const Color(0xFFEAF4F2).withValues(alpha: .7), r: 2);
      }
    }

    if (!isDay) {
      c.drawRect(const Rect.fromLTWH(7, 7, 346, 506),
        Paint()..color = const Color(0xFF172A3A).withValues(alpha: .16));
      _rect(c, 42, 67, 10, 10, const Color(0xFFFFD98A), r: 1);
      _rect(c, 101, 67, 10, 10, const Color(0xFFFFD98A), r: 1);
    }

    if (weatherCode >= 95 && phase > .45 && phase < .53) {
      _line(c, const Offset(260, 88), const Offset(250, 105), const Color(0xFFFFF4B8), 2.5);
      _line(c, const Offset(250, 105), const Offset(257, 105), const Color(0xFFFFF4B8), 2.5);
      _line(c, const Offset(257, 105), const Offset(246, 124), const Color(0xFFFFF4B8), 2.5);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 300);

    // A compact landscape farm plan matching the reference's six-zone layout.
    _rect(canvas, 0, 0, 360, 300, const Color(0xFF6F965B), r: 18);
    _rect(canvas, 6, 6, 348, 288, const Color(0xFFB4D58D), r: 14);
    for (var i = 0; i < 75; i++) {
      final x = 12 + ((i * 47) % 335).toDouble();
      final y = 12 + ((i * 29) % 275).toDouble();
      _oval(canvas, Rect.fromCenter(center: Offset(x, y), width: 5 + i % 3, height: 2.4),
        i.isEven ? const Color(0xFF9CC77B).withValues(alpha: .55) : const Color(0xFFC5DFA0).withValues(alpha: .5));
    }

    // Main gravel lanes with rounded intersections.
    _rect(canvas, 165, 7, 30, 286, const Color(0xFFE7D9B8), r: 13);
    _rect(canvas, 7, 91, 346, 24, const Color(0xFFE7D9B8), r: 12);
    _rect(canvas, 7, 190, 346, 24, const Color(0xFFE7D9B8), r: 12);
    _line(canvas, const Offset(180, 8), const Offset(180, 292), const Color(0xFFD2C19A), 1);
    _line(canvas, const Offset(8, 103), const Offset(352, 103), const Color(0xFFD2C19A), 1);

    // Top-left: farmhouse and garden.
    _rect(canvas, 17, 14, 135, 70, const Color(0xFF83AA68), r: 9);
    _tree(canvas, 28, 30, .75);
    _tree(canvas, 139, 27, .72);
    _house(canvas, const Rect.fromLTWH(52, 30, 67, 48));
    _rect(canvas, 42, 65, 10, 13, const Color(0xFFB5D58A), r: 3);
    for (var i = 0; i < 5; i++) {
      _circle(canvas, 45 + i * 8.0, 72 + math.sin(phase * 5 + i) * 1.2, 2.2, const Color(0xFFE9C76B));
    }

    // Top-right: tomato field.
    final tomato = _pickFirst(crops.where((c) => c.name.toLowerCase().contains('tomato') || c.field.toLowerCase().contains('tomato')));
    _plot(canvas, const Rect.fromLTWH(207, 17, 135, 67), leaf: const Color(0xFF69B84C), rows: 4, cols: 8, growth: (tomato?.progress ?? 55) / 100, selected: selectedZone == 'Tomato Field');
    for (var i = 0; i < 3; i++) _tree(canvas, 213 + i * 58.0, 14, .42);

    // Middle-left: vegetable beds.
    final veg = _pickFirst(crops.where((c) => ['lettuce','carrot','potato','spinach','vegetable'].any((n) => c.name.toLowerCase().contains(n)) || c.field.toLowerCase().contains('vegetable')));
    _plot(canvas, const Rect.fromLTWH(17, 122, 135, 61), leaf: const Color(0xFF9CCB50), rows: 3, cols: 8, growth: (veg?.progress ?? 55) / 100, selected: selectedZone == 'Vegetable Field');

    // Middle-right: corn rows with taller, narrow leaves.
    final corn = _pickFirst(crops.where((c) => c.name.toLowerCase().contains('corn') || c.field.toLowerCase().contains('corn')));
    _plot(canvas, const Rect.fromLTWH(207, 122, 135, 61), leaf: const Color(0xFFB1B84A), rows: 3, cols: 7, growth: (corn?.progress ?? 55) / 100, selected: selectedZone == 'Corn Field');

    // Bottom-left: fenced animal paddock with individual animated livestock.
    _rect(canvas, 17, 221, 135, 63, const Color(0xFF9CCB78), r: 9);
    _rect(canvas, 23, 227, 123, 51, const Color(0xFFB7D98C), r: 7);
    for (var i = 0; i < 8; i++) {
      final x = 22 + i * 17.0;
      _rect(canvas, x, 219, 2, 8, const Color(0xFF8B704E), r: 1);
      _rect(canvas, x, 276, 2, 8, const Color(0xFF8B704E), r: 1);
    }
    _line(canvas, const Offset(22, 221), const Offset(146, 221), const Color(0xFFE5D4AF), 2);
    _line(canvas, const Offset(22, 282), const Offset(146, 282), const Color(0xFFE5D4AF), 2);
    _rect(canvas, 27, 232, 24, 15, const Color(0xFFB94E3D), r: 3);
    _rect(canvas, 30, 235, 18, 9, const Color(0xFFD96A4F), r: 2);
    final animalCount = animals.length.clamp(0, 8);
    for (var i = 0; i < animalCount; i++) {
      final x = 65 + (i % 3) * 34.0 + math.sin(phase * math.pi * 2 + i) * 1.8;
      final y = 245 + (i ~/ 3) * 18.0 + math.cos(phase * math.pi * 2 + i) * 1.2;
      final animal = animals[i];
      final color = animal.type == 'Chicken' ? const Color(0xFFC87943) : animal.type == 'Sheep' ? const Color(0xFFF2EDE0) : animal.type == 'Goat' ? const Color(0xFFB78A5B) : const Color(0xFFF4F0E6);
      _animal(canvas, x, y, .9, color, type: animal.type);
    }

    // Bottom-right: water tank, pond and feed/storage shed.
    _rect(canvas, 207, 221, 135, 63, const Color(0xFF9CCB78), r: 9);
    _circle(canvas, 247, 251, 23, const Color(0xFF527D69));
    _circle(canvas, 247, 249, 20, const Color(0xFF4F9FC0));
    _circle(canvas, 247, 249, 15, const Color(0xFF70C0D5));
    _circle(canvas, 247 + math.sin(phase * math.pi * 2) * 3, 247, 4, const Color(0xFFB8E7E7));
    _circle(canvas, 294, 246, 15, const Color(0xFF4A9DBD));
    _circle(canvas, 294, 246, 11, const Color(0xFF6DC0D4));
    _rect(canvas, 315, 240, 20, 34, const Color(0xFF667A73), r: 4);
    _rect(canvas, 319, 245, 12, 7, const Color(0xFFB5D3C7), r: 2);
    _tree(canvas, 216, 275, .48);

    // Zone labels are always visible; selection gets a dark green pill and outline.
    _zoneLabel(canvas, 'Farmhouse', const Rect.fromLTWH(14, 9, 105, 26), selectedZone == 'Farmhouse');
    _zoneLabel(canvas, 'Tomato Field', const Rect.fromLTWH(204, 9, 130, 26), selectedZone == 'Tomato Field');
    _zoneLabel(canvas, 'Vegetables', const Rect.fromLTWH(14, 117, 110, 26), selectedZone == 'Vegetable Field');
    _zoneLabel(canvas, 'Corn Field', const Rect.fromLTWH(204, 117, 110, 26), selectedZone == 'Corn Field');
    _zoneLabel(canvas, 'Animal Area', const Rect.fromLTWH(14, 216, 110, 26), selectedZone == 'Animal Area');
    _zoneLabel(canvas, 'Water Tank', const Rect.fromLTWH(204, 216, 110, 26), selectedZone == 'Water Tank');

    // Weather particles and a subtle night tint stay behind the zone labels.
    if (_isRain || _isSnow) {
      for (var i = 0; i < 26; i++) {
        final x = (i * 53.0 + phase * 280) % 360;
        final y = (i * 31.0 + phase * 210) % 300;
        if (_isSnow) {
          _circle(canvas, x, y, 1.1 + (i % 3) * .35, const Color(0xFFF8FFFF).withValues(alpha: .8));
        } else {
          _line(canvas, Offset(x, y), Offset(x - 2, y + 6), const Color(0xFFB8E1ED).withValues(alpha: .7), 1);
        }
      }
    }
    if (!isDay) {
      canvas.drawRect(const Rect.fromLTWH(7, 7, 346, 286), Paint()..color = const Color(0xFF172A3A).withValues(alpha: .22));
      // A small moon and scattered stars make the night state immediately readable.
      _circle(canvas, 322, 39, 8, const Color(0xFFFFE9B5));
      _circle(canvas, 326, 35, 7, const Color(0xFF263D4B));
      for (final star in const [
        Offset(22, 48), Offset(151, 32), Offset(192, 42), Offset(337, 86),
        Offset(157, 155), Offset(196, 173), Offset(28, 199), Offset(336, 205),
        Offset(164, 270), Offset(192, 281),
      ]) {
        final twinkle = .55 + (math.sin(phase * math.pi * 2 + star.dx * .13) + 1) * .2;
        _circle(canvas, star.dx, star.dy, 1.05, const Color(0xFFFFF2C9).withValues(alpha: twinkle));
      }
      // Warm window halos and low path lighting switch on after dark.
      for (final point in const [Offset(80, 50), Offset(104, 50)]) {
        canvas.drawCircle(point, 11, Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFC76B).withValues(alpha: .38),
            const Color(0xFFFFC76B).withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: point, radius: 11)));
        _rect(canvas, point.dx - 4, point.dy - 4, 8, 8, const Color(0xFFFFD98A), r: 1);
      }
      for (final point in const [Offset(180, 82), Offset(180, 151), Offset(180, 222)]) {
        canvas.drawCircle(point, 15, Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFFD58A).withValues(alpha: .22),
            const Color(0xFFFFD58A).withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: point, radius: 15)));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PixelFarmPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.selectedZone != selectedZone ||
      oldDelegate.crops != crops ||
      oldDelegate.animals != animals ||
      oldDelegate.weatherCode != weatherCode ||
      oldDelegate.isDay != isDay;
}
