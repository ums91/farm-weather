import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'screens/farm_app_screen.dart';

void main() {
  runApp(const FarmWeatherApp());
}

class FarmWeatherApp extends StatelessWidget {
  const FarmWeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    const forest = Color(0xFF174D35);
    const canvas = Color(0xFFF4F6EF);
    const surface = Color(0xFFFFFEFA);
    final scheme = ColorScheme.fromSeed(
      seedColor: forest,
      primary: forest,
      secondary: const Color(0xFF78966A),
      surface: surface,
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Green Valley Farm',
      debugShowCheckedModeBanner: false,
      // Let desktop browsers drag-scroll the hourly strip and zone chips with a mouse.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus},
      ),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: canvas,
        visualDensity: VisualDensity.standard,
        splashFactory: InkSparkle.splashFactory,
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: forest,
          selectionColor: Color(0x3378966A),
          selectionHandleColor: forest,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: forest,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: forest,
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            side: const BorderSide(color: Color(0xFFD8E1D5)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: forest,
            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          titleTextStyle: const TextStyle(color: Color(0xFF26382E), fontSize: 18, fontWeight: FontWeight.w900),
          contentTextStyle: const TextStyle(color: Color(0xFF68766C), fontSize: 13.5, height: 1.5),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: forest,
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: forest,
          thumbColor: forest,
          overlayColor: Color(0x1F174D35),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: forest,
          linearTrackColor: Color(0xFFE7ECE3),
          circularTrackColor: Color(0xFFE7ECE3),
        ),
      ),
      home: const FarmAppScreen(),
    );
  }
}
