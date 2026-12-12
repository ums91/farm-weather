import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Design tokens shared by the restyled FarmWeather UI.
class FarmPalette {
  static const forest = Color(0xFF174D35);
  static const green = Color(0xFF267247);
  static const leaf = Color(0xFF8EBD83);
  static const ink = Color(0xFF26382E);
  static const muted = Color(0xFF7D887F);
  static const paper = Color(0xFFF5F1E8);
  static const card = Color(0xFFFFFEFA);
  static const line = Color(0xFFE9E8DD);
  static const sun = Color(0xFFF2B84B);
  static const sky = Color(0xFF5B9FC0);
  static const soil = Color(0xFFB07A4A);
  static const mint = Color(0xFFE6F0E1);
}

// ---------------------------------------------------------------------------
// Motion helpers
// ---------------------------------------------------------------------------

/// Fades and lifts its child into place once, optionally staggered by [index].
class RiseIn extends StatefulWidget {
  const RiseIn({super.key, required this.child, this.index = 0, this.dy = 18, this.fade = true});

  final Widget child;
  final int index;
  final double dy;

  /// Set to false for content that contains platform views (they cannot be faded).
  final bool fade;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final delay = math.min(widget.index, 10) * 70;
    if (delay == 0) {
      _controller.forward();
    } else {
      _timer = Timer(Duration(milliseconds: delay), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (context, child) {
          final moved = Transform.translate(
            offset: Offset(0, (1 - _curve.value) * widget.dy),
            child: child,
          );
          if (!widget.fade) return moved;
          return Opacity(opacity: _curve.value.clamp(0.0, 1.0).toDouble(), child: moved);
        },
      );
}

/// Gives any tappable surface a soft press-down response.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = .96});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Pulsing placeholder shown while live data is loading.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(const Color(0xFFE8E9DF), const Color(0xFFF5F5EE), _controller.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

class FarmCard extends StatelessWidget {
  const FarmCard({super.key, required this.child, this.padding = 15, this.radius = 22, this.color});

  final Widget child;
  final double padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: color ?? FarmPalette.card,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: FarmPalette.line),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF294D35).withValues(alpha: .06),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: child,
      );
}

/// Translucent chip used on top of the animated scene.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .28),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: .22)),
          ),
          child: child,
        ),
      );
}

/// Round glass button for the hero overlay.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .9,
        child: Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: .28),
            border: Border.all(color: Colors.white.withValues(alpha: .22)),
          ),
          child: child,
        ),
      );
}

/// "Live" badge with a softly pulsing dot.
class LivePill extends StatefulWidget {
  const LivePill({super.key, this.label = 'Live', this.color = FarmPalette.green});

  final String label;
  final Color color;

  @override
  State<LivePill> createState() => _LivePillState();
}

class _LivePillState extends State<LivePill> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: .45 * (1 - _controller.value)),
                    blurRadius: 2 + 7 * _controller.value,
                    spreadRadius: 1 + 3 * _controller.value,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            widget.label,
            style: TextStyle(color: widget.color, fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Weather scene controls
// ---------------------------------------------------------------------------

class SceneOption {
  const SceneOption(this.key, this.icon, this.label);

  final String key;
  final IconData icon;
  final String label;
}

/// Pill of weather moods that previews the animated farm scene.
class ConditionSwitcher extends StatelessWidget {
  const ConditionSwitcher({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<SceneOption> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .30),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: .18)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final option in options)
            Tooltip(
              message: option.label,
              child: Pressable(
                scale: .88,
                onTap: () => onSelect(option.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: option.key == selected ? FarmPalette.green : Colors.transparent,
                    boxShadow: option.key == selected
                        ? [BoxShadow(color: FarmPalette.green.withValues(alpha: .55), blurRadius: 12)]
                        : const [],
                  ),
                  child: Icon(
                    option.icon,
                    size: 20,
                    color: option.key == selected ? Colors.white : Colors.white70,
                  ),
                ),
              ),
            ),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Condition tiles and their mini visuals
