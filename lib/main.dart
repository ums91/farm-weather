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
    return MaterialApp(
      title: 'FarmWeather',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F1E8),
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          primary: forest,
          surface: const Color(0xFFF5F1E8),
        ),
        fontFamily: 'Arial',
      ),
      home: const FarmAppScreen(),
    );
  }
}
