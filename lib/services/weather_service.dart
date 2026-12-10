import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/farm_weather.dart';

class LocationResult {
  const LocationResult({
    required this.name,
    required this.country,
    required this.admin1,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String country;
  final String admin1;
  final double latitude;
  final double longitude;
}

class WeatherService {
  static const _headers = {'Accept': 'application/json'};

  Future<List<LocationResult>> searchLocations(String query) async {
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': query,
      'count': '6',
      'language': 'en',
      'format': 'json',
    });
    final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Location search failed (${response.statusCode}).');
    }
    final results = (jsonDecode(response.body)['results'] as List?) ?? [];
    return results.map((item) => LocationResult(
      name: item['name'] as String,
      country: (item['country'] as String?) ?? '',
      admin1: (item['admin1'] as String?) ?? '',
      latitude: (item['latitude'] as num).toDouble(),
      longitude: (item['longitude'] as num).toDouble(),
    )).toList();
  }

  Future<FarmWeather> fetchWeather(LocationResult location) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': location.latitude.toString(),
      'longitude': location.longitude.toString(),
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m,wind_direction_10m,wind_gusts_10m,is_day',
      'hourly': 'temperature_2m,weather_code,precipitation_probability,is_day,uv_index,dew_point_2m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'timezone': 'auto',
      'temperature_unit': 'celsius',
      'wind_speed_unit': 'kmh',
      'forecast_days': '7',
    });
    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw Exception('Weather request failed (${response.statusCode}).');
    }
    return FarmWeather.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
      location.name,
      location.country,
    );
  }
}