// ---------------------------------------------------------------------------

/// Lays tiles out two per row at a fixed, comfortable height.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.height = 132, this.gap = 10});

  final List<Widget> children;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: gap));
      rows.add(SizedBox(
        height: height,
        child: Row(children: [
          Expanded(child: children[i]),
          SizedBox(width: gap),
          Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
        ]),
      ));
    }
    return Column(children: rows);
  }
}

class ConditionTile extends StatelessWidget {
  const ConditionTile({
    super.key,
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
    required this.note,
    this.visual,
  });

  final IconData icon;
  final Color tint;
  final String label;
  final String value;
  final String note;
  final Widget? visual;

  @override
  Widget build(BuildContext context) => FarmCard(
        padding: 14,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: tint),
              ),
              const Spacer(),
              if (visual != null) visual!,
            ]),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(color: FarmPalette.ink, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.7, height: 1.1),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600),
              ),
            ]),
          ],
        ),
      );
}

/// Smooth line that draws itself in; the first value is highlighted as "now".
class MiniSparkline extends StatelessWidget {
  const MiniSparkline({
    super.key,
    required this.values,
    this.color = FarmPalette.sun,
    this.width = 66,
    this.height = 32,
  });

  final List<double> values;
  final Color color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) => CustomPaint(
          size: Size(width, height),
          painter: _SparklinePainter(values, color, progress),
        ),
      );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color, this.progress);

  final List<double> values;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo) < .5 ? 1.0 : (hi - lo);
    final n = values.length;
    final points = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(i / (n - 1) * size.width, size.height - 5 - (values[i] - lo) / span * (size.height - 10)),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < n; i++) {
      final mid = Offset((points[i - 1].dx + points[i].dx) / 2, (points[i - 1].dy + points[i].dy) / 2);
      path.quadraticBezierTo(points[i - 1].dx, points[i - 1].dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), stroke);
    }
    canvas.drawCircle(points.first, 4.2, Paint()..color = Colors.white);
    canvas.drawCircle(points.first, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.progress != progress || old.color != color || old.values.length != values.length;
}

/// Rounded vertical gauge that animates to its value.
class VerticalMeter extends StatelessWidget {
  const VerticalMeter({super.key, required this.value, required this.color, this.height = 42, this.width = 10});

  final double value;
  final Color color;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Container(
          width: width,
          height: height,
          alignment: Alignment.bottomCenter,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(width),
          ),
          child: FractionallySizedBox(
            heightFactor: v.clamp(.05, 1.0).toDouble(),
            child: Container(
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(width)),
            ),
          ),
        ),
      );
}

/// Little wind turbine whose spin rate follows the wind speed.
class SpinningTurbine extends StatefulWidget {
  const SpinningTurbine({super.key, required this.speedKmh, this.size = 44, this.color = FarmPalette.green});

  final double speedKmh;
  final double size;
  final Color color;

  @override
  State<SpinningTurbine> createState() => _SpinningTurbineState();
}

class _SpinningTurbineState extends State<SpinningTurbine> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  Duration _period() {
    final speed = widget.speedKmh < 0 ? 0.0 : widget.speedKmh;
    return Duration(milliseconds: math.max(1200, 8000 - (speed * 150).round()));
  }

  @override
  void initState() {
    super.initState();
    _controller.duration = _period();
    _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant SpinningTurbine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speedKmh != widget.speedKmh) {
      _controller.duration = _period();
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _TurbinePainter(_controller.value * 2 * math.pi, widget.color),
        ),
      );
}

class _TurbinePainter extends CustomPainter {
  _TurbinePainter(this.rotation, this.color);

  final double rotation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final hub = Offset(size.width / 2, size.height * .36);
    final tower = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(hub, Offset(size.width / 2, size.height), tower);
    final blade = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final length = size.height * .36;
    for (var i = 0; i < 3; i++) {
      final angle = rotation + i * 2 * math.pi / 3;
      canvas.drawLine(hub, hub + Offset(math.sin(angle) * length, -math.cos(angle) * length), blade);
    }
    canvas.drawCircle(hub, 3.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TurbinePainter old) => old.rotation != rotation || old.color != color;
}

