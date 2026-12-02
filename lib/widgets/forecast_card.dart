import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/farm_weather.dart';

IconData weatherIcon(int code) {
  if (code == 0) return Icons.wb_sunny_rounded;
  if (code <= 3) return Icons.cloud_rounded;
  if (code <= 48) return Icons.foggy;
  if (code <= 67 || (code >= 80 && code <= 82)) return Icons.grain_rounded;
  if (code <= 77 || code == 85 || code == 86) return Icons.ac_unit_rounded;
  return Icons.thunderstorm_rounded;
}

class ForecastCard extends StatelessWidget {
  const ForecastCard({super.key, required this.forecast, required this.isToday});
  final DailyForecast forecast;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final color = forecast.weatherCode == 0 ? const Color(0xFFD99B37) : const Color(0xFF668C9B);
    return Container(
      width: 105,
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
      decoration: BoxDecoration(
        color: isToday ? const Color(0xFFEEF4EA) : const Color(0xFFFAFBF8),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: isToday ? const Color(0xFFD8E6D2) : const Color(0xFFEDF0EA)),
      ),
      child: Column(children: [
        Text(isToday ? 'Today' : DateFormat('EEE').format(forecast.date),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF59675D))),
        const SizedBox(height: 13),
        Icon(weatherIcon(forecast.weatherCode), color: color, size: 27),
        const SizedBox(height: 12),
        Text('${forecast.max.round()}°', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text('${forecast.min.round()}°', style: const TextStyle(fontSize: 12, color: Color(0xFF879188))),
        const SizedBox(height: 9),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.water_drop, size: 11, color: Color(0xFF6D9CB4)),
          const SizedBox(width: 3),
          Text('${forecast.rainChance}%', style: const TextStyle(fontSize: 10, color: Color(0xFF718A96))),
        ]),
      ]),
    );
  }
}
