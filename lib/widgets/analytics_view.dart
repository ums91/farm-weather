import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/farm_history.dart';
import '../services/farm_simulation.dart';
import 'farm_ui.dart';

/// "Stats" tab: how the farm is doing right now and how it has trended over recent farm hours.
class AnalyticsView extends StatelessWidget {
  const AnalyticsView({super.key, required this.farm, required this.samples});

  final FarmSimulation farm;
  final List<FarmSample> samples;

  static const _herdColors = [Color(0xFF267247), Color(0xFFF2B84B), Color(0xFF5B9FC0), Color(0xFFE86A5F), Color(0xFFB59BE8)];

  double _average(Iterable<double> values) => values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;

  Widget _title(String text, {Widget? trailing}) => Row(children: [
        Expanded(child: Text(text, style: const TextStyle(color: FarmPalette.ink, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -.45))),
        if (trailing != null) trailing,
      ]);

  List<String> _insights() {
    final out = <String>[];
    final dry = farm.crops.where((c) => c.progress < 100 && c.moisture < 40).length;
    final ready = farm.crops.where((c) => c.progress >= 100).length;
    final hungry = farm.animals.where((a) => a.hunger < 40).length;
    final thirsty = farm.animals.where((a) => a.hydration < 40).length;
    if (ready > 0) out.add('$ready crop${ready == 1 ? ' is' : 's are'} ready to harvest.');
    if (dry > 0) out.add('$dry field${dry == 1 ? ' has' : 's have'} dry soil. Water ${dry == 1 ? 'it' : 'them'} before growth stalls.');
    if (hungry > 0) out.add('$hungry animal${hungry == 1 ? ' is' : 's are'} hungry. Press Feed animals in the Animal Area.');
    if (thirsty > 0) out.add('$thirsty animal${thirsty == 1 ? ' is' : 's are'} thirsty. Top up their water.');
    if (farm.feedKg < 60) out.add('The feed store is low at ${farm.feedKg.round()} kg. Restock in the Market.');
    if (farm.waterLitres < 1500) out.add('The water tank is low at ${farm.waterLitres.round()} L. Buy water in the Market.');
    if (samples.length >= 2) {
      final gain = samples.last.coins - samples.first.coins;
      if (gain > 0) out.add('You earned ${gain.round()} coins over the last ${samples.length} farm hours.');
    }
    if (out.isEmpty) out.add('Everything looks healthy. Nice work!');
    return out;
  }