// ---------------------------------------------------------------------------
// UV gauge
// ---------------------------------------------------------------------------

class UvGauge extends StatelessWidget {
  const UvGauge({super.key, required this.uv});

  final double uv;

  static String level(double v) =>
      v < 3 ? 'Low' : v < 6 ? 'Moderate' : v < 8 ? 'High' : v < 11 ? 'Very high' : 'Extreme';

  static String advice(double v) => v < 3
      ? 'No protection needed'
      : v < 6
          ? 'SPF 30+ · 11AM–3PM'
          : v < 8
              ? 'SPF 30+ · seek shade'
              : 'Avoid 10AM–4PM';

  @override
  Widget build(BuildContext context) {
    final fraction = (uv / 12).clamp(0.0, 1.0).toDouble();
    return FarmCard(
      padding: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: FarmPalette.sun.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.wb_sunny_rounded, size: 18, color: FarmPalette.sun),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('UV index', style: TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(uv.round().toString(), style: const TextStyle(color: FarmPalette.ink, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.7, height: 1.1)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(level(uv), style: const TextStyle(color: FarmPalette.muted, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ]),
          ]),
          const Spacer(),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: FarmPalette.sun.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                advice(uv),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF9A6A12), fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, box) {
          const thumb = 18.0;
          return TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: fraction),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, f, _) => SizedBox(
              height: thumb,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: (thumb - 8) / 2,
                  height: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(colors: [
                        Color(0xFF8FCB7A),
                        Color(0xFFF2D04B),
                        Color(0xFFF08A3C),
                        Color(0xFFD9534F),
                      ]),
                    ),
                  ),
                ),
                Positioned(
                  left: f * (box.maxWidth - thumb),
                  top: 0,
                  child: Container(
                    width: thumb,
                    height: thumb,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: FarmPalette.ink, width: 3),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 6)],
                    ),
                  ),
                ),
              ]),
            ),
          );
        }),
        const SizedBox(height: 8),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Low', style: TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
          Text('Moderate', style: TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
          Text('High', style: TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
          Text('Extreme', style: TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Hourly strip and daily forecast rows
// ---------------------------------------------------------------------------

class HourSlot {
  const HourSlot({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.temp,
    required this.rain,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final int temp;
  final int rain;
}

class HourlyStrip extends StatelessWidget {
  const HourlyStrip({super.key, required this.slots});

  final List<HourSlot> slots;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 116,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: slots.length,
          separatorBuilder: (context, index) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final slot = slots[i];
            final now = i == 0;
            return RiseIn(
              index: math.min(i, 8),
              dy: 10,
              child: Container(
                width: 60,
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: now ? FarmPalette.green : FarmPalette.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: now ? FarmPalette.green : FarmPalette.line),
                  boxShadow: [
                    BoxShadow(
                      color: (now ? FarmPalette.green : const Color(0xFF294D35)).withValues(alpha: now ? .30 : .05),
                      blurRadius: now ? 14 : 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(slot.label, style: TextStyle(color: now ? Colors.white : FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w800)),
                  Icon(slot.icon, size: 22, color: now ? Colors.white : slot.iconColor),
                  Text('${slot.temp}°', style: TextStyle(color: now ? Colors.white : FarmPalette.ink, fontSize: 15, fontWeight: FontWeight.w900)),
                  Text(
                    slot.rain >= 20 ? '${slot.rain}%' : ' ',
                    style: TextStyle(color: now ? Colors.white70 : FarmPalette.sky, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}

/// One day of the 7-day forecast; tap to reveal a farm-focused hint.
class ForecastRow extends StatefulWidget {
  const ForecastRow({
    super.key,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.min,
    required this.max,
    required this.weekMin,
    required this.weekMax,
    required this.rain,
    required this.detail,
    this.current,
    this.last = false,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final double min;
  final double max;
  final double weekMin;
  final double weekMax;
  final int rain;
  final String detail;
  final double? current;
  final bool last;

  @override
  State<ForecastRow> createState() => _ForecastRowState();
}

class _ForecastRowState extends State<ForecastRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Pressable(
        scale: .985,
        onTap: () => setState(() => _open = !_open),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: widget.last ? null : const Border(bottom: BorderSide(color: FarmPalette.line)),
          ),
          child: Column(children: [
            Row(children: [
              SizedBox(
                width: 78,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(widget.label, style: const TextStyle(color: FarmPalette.ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 2),
                  Row(children: [
                    const Icon(Icons.water_drop_rounded, size: 10, color: FarmPalette.sky),
                    const SizedBox(width: 3),
                    Text('${widget.rain}%', style: const TextStyle(color: FarmPalette.sky, fontSize: 10.5, fontWeight: FontWeight.w800)),
                  ]),
                ]),
              ),
              Icon(widget.icon, size: 22, color: widget.iconColor),
              const SizedBox(width: 10),
              SizedBox(
                width: 30,
                child: Text('${widget.min.round()}°', textAlign: TextAlign.end, style: const TextStyle(color: FarmPalette.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Expanded(child: _RangeBar(min: widget.min, max: widget.max, weekMin: widget.weekMin, weekMax: widget.weekMax, current: widget.current)),
              const SizedBox(width: 8),
              SizedBox(
                width: 30,
                child: Text('${widget.max.round()}°', style: const TextStyle(color: FarmPalette.ink, fontSize: 12.5, fontWeight: FontWeight.w900)),
              ),
              AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: const Duration(milliseconds: 220),
                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: FarmPalette.muted),
              ),
            ]),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        const Icon(Icons.agriculture_outlined, size: 16, color: FarmPalette.green),
                        const SizedBox(width: 8),
                        Expanded(child: Text(widget.detail, style: const TextStyle(color: FarmPalette.ink, fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.35))),
                      ]),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
        ),
      );
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.min,
    required this.max,
    required this.weekMin,
    required this.weekMax,
    required this.current,
  });

  final double min;
  final double max;
  final double weekMin;
  final double weekMax;
  final double? current;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final span = (weekMax - weekMin) < 1 ? 1.0 : (weekMax - weekMin);
        final width = box.maxWidth;
        final left = ((min - weekMin) / span * width).clamp(0.0, width - 10).toDouble();
        final right = ((max - weekMin) / span * width).clamp(left + 10, width).toDouble();
        final dot = current == null
            ? null
            : ((current! - weekMin) / span * width).clamp(left, right).toDouble();
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => SizedBox(
            height: 12,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                right: 0,
                top: 3,
                height: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0xFFE8EBE1), borderRadius: BorderRadius.circular(6)),
                ),
              ),
              Positioned(
                left: left,
                width: (right - left) * t,
                top: 3,
                height: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: const LinearGradient(colors: [Color(0xFF7FB6D5), Color(0xFFF0B04A)]),
                  ),
                ),
              ),
              if (dot != null)
                Positioned(
                  left: dot - 5,
                  top: 1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: FarmPalette.ink, width: 2),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

class NavItem {
  const NavItem(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// Bottom navigation with a pill that glides between tabs.
class FarmNavBar extends StatelessWidget {
  const FarmNavBar({super.key, required this.items, required this.index, required this.onTap});

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final slot = box.maxWidth / items.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
            left: index * slot + 3,
            top: 2,
            width: slot - 6,
            bottom: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(18)),
            ),
          ),
          Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Pressable(
                  scale: .9,
                  onTap: () => onTap(i),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedScale(
                        scale: i == index ? 1.14 : 1,
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutBack,
                        child: Icon(items[i].icon, size: 22, color: i == index ? FarmPalette.forest : FarmPalette.muted),
                      ),
                      const SizedBox(height: 3),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        style: TextStyle(
                          color: i == index ? FarmPalette.forest : FarmPalette.muted,
                          fontSize: items.length > 6 ? 10 : 10.5,
                          fontWeight: i == index ? FontWeight.w900 : FontWeight.w600,
                        ),
                        child: Text(items[i].label, maxLines: 1, softWrap: false, overflow: TextOverflow.clip),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ]);
      });
}

