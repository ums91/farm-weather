import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class Farm3DView extends StatefulWidget {
  const Farm3DView({super.key, this.height = 330, this.onZoneSelected, this.simulationJson, this.selectedZone, this.feedPulse = 0});
  final double height;
  final String? selectedZone;
  final int feedPulse;
  final ValueChanged<String>? onZoneSelected;
  final String? simulationJson;
  @override
  State<Farm3DView> createState() => _Farm3DViewState();
}

class _Farm3DViewState extends State<Farm3DView> {
  static int _nextId = 0;
  late final String _viewType;
  StreamSubscription<html.MessageEvent>? _messages;
  html.IFrameElement? _frame;

  void _sendState() {
    final state = widget.simulationJson;
    if (state != null && _frame?.contentWindow != null) {
      _frame!.contentWindow!.postMessage('farm-state:$state', '*');
    }
    _sendFocus();
  }

  void _sendFocus() {
    final zone = widget.selectedZone;
    if (zone != null && _frame?.contentWindow != null) {
      _frame!.contentWindow!.postMessage('farm-focus:$zone', '*');
    }
  }

  @override
  void initState() {
    super.initState();
    _viewType = 'green-valley-3d-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int id) {
      final frame = html.IFrameElement()
        ..src = 'farm_scene.html?v=overview-direct-touch-v13&mode=${widget.height > 400 ? 'explore' : 'overview'}'
        ..title = 'Interactive 3D Green Valley Farm'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..style.pointerEvents = 'auto'
        ..style.setProperty('touch-action', 'none')
        ..allow = 'accelerometer; autoplay; fullscreen; gyroscope; picture-in-picture';
      _frame = frame;
      frame.onLoad.listen((_) => _sendState());
      return frame;
    });
    _messages = html.window.onMessage.listen((event) {
      final data = event.data;
      if (data is String && data.startsWith('farm-zone:')) {
        final zone = data.substring('farm-zone:'.length);
        widget.onZoneSelected?.call(zone);
      }
    });
  }

  @override
  void didUpdateWidget(covariant Farm3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.simulationJson != widget.simulationJson) _sendState();
    if (oldWidget.selectedZone != widget.selectedZone) _sendFocus();
    if (oldWidget.feedPulse != widget.feedPulse) _frame?.contentWindow?.postMessage('farm-feed:${widget.feedPulse}', '*');
  }

  @override
  void dispose() {
    _messages?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: HtmlElementView(viewType: _viewType),
    ),
  );
}
