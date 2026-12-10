import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

/// Dedicated 2D animated scene matching the illustrated weather-farm reference.
class WeatherFarmAnimation extends StatefulWidget {
  const WeatherFarmAnimation({super.key, required this.weatherCode, required this.isDay, this.wind = .15, this.rainbow = false});
  final int weatherCode;
  final bool isDay;

  /// Wind intensity from 0 (calm) to 1 (gale). Drives sway, rain slant and turbine speed.
  final double wind;
  final bool rainbow;

  @override
  State<WeatherFarmAnimation> createState() => _WeatherFarmAnimationState();
}

class _WeatherFarmAnimationState extends State<WeatherFarmAnimation> {
  static int _nextId = 0;
  late final String _viewType;
  html.IFrameElement? _frame;

  String get _state => 'farm-weather:{"code":${widget.weatherCode},"day":${widget.isDay},"wind":${widget.wind.toStringAsFixed(2)},"rainbow":${widget.rainbow}}';

  void _sendState() {
    final frame = _frame;
    if (frame?.contentWindow != null) frame!.contentWindow!.postMessage(_state, '*');
  }

  @override
  void initState() {
    super.initState();
    _viewType = 'weather-farm-animation-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int id) {
      final frame = html.IFrameElement()
        ..src = 'weather_farm_scene.html?code=${widget.weatherCode}&day=${widget.isDay ? 1 : 0}&wind=${widget.wind.toStringAsFixed(2)}&rainbow=${widget.rainbow ? 1 : 0}'
        ..title = 'Animated weather farm scene'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        // Let Flutter receive touches so the page scrolls smoothly over the scene.
        ..style.pointerEvents = 'none'
        ..allow = 'autoplay';
      _frame = frame;
      frame.onLoad.listen((_) => _sendState());
      return frame;
    });
  }

  @override
  void didUpdateWidget(covariant WeatherFarmAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weatherCode != widget.weatherCode ||
        oldWidget.isDay != widget.isDay ||
        oldWidget.wind != widget.wind ||
        oldWidget.rainbow != widget.rainbow) {
      _sendState();
    }
  }

  @override
  void dispose() {
    _frame = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.zero,
    child: SizedBox.expand(child: HtmlElementView(viewType: _viewType)),
  );
}