// ---------------------------------------------------------------------------
// Bars, gauges, counters and chips
// ---------------------------------------------------------------------------

/// Linear bar that animates to its value.
class AnimatedBar extends StatelessWidget {
  const AnimatedBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.track = const Color(0xFFE8EAE3),
  });

  final double value;
  final Color color;
  final double height;
  final Color track;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: Stack(children: [
            Container(height: height, color: track),
            FractionallySizedBox(
              widthFactor: v,
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [color.withValues(alpha: .72), color]),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Growth bar made of rounded segments that fill in one after another.
class SegmentedBar extends StatelessWidget {
  const SegmentedBar({
    super.key,
    required this.value,
    required this.color,
    this.segments = 10,
    this.height = 8,
    this.track = const Color(0xFFE5E8DF),
  });

  final double value;
  final Color color;
  final int segments;
  final double height;
  final Color track;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) {
          final filled = v * segments;
          return Row(children: [
            for (var i = 0; i < segments; i++)
              Expanded(
                child: Container(
                  height: height,
                  margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 3),
                  decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(height)),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (filled - i).clamp(0.0, 1.0).toDouble(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
                    ),
                  ),
                ),
              ),
          ]);
        },
      );
}

/// Card with an animated ring, used for herd health, feed and hydration.
class RingGauge extends StatelessWidget {
  const RingGauge({
    super.key,
    required this.value,
    required this.color,
    required this.label,
    required this.subtitle,
    this.size = 60,
  });

