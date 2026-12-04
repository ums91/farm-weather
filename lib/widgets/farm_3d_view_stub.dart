import 'package:flutter/material.dart';

class Farm3DView extends StatelessWidget {
  const Farm3DView({
    super.key,
    this.height = 330,
    this.simulationJson,
    this.onZoneSelected,
  });

  final double height;
  final String? simulationJson;
  final ValueChanged<String>? onZoneSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFFE4EEDC)),
          child: const Center(
            child: Text('3D farm view is available in the web app'),
          ),
        ),
      );
}
