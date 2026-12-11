import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

/// Animated 2D view of one farm zone (fields, pasture, farmhouse, water tanks, storage).
///
/// The scene itself lives in `web/zone_scene.html`. This widget sends it the current farm
/// state and forwards taps, so the Flutter page keeps scrolling smoothly over the scene.
class ZoneSceneView extends StatefulWidget {
  const ZoneSceneView({super.key, required this.state, required this.onTap});

  final Map<String, dynamic> state;
  final VoidCallback onTap;

  @override
  State<ZoneSceneView> createState() => _ZoneSceneViewState();
}

class _ZoneSceneViewState extends State<ZoneSceneView> {
  static int _nextId = 0;
  late final String _viewType;
  html.IFrameElement? _frame;
  String _lastSent = '';

  String get _payload => 'zone-scene:${jsonEncode(widget.state)}';

  void _send() {
    final payload = _payload;
    if (payload == _lastSent) return;
    final target = _frame?.contentWindow;
    if (target != null) {
      target.postMessage(payload, '*');
      _lastSent = payload;
    }
  }

  void _sendTap(Offset position, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final x = (position.dx / size.width).clamp(0.0, 1.0).toStringAsFixed(3);
    final y = (position.dy / size.height).clamp(0.0, 1.0).toStringAsFixed(3);
    _frame?.contentWindow?.postMessage('zone-tap:{"x":$x,"y":$y}', '*');
  }

  @override
  void initState() {
    super.initState();
    _viewType = 'zone-scene-view-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int id) {
      final frame = html.IFrameElement()
        ..src = 'zone_scene.html'
        ..title = 'Animated farm zone'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..style.pointerEvents = 'none';
      _frame = frame;
      frame.onLoad.listen((_) {
        _lastSent = '';
        _send();
      });
      return frame;
    });
  }

  @override
  void didUpdateWidget(covariant ZoneSceneView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _send();
  }

  @override
  void dispose() {
    _frame = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 360 / 210,
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            Positioned.fill(child: HtmlElementView(viewType: _viewType)),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _sendTap(details.localPosition, Size(box.maxWidth, box.maxHeight)),
                onTap: widget.onTap,
              ),
            ),
          ]),
        ),
      );
}