  /// 0 to 100.
  final double value;
  final Color color;
  final String label;
  final String subtitle;
  final double size;

  @override
  Widget build(BuildContext context) => FarmCard(
        padding: 12,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (value / 100).clamp(0.0, 1.0).toDouble()),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => SizedBox(
              width: size,
              height: size,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: v,
                    strokeWidth: 6,
                    strokeCap: StrokeCap.round,
                    backgroundColor: color.withValues(alpha: .15),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                Text('${(v * 100).round()}%', style: const TextStyle(color: FarmPalette.forest, fontSize: 13.5, fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
          const SizedBox(height: 9),
          Text(label, style: const TextStyle(color: FarmPalette.ink, fontSize: 13, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Whole number that counts up to its value.
class CountText extends StatelessWidget {
  const CountText({super.key, required this.value, required this.style, this.prefix = '', this.suffix = ''});

  final int value;
  final TextStyle style;
  final String prefix;
  final String suffix;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text('$prefix${v.round()}$suffix', style: style),
      );
}

/// Filter pill that fills with green when selected.
class SoftChip extends StatelessWidget {
  const SoftChip({super.key, required this.label, required this.active, required this.onTap, this.icon});

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final i = icon;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? FarmPalette.forest : FarmPalette.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: active ? FarmPalette.forest : const Color(0xFFE4E6DC)),
          boxShadow: active
              ? [BoxShadow(color: FarmPalette.forest.withValues(alpha: .26), blurRadius: 12, offset: const Offset(0, 5))]
              : const [],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (i != null) ...[
            Icon(i, size: 15, color: active ? Colors.white : FarmPalette.forest),
            const SizedBox(width: 6),
          ],
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: active ? Colors.white : FarmPalette.forest)),
        ]),
      ),
    );
  }
}

/// Small tinted status pill, for example a heart with a health percentage.
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final i = icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (i != null) ...[
          Icon(i, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

/// Labelled animated bar used for feed, water and energy levels.
class CareBar extends StatelessWidget {
  const CareBar({super.key, required this.label, required this.value, required this.color});

  final String label;

  /// 0 to 100.
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(width: 52, child: Text(label, style: const TextStyle(color: FarmPalette.muted, fontSize: 11.5, fontWeight: FontWeight.w700))),
        Expanded(child: AnimatedBar(value: value / 100, color: color, height: 7)),
        const SizedBox(width: 8),
        SizedBox(width: 38, child: Text('${value.round()}%', textAlign: TextAlign.end, style: const TextStyle(color: FarmPalette.ink, fontSize: 11.5, fontWeight: FontWeight.w800))),
      ]);
}

