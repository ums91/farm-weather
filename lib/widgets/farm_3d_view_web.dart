import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class Farm3DView extends StatefulWidget {
  const Farm3DView({super.key, this.height = 330});
  final double height;
  @override
  State<Farm3DView> createState() => _Farm3DViewState();
}

class _Farm3DViewState extends State<Farm3DView> {
  static int _nextId = 0;
  late final String _viewType;
  @override
  void initState() {
    super.initState();
    _viewType = 'green-valley-3d-${_nextId++}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int id) {
      final frame = html.IFrameElement()
        ..src = 'farm_scene.html'
        ..title = 'Interactive 3D Green Valley Farm'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..allow = 'accelerometer; autoplay; fullscreen; gyroscope; picture-in-picture';
      return frame;
    });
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
