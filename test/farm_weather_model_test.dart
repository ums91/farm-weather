import 'package:farm_weather/models/farm_weather.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _payload({bool withHourly = true}) => <String, dynamic>{
      'timezone': 'Asia/Kolkata',
      'current': <String, dynamic>{
        'time': '2026-12-10T14:15',
        'temperature_2m': 21.4,
        'apparent_temperature': 20.0,
        'relative_humidity_2m': 55,
        'precipitation': 0.0,
        'weather_code': 1,
        'wind_speed_10m': 12.0,
        'wind_direction_10m': 90,
        'wind_gusts_10m': 22.5,
        'is_day': 1,
      },
      'daily': <String, dynamic>{
        'time': ['2026-12-10'],
        'weather_code': [1],
        'temperature_2m_max': [24.0],
        'temperature_2m_min': [10.0],
        'precipitation_probability_max': [20],
      },
      if (withHourly)
        'hourly': <String, dynamic>{
          'time': ['2026-12-10T13:00', '2026-12-10T14:00', '2026-12-10T15:00'],
          'temperature_2m': [20.0, 21.0, 22.0],
          'weather_code': [1, 1, 3],
          'precipitation_probability': [0, 5, 10],
          'is_day': [1, 1, 1],
          'uv_index': [4.0, 5.5, 3.0],
          'dew_point_2m': [8.0, 9.0, 9.5],
        },
    };

void main() {
  test('hourly forecast starts at the current hour and exposes UV, gusts and dew point', () {
    final weather = FarmWeather.fromJson(_payload(), 'Srinagar', 'India');
    expect(weather.hourly.length, 2);
    expect(weather.hourly.first.temperature, 21.0);
    expect(weather.hourly.last.weatherCode, 3);
    expect(weather.uvIndex, 5.5);
    expect(weather.windGusts, 22.5);
    expect(weather.dewPoint, 9.0);
  });

  test('responses without an hourly block still parse', () {
    final weather = FarmWeather.fromJson(_payload(withHourly: false), 'Srinagar', 'India');
    expect(weather.hourly, isEmpty);
    expect(weather.uvIndex, 0);
    expect(weather.temperature, 21.4);
  });
}