// ---------------------------------------------------------------------------
// Feeding timeline and buy button
// ---------------------------------------------------------------------------

class FeedStep {
  const FeedStep(this.time, this.label, this.done);

  final String time;
  final String label;
  final bool done;
}

/// Three-step day timeline whose checkpoints and connectors light up as the farm day advances.
class FeedTimeline extends StatelessWidget {
  const FeedTimeline({super.key, required this.steps});

  final List<FeedStep> steps;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Column(children: [
              Row(children: [
                Expanded(child: _line(i > 0 && steps[i].done, i > 0)),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].done ? FarmPalette.green : FarmPalette.card,
                    border: Border.all(color: steps[i].done ? FarmPalette.green : const Color(0xFFD3D6CA), width: 2),
                  ),
                  child: steps[i].done ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
                ),
                Expanded(child: _line(i < steps.length - 1 && steps[i + 1].done, i < steps.length - 1)),
              ]),
              const SizedBox(height: 8),
              Text(steps[i].time, style: const TextStyle(color: FarmPalette.ink, fontSize: 13, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(steps[i].label, textAlign: TextAlign.center, style: const TextStyle(color: FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(
                steps[i].done ? 'Done' : 'Upcoming',
                style: TextStyle(color: steps[i].done ? FarmPalette.green : FarmPalette.muted, fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ]),
          ),
      ]);

  Widget _line(bool lit, bool visible) => visible
      ? AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          height: 3,
          decoration: BoxDecoration(
            color: lit ? FarmPalette.green : const Color(0xFFE3E6DB),
            borderRadius: BorderRadius.circular(3),
          ),
        )
      : const SizedBox(height: 3);
}

/// Rounded price button for the market.
class BuyButton extends StatelessWidget {
  const BuyButton({super.key, required this.label, required this.enabled, required this.onTap});

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: enabled ? onTap : null,
        scale: enabled ? .93 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: enabled ? FarmPalette.forest : const Color(0xFFE6E8E1),
            borderRadius: BorderRadius.circular(15),
            boxShadow: enabled
                ? [BoxShadow(color: FarmPalette.forest.withValues(alpha: .25), blurRadius: 10, offset: const Offset(0, 4))]
                : const [],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (enabled) ...[
              const Icon(Icons.monetization_on_rounded, size: 15, color: Color(0xFFFFD783)),
              const SizedBox(width: 5),
            ],
            Text(label, style: TextStyle(color: enabled ? Colors.white : const Color(0xFF8A9088), fontSize: 12, fontWeight: FontWeight.w900)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Empty states
// ---------------------------------------------------------------------------

/// Friendly placeholder with a gently floating emoji and an optional call to action.
class EmptyState extends StatefulWidget {
  const EmptyState({super.key, required this.emoji, required this.title, required this.message, this.actionLabel, this.onAction});

  final String emoji;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FarmCard(
        padding: 22,
        child: Column(children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, -6 * Curves.easeInOut.transform(_controller.value)),
              child: child,
            ),
            child: Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: FarmPalette.mint),
              child: Text(widget.emoji, style: const TextStyle(fontSize: 38)),
            ),
          ),
          const SizedBox(height: 12),
          Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(color: FarmPalette.ink, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(widget.message, textAlign: TextAlign.center, style: const TextStyle(color: FarmPalette.muted, fontSize: 12.5, height: 1.4)),
          if (widget.actionLabel != null && widget.onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(onPressed: widget.onAction, icon: const Icon(Icons.add_rounded, size: 18), label: Text(widget.actionLabel!)),
          ],
        ]),
      );
}
