import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Full-screen celebration: confetti and coins with a floating label, or a level-up banner.
/// It is inserted into the app's Overlay, ignores touches and removes itself when finished.
class RewardBurst {
  static void show(BuildContext context, {String? label, int pieces = 60, int? level}) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _BurstView(label: label, pieces: pieces, level: level, onDone: () {
        if (entry.mounted) entry.remove();
      }),
    );
    overlay.insert(entry);
  }
}

class _Piece {
  _Piece({required this.ox, required this.oy, required this.vx, required this.vy, required this.rot, required this.vr, required this.color, required this.w, required this.h, required this.coin, required this.life});

  final double ox, oy, vx, vy, rot, vr, w, h, life;
  final Color color;
  final bool coin;
}

class _BurstView extends StatefulWidget {
  const _BurstView({required this.label, required this.pieces, required this.level, required this.onDone});

  final String? label;
  final int pieces;
  final int? level;
  final VoidCallback onDone;

  @override
  State<_BurstView> createState() => _BurstViewState();
}

class _BurstViewState extends State<_BurstView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Piece> _pieces;
  static const _palette = [Color(0xFFF2B84B), Color(0xFF8EBD83), Color(0xFF5B9FC0), Color(0xFFE86A5F), Color(0xFFB59BE8), Color(0xFFFFFFFF)];

  double get _seconds => widget.level != null ? 7.0 : 6.0;

  @override
  void initState() {
    super.initState();
    final random = math.Random();
    _pieces = List.generate(widget.pieces, (i) {
      final angle = -math.pi / 2 + (random.nextDouble() - .5) * math.pi * 1.1;
      final speed = 260 + random.nextDouble() * 420;
      final coin = i % 4 == 0;
      return _Piece(
        ox: .5 + (random.nextDouble() - .5) * .12,
        oy: widget.level != null ? .42 : .38,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        rot: random.nextDouble() * math.pi,
        vr: (random.nextDouble() - .5) * 12,
        color: coin ? const Color(0xFFF2B84B) : _palette[random.nextInt(_palette.length)],
        w: coin ? 6.5 : 5 + random.nextDouble() * 4,
        h: 3 + random.nextDouble() * 3,
        coin: coin,
        life: 1.6 + random.nextDouble() * .7,
      );
    });
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: (_seconds * 1000).round()), animationBehavior: AnimationBehavior.preserve)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final v = _controller.value;
            final seconds = v * _seconds;
            return LayoutBuilder(builder: (context, box) {
              return Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _ConfettiPainter(_pieces, seconds))),
                if (widget.level != null) _levelBanner(v, box) else if (widget.label != null) _pill(v, box),
              ]);
            });
          },
        ),
        ),
      );

  Widget _pill(double v, BoxConstraints box) {
    final pop = Curves.easeOutBack.transform((v / .12).clamp(0.0, 1.0).toDouble());
    final fade = (1 - ((v - .9) / .1)).clamp(0.0, 1.0).toDouble();
    final rise = Curves.easeOutCubic.transform(v) * 34;
    return Positioned(
      left: 0,
      right: 0,
      top: box.maxHeight * .22 - rise,
      child: Opacity(
        opacity: fade,
        child: Center(
          child: Transform.scale(
            scale: .6 + .4 * pop,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF174D35),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.stars_rounded, color: Color(0xFFFFD783), size: 20),
                const SizedBox(width: 8),
                Text(widget.label!, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _levelBanner(double v, BoxConstraints box) {
    final pop = Curves.elasticOut.transform((v / .25).clamp(0.0, 1.0).toDouble());
    final fade = (1 - ((v - .9) / .1)).clamp(0.0, 1.0).toDouble();
    return Positioned.fill(
      child: Opacity(
        opacity: fade,
        child: Center(
          child: Transform.scale(
            scale: .4 + .6 * pop,
            child: Container(
              width: 250,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF174D35), Color(0xFF267247)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .3), blurRadius: 28, offset: const Offset(0, 12))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFD783), size: 44),
                const SizedBox(height: 8),
                const Text('LEVEL UP', style: TextStyle(color: Color(0xFFBFE3B5), fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 2)),
                const SizedBox(height: 2),
                Text('Level ${widget.level}', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1)),
                const SizedBox(height: 4),
                const Text('Your farm is growing', style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.seconds);

  final List<_Piece> pieces;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      if (seconds > p.life) continue;
      final x = p.ox * size.width + p.vx * seconds;
      final y = p.oy * size.height + p.vy * seconds + 520 * seconds * seconds;
      final fade = (1 - ((seconds - p.life * .7) / (p.life * .3))).clamp(0.0, 1.0).toDouble();
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rot + p.vr * seconds);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      if (p.coin) {
        final squash = math.cos(p.rot + p.vr * seconds * 2).abs().clamp(.25, 1.0).toDouble();
        canvas.scale(squash, 1);
        canvas.drawCircle(Offset.zero, p.w, paint);
        canvas.drawCircle(Offset.zero, p.w * .62, Paint()..color = const Color(0xFFFFE9A0).withValues(alpha: fade));
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h), const Radius.circular(1.5)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.seconds != seconds;
}
