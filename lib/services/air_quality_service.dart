import 'dart:convert';
import 'dart:math' as math;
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
  static const _host = 'oaq.pages.dev';
  static const _srinagarLat = 34.0837;
  static const _srinagarLon = 74.7973;
  static const _maxNearbyKm = 100.0;

  double? _number(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value');

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const earthRadius = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.pow(math.sin(dLon / 2), 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  Future<AirQualityReading?> fetchForCity(String city) async {
    final uri = Uri.https(_host, '/index.json');
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Air-quality service returned HTTP ${response.statusCode}.');
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final snapshotAt = DateTime.tryParse('${payload['generated_at'] ?? ''}');
    final stations = (payload['stations'] as List?) ?? const [];
    final cityKey = city.toLowerCase();

    final matches = <Map<String, dynamic>>[];
    for (final raw in stations.whereType<Map>()) {
      final item = Map<String, dynamic>.from(raw);
      if (_number(item['aqi']) == null) continue;
      final stationCity = (item['city'] ?? '').toString().toLowerCase();
      final exactCity = stationCity.contains(cityKey);
      final lat = _number(item['lat']);
      final lon = _number(item['lon']);
      final distance = lat != null && lon != null
          ? _distanceKm(_srinagarLat, _srinagarLon, lat, lon)
          : null;

      // Use Srinagar stations first; if none report a numeric AQI, allow a
      // geographically nearby station, but never substitute a distant city.
      if (exactCity || (distance != null && distance <= _maxNearbyKm)) {
        item['_exactCity'] = exactCity;
        item['_distanceKm'] = distance ?? 99999.0;
        matches.add(item);
      }
    }

    if (matches.isEmpty) return null;

    matches.sort((a, b) {
      final aExact = a['_exactCity'] == true ? 1 : 0;
      final bExact = b['_exactCity'] == true ? 1 : 0;
      if (aExact != bExact) return bExact.compareTo(aExact);
      final distanceOrder = (a['_distanceKm'] as double)
          .compareTo(b['_distanceKm'] as double);
      if (distanceOrder != 0) return distanceOrder;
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
        final value = _number(entry.value);
        if (value != null) pollutants[entry.key.toString()] = value;
      }
    }

    final exactCity = station['_exactCity'] == true;
    final stationCity = (station['city'] ?? city).toString();
    final distance = station['_distanceKm'] as double;

    return AirQualityReading(
      aqi: _number(station['aqi'])!.round(),
      category: (station['band'] ?? 'unknown').toString(),
      station: (station['name'] ?? 'Monitoring station').toString(),
      city: exactCity
          ? stationCity
          : '$stationCity · ${distance.round()} km from $city',
      state: (station['state'] ?? '').toString(),
      pollutants: pollutants,
      updatedAt: DateTime.tryParse('${station['ts'] ?? ''}') ?? snapshotAt,
      snapshotAt: snapshotAt,
    );
  }
}