  Map<String, int> _activityCounts() {
    final counts = <String, int>{'Harvests': 0, 'Watering': 0, 'Feeding': 0, 'Sales': 0, 'Purchases': 0};
    for (final raw in farm.activity) {
      final text = (raw.contains('|') ? raw.split('|').last : raw).toLowerCase();
      if (text.contains('harvest')) {
        counts['Harvests'] = counts['Harvests']! + 1;
      } else if (text.contains('water')) {
        counts['Watering'] = counts['Watering']! + 1;
      } else if (text.contains('fed') || text.contains('feed')) {
        counts['Feeding'] = counts['Feeding']! + 1;
      } else if (text.contains('sold') || text.contains('sale')) {
        counts['Sales'] = counts['Sales']! + 1;
      } else if (text.contains('bought') || text.contains('purchas')) {
        counts['Purchases'] = counts['Purchases']! + 1;
      }
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    var step = 0;
    Widget rise(Widget child) => RiseIn(index: step++, child: child);
    final crops = farm.crops;
    final animals = farm.animals;
    final ready = crops.where((c) => c.progress >= 100).length;
    final avgHealth = _average(animals.map((a) => a.health));
    final avgProgress = _average(crops.map((c) => c.progress));
    final coinSeries = samples.map((s) => s.coins).toList();
    final coinDelta = coinSeries.length >= 2 ? coinSeries.last - coinSeries.first : 0.0;
    final byType = <String, List<double>>{};
    for (final a in animals) {
      byType.putIfAbsent(a.type, () => []).add(a.health);
    }
    final activity = _activityCounts();
    final maxActivity = activity.values.fold<int>(1, math.max);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      rise(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Farm insights', style: TextStyle(color: FarmPalette.ink, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -1)),
        const SizedBox(height: 3),
        Text('${farm.farmName} · Day ${farm.farmDay}', style: const TextStyle(color: FarmPalette.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ])),
      const SizedBox(height: 16),
      rise(TileGrid(children: [
        ConditionTile(
          icon: Icons.monetization_on_rounded,
          tint: FarmPalette.sun,
          label: 'Coins',
          value: '${farm.coins}',
          note: samples.length >= 2 ? '${coinDelta >= 0 ? '+' : ''}${coinDelta.round()} recently' : 'Spend them in the Market',
          visual: coinSeries.length > 1 ? MiniSparkline(values: coinSeries) : null,
        ),
        ConditionTile(
          icon: Icons.stars_rounded,
          tint: FarmPalette.green,
          label: 'Farm level',
          value: 'Lv ${farm.level}',
          note: '${250 - farm.experience % 250} XP to next',
          visual: VerticalMeter(value: (farm.experience % 250) / 250, color: FarmPalette.green),
        ),
        ConditionTile(
          icon: Icons.eco,
          tint: FarmPalette.green,
          label: 'Crops',
          value: '${crops.length}',
          note: '$ready ready · ${crops.length - ready} growing',
          visual: VerticalMeter(value: avgProgress / 100, color: FarmPalette.leaf),
        ),
        ConditionTile(
          icon: Icons.pets,
          tint: FarmPalette.soil,
          label: 'Animals',
          value: '${animals.length}',
          note: animals.isEmpty ? 'None yet' : '${avgHealth.round()}% avg health',
          visual: VerticalMeter(value: avgHealth / 100, color: FarmPalette.soil),
        ),
      ])),
      const SizedBox(height: 22),
      rise(_title('Trends', trailing: Text(samples.length < 2 ? 'Collecting data' : 'Last ${samples.length} farm hours', style: const TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700)))),
      const SizedBox(height: 8),
      rise(_TrendCard(title: 'Coins', color: FarmPalette.sun, values: coinSeries, unit: '')),
      const SizedBox(height: 10),
      rise(_TrendCard(title: 'Soil moisture', color: FarmPalette.soil, values: samples.map((s) => s.moisture).toList(), unit: '%')),
      const SizedBox(height: 10),
      rise(_TrendCard(title: 'Animal health', color: FarmPalette.green, values: samples.map((s) => s.health).toList(), unit: '%')),
      const SizedBox(height: 10),
      rise(_TrendCard(title: 'Water tank', color: FarmPalette.sky, values: samples.map((s) => s.water).toList(), unit: ' L')),
      const SizedBox(height: 22),
      rise(_title('Crop progress')),
      const SizedBox(height: 8),
      rise(crops.isEmpty
          ? const EmptyState(emoji: '🌱', title: 'No crops yet', message: 'Plant something in the Crops tab and its growth will show up here.')
          : FarmCard(
              padding: 16,
              child: Column(children: [
                for (var i = 0; i < crops.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == crops.length - 1 ? 0 : 14),
                    child: Column(children: [
                      Row(children: [
                        Expanded(child: Text(crops[i].name, style: const TextStyle(color: FarmPalette.ink, fontSize: 13.5, fontWeight: FontWeight.w900))),
                        Text('Soil ${crops[i].moisture.round()}%', style: const TextStyle(color: FarmPalette.muted, fontSize: 11, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        crops[i].progress >= 100
                            ? const StatPill(label: 'Ready', color: Color(0xFFD9962B), icon: Icons.check_circle_rounded)
                            : StatPill(label: '${crops[i].progress.round()}%', color: FarmPalette.green),
                      ]),
                      const SizedBox(height: 3),
                      Align(alignment: Alignment.centerLeft, child: Text(crops[i].field, style: const TextStyle(color: FarmPalette.muted, fontSize: 11))),
                      const SizedBox(height: 6),
                      SegmentedBar(value: crops[i].progress / 100, color: crops[i].progress >= 100 ? const Color(0xFF5B9B4C) : FarmPalette.green, height: 9),
                    ]),
                  ),
              ]),
            )),
      const SizedBox(height: 22),
      rise(_title('Herd')),
      const SizedBox(height: 8),
      rise(animals.isEmpty
          ? const EmptyState(emoji: '🐄', title: 'No animals yet', message: 'Raise an animal in the Animal Area to see herd health here.')
          : FarmCard(
              padding: 16,
              child: Row(children: [
                _Donut(
                  total: animals.length,
                  slices: [for (var i = 0; i < byType.length; i++) _Slice(byType.values.elementAt(i).length.toDouble(), _herdColors[i % _herdColors.length])],
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(children: [
                    for (var i = 0; i < byType.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Container(width: 10, height: 10, decoration: BoxDecoration(color: _herdColors[i % _herdColors.length], shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Expanded(child: Text('${byType.keys.elementAt(i)} · ${byType.values.elementAt(i).length}', style: const TextStyle(color: FarmPalette.ink, fontSize: 12.5, fontWeight: FontWeight.w800))),
                          Text('${_average(byType.values.elementAt(i)).round()}%', style: const TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                  ]),
                ),
              ]),
            )),
      const SizedBox(height: 22),
      rise(_title('Resources')),
      const SizedBox(height: 8),
      rise(FarmCard(
        padding: 16,
        child: Column(children: [
          _ResourceRow(icon: Icons.water, color: FarmPalette.sky, label: 'Water tank', value: '${farm.waterLitres.round()} L', fraction: farm.waterLitres / 10000),
          const SizedBox(height: 14),
          _ResourceRow(icon: Icons.grass, color: FarmPalette.sun, label: 'Feed store', value: '${farm.feedKg.toStringAsFixed(0)} kg', fraction: farm.feedKg / 500),
        ]),
      )),
      const SizedBox(height: 22),
      rise(_title('Recent actions', trailing: const Text('Last 80 events', style: TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700)))),
      const SizedBox(height: 8),
      rise(FarmCard(
        padding: 16,
        child: Column(children: [
          for (final entry in activity.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 82, child: Text(entry.key, style: const TextStyle(color: FarmPalette.muted, fontSize: 12, fontWeight: FontWeight.w700))),
                Expanded(child: AnimatedBar(value: entry.value / maxActivity, color: FarmPalette.green, height: 8)),
                SizedBox(width: 32, child: Text('${entry.value}', textAlign: TextAlign.end, style: const TextStyle(color: FarmPalette.ink, fontSize: 12, fontWeight: FontWeight.w900))),
              ]),
            ),
        ]),
      )),
      const SizedBox(height: 22),
      rise(_title('Insights')),
      const SizedBox(height: 8),
      rise(FarmCard(
        padding: 16,
        color: FarmPalette.mint,
        child: Column(children: [
          for (final line in _insights())
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.lightbulb_outline_rounded, size: 17, color: FarmPalette.green)),
                const SizedBox(width: 9),
                Expanded(child: Text(line, style: const TextStyle(color: FarmPalette.ink, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      )),
      const SizedBox(height: 20),
    ]);
  }
}

class _ResourceRow extends StatelessWidget {
  const _ResourceRow({required this.icon, required this.color, required this.label, required this.value, required this.fraction});

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final double fraction;

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: FarmPalette.ink, fontSize: 13, fontWeight: FontWeight.w800))),
          Text(value, style: const TextStyle(color: FarmPalette.ink, fontSize: 13, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 8),
        AnimatedBar(value: fraction, color: color, height: 9),
      ]);
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.title, required this.color, required this.values, required this.unit});

  final String title;
  final Color color;
  final List<double> values;
  final String unit;

  String _format(double v) => '${v.round()}$unit';

  @override
  Widget build(BuildContext context) {
    final has = values.length >= 2;
    final latest = values.isEmpty ? 0.0 : values.last;
    final delta = has ? values.last - values.first : 0.0;
    final lo = has ? values.reduce(math.min) : 0.0;
    final hi = has ? values.reduce(math.max) : 0.0;
    return FarmCard(
      padding: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(color: FarmPalette.muted, fontSize: 12, fontWeight: FontWeight.w700))),
          if (has) StatPill(label: '${delta >= 0 ? '▲' : '▼'} ${delta.abs().round()}$unit', color: delta >= 0 ? FarmPalette.green : const Color(0xFFC0503A)),
        ]),
        const SizedBox(height: 2),
        Text(values.isEmpty ? '--' : _format(latest), style: const TextStyle(color: FarmPalette.ink, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.8)),
        const SizedBox(height: 10),
        SizedBox(
          height: 84,
          width: double.infinity,
          child: has
              ? TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, _) => CustomPaint(painter: _LinePainter(values, color, progress)),
                )
              : Center(
                  child: Text(
                    'This chart fills in as farm hours pass.\n1 real minute = 1 farm hour.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: color.withValues(alpha: .8), fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                ),
        ),
        if (has) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Low ${_format(lo)}', style: const TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
            Text('High ${_format(hi)}', style: const TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
          ]),
        ],
      ]),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color, this.progress);

  final List<double> values;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo) < 1 ? 1.0 : (hi - lo);
    final n = values.length;
    final grid = Paint()
      ..color = const Color(0xFFEDEEE6)
      ..strokeWidth = 1;
    for (var g = 0; g < 3; g++) {
      final y = 6 + g * (size.height - 12) / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final points = <Offset>[
      for (var i = 0; i < n; i++) Offset(i / (n - 1) * size.width, size.height - 6 - (values[i] - lo) / span * (size.height - 12)),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < n; i++) {
      final mid = Offset((points[i - 1].dx + points[i].dx) / 2, (points[i - 1].dy + points[i].dy) / 2);
      line.quadraticBezierTo(points[i - 1].dx, points[i - 1].dy, mid.dx, mid.dy);
    }
    line.lineTo(points.last.dx, points.last.dy);
    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .30), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
    if (progress > .96) {
      canvas.drawCircle(points.last, 5, Paint()..color = Colors.white);
      canvas.drawCircle(points.last, 3.4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.progress != progress || old.values.length != values.length || old.color != color;
}

class _Slice {
  const _Slice(this.value, this.color);

  final double value;
  final Color color;
}

class _Donut extends StatelessWidget {
  const _Donut({required this.total, required this.slices});

  final int total;
  final List<_Slice> slices;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 108,
        height: 108,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1000),
          curve: Curves.easeOutCubic,
          builder: (context, progress, _) => Stack(alignment: Alignment.center, children: [
            CustomPaint(size: const Size(108, 108), painter: _DonutPainter(slices, progress)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$total', style: const TextStyle(color: FarmPalette.ink, fontSize: 24, fontWeight: FontWeight.w900, height: 1)),
              const Text('animals', style: TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.progress);

  final List<_Slice> slices;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 9);
    var start = -math.pi / 2;
    for (final slice in slices) {
      final sweep = slice.value / total * math.pi * 2 * progress;
      final gap = slices.length > 1 ? .06 : 0.0;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        Paint()
          ..color = slice.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.progress != progress || old.slices.length != slices.length;
}
