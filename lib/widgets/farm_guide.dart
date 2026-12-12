import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'farm_ui.dart';

/// Short first-run tour. Resolves to true when the player finishes or skips it.
Future<void> showFarmGuide(BuildContext context) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: .55),
      builder: (_) => const _FarmGuide(),
    );

class _GuidePage {
  const _GuidePage(this.emojis, this.title, this.body, this.color);

  final List<String> emojis;
  final String title;
  final String body;
  final Color color;
}

const _pages = <_GuidePage>[
  _GuidePage(['🌤️', '🚜', '🐄'], 'Welcome to your living farm', 'The sky, wind and rain on your farm follow the real weather for your city. Pick a city on Home and watch it change.', Color(0xFFDDEBD6)),
  _GuidePage(['🌱', '💧', '🍅'], 'Plant, then water', 'Plant seeds in an empty field and keep the soil moist. Home shows a Today\'s plan list with one-tap Water and Harvest buttons.', Color(0xFFD6E8F0)),
  _GuidePage(['🌾', '🐄', '🐓'], 'Keep animals happy', 'Open the Animal Area and press Feed animals. Hungry or thirsty animals show a bubble above their heads.', Color(0xFFF0E6CC)),
  _GuidePage(['🧺', '🪙', '⭐'], 'Harvest, sell, level up', 'Harvest ripe crops, sell produce in the Market, and spend coins on seeds, feed and upgrades. Stats tracks how your farm is doing.', Color(0xFFE4DAF0)),
];

class _FarmGuide extends StatefulWidget {
  const _FarmGuide();

  @override
  State<_FarmGuide> createState() => _FarmGuideState();
}

class _FarmGuideState extends State<_FarmGuide> with SingleTickerProviderStateMixin {
  final _controller = PageController();
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    _bob.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _pages.length - 1) {
      Navigator.of(context).pop();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: FarmPalette.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 400,
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final page = _pages[i];
                  return Column(children: [
                    Container(
                      height: 190,
                      width: double.infinity,
                      color: page.color,
                      child: AnimatedBuilder(
                        animation: _bob,
                        builder: (context, _) => Stack(alignment: Alignment.center, children: [
                          for (var k = 0; k < page.emojis.length; k++)
                            Transform.translate(
                              offset: Offset((k - 1) * 78.0, math.sin(_bob.value * math.pi * 2 + k * 1.6) * 9),
                              child: Text(page.emojis[k], style: TextStyle(fontSize: k == 1 ? 62 : 48)),
                            ),
                        ]),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
                      child: Column(children: [
                        Text(page.title, textAlign: TextAlign.center, style: const TextStyle(color: FarmPalette.forest, fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                        const SizedBox(height: 10),
                        Text(page.body, textAlign: TextAlign.center, style: const TextStyle(color: FarmPalette.ink, fontSize: 13.5, height: 1.5)),
                      ]),
                    ),
                  ]);
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _pages.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(color: i == _page ? FarmPalette.green : const Color(0xFFD9DDD0), borderRadius: BorderRadius.circular(7)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Row(children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Skip')),
                const Spacer(),
                FilledButton(onPressed: _next, child: Text(_page == _pages.length - 1 ? 'Start farming' : 'Next')),
              ]),
            ),
          ]),
        ),
      );
}
