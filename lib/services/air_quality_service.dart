import 'dart:convert';
import 'package:http/http.dart' as http;

/// Key-free India air-quality snapshot from the unofficial OAQ mirror.
/// The mirror aggregates CPCB, Airnet and Aurassure readings and refreshes hourly.
class AirQualityReading {
  const AirQualityReading({
    required this.aqi,
    required this.category,
    required this.station,
    required this.city,
    required this.state,
    required this.pollutants,
    required this.updatedAt,
    required this.snapshotAt,
  });

  final int aqi;
  final String category;
  final String station;
  final String city;
  final String state;
  final Map<String, double> pollutants;
  final DateTime? updatedAt;
  final DateTime? snapshotAt;
}

class AirQualityService {
  static const _baseUrl = 'https://oaq.pages.dev';

  Future<AirQualityReading?> fetchForCity(String city) async {
    final uri = Uri.https(_baseUrl, '/index.json');
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Air-quality service returned HTTP ${response.statusCode}.');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final snapshotAt = DateTime.tryParse('${payload['generated_at'] ?? ''}');
    final stations = (payload['stations'] as List?) ?? const [];

    final matches = stations
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) {
          final stationCity = (item['city'] ?? '').toString().toLowerCase();
          return stationCity.contains(city.toLowerCase()) &&
              (item['aqi'] is num);
        })
        .toList();

    if (matches.isEmpty) return null;

    // Prefer CPCB's regulatory network, then the freshest station observation.
    matches.sort((a, b) {
      final aCpcb = a['provider'] == 'cpcb' ? 1 : 0;
      final bCpcb = b['provider'] == 'cpcb' ? 1 : 0;
      if (aCpcb != bCpcb) return bCpcb.compareTo(aCpcb);
      final aTime = DateTime.tryParse('${a['ts'] ?? ''}')?.millisecondsSinceEpoch ?? 0;
      final bTime = DateTime.tryParse('${b['ts'] ?? ''}')?.millisecondsSinceEpoch ?? 0;
      return bTime.compareTo(aTime);
    });

    final station = matches.first;
    final rawPollutants = station['pollutants'];
    final pollutants = <String, double>{};
    if (rawPollutants is Map) {
      for (final entry in rawPollutants.entries) {
        final value = entry.value;
        if (value is num) pollutants[entry.key.toString()] = value.toDouble();
      }
    }

    return AirQualityReading(
      aqi: (station['aqi'] as num).round(),
      category: (station['band'] ?? 'unknown').toString(),
      station: (station['name'] ?? 'Monitoring station').toString(),
      city: (station['city'] ?? city).toString(),
      state: (station['state'] ?? '').toString(),
      pollutants: pollutants,
      updatedAt: DateTime.tryParse('${station['ts'] ?? ''}') ?? snapshotAt,
      snapshotAt: snapshotAt,
    );
  }
}
