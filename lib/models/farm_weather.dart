class FarmWeather {
  const FarmWeather({
    required this.location,
    required this.country,
    required this.temperature,
    required this.feelsLike,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.precipitationProbability,
    required this.rainfallMm,
    required this.observedAt,
    required this.timezone,
    required this.weatherCode,
    required this.isDay,
    required this.daily,
    this.hourly = const [],
    this.uvIndex = 0,
    this.windGusts = 0,
    this.dewPoint = 0,
  });

  final String location;
  final String country;
  final double temperature;
  final double feelsLike;
  final int humidity;
  final double windSpeed;
  final int windDirection;
  final int precipitationProbability;
  final double rainfallMm;
  final DateTime observedAt;
  final String timezone;
  final int weatherCode;
  final bool isDay;
  final List<DailyForecast> daily;
  final List<HourlyForecast> hourly;
  final double uvIndex;
  final double windGusts;
  final double dewPoint;

  String get condition => weatherDescription(weatherCode);

  factory FarmWeather.fromJson(
    Map<String, dynamic> json,
    String location,
    String country,
  ) {
    final current = json['current'] as Map<String, dynamic>;
    final dailyJson = json['daily'] as Map<String, dynamic>;
    final times = (dailyJson['time'] as List).cast<String>();
    final codes = (dailyJson['weather_code'] as List).cast<num>();
    final max = (dailyJson['temperature_2m_max'] as List).cast<num>();
    final min = (dailyJson['temperature_2m_min'] as List).cast<num>();
    final rain = (dailyJson['precipitation_probability_max'] as List).cast<num>();
    final observed = DateTime.parse(current['time'] as String);

    // Hourly block is optional so older cached responses still parse.
    final hourly = <HourlyForecast>[];
    var uv = 0.0;
    var dew = 0.0;
    final hourlyJson = json['hourly'];
    if (hourlyJson is Map<String, dynamic>) {
      final hTimes = (hourlyJson['time'] as List).cast<String>();
      final hTemp = hourlyJson['temperature_2m'] as List;
      final hCode = hourlyJson['weather_code'] as List;
      final hRain = hourlyJson['precipitation_probability'] as List;
      final hDay = hourlyJson['is_day'] as List;
      final hUv = hourlyJson['uv_index'] as List?;
      final hDew = hourlyJson['dew_point_2m'] as List?;
      final from = DateTime(observed.year, observed.month, observed.day, observed.hour);
      var start = -1;
      for (var i = 0; i < hTimes.length; i++) {
        if (!DateTime.parse(hTimes[i]).isBefore(from)) {
          start = i;
          break;
        }
      }
      if (start >= 0) {
        final end = start + 24 < hTimes.length ? start + 24 : hTimes.length;
        for (var i = start; i < end; i++) {
          hourly.add(HourlyForecast(
            time: DateTime.parse(hTimes[i]),
            temperature: _asDouble(hTemp[i]),
            weatherCode: _asDouble(hCode[i]).round(),
            rainChance: _asDouble(hRain[i]).round(),
            isDay: _asDouble(hDay[i]) == 1,
          ));
        }
        if (hUv != null) uv = _asDouble(hUv[start]);
        if (hDew != null) dew = _asDouble(hDew[start]);
      }
    }

    return FarmWeather(
      location: location,
      country: country,
      temperature: (current['temperature_2m'] as num).toDouble(),
      feelsLike: (current['apparent_temperature'] as num).toDouble(),
      humidity: (current['relative_humidity_2m'] as num).round(),
      windSpeed: (current['wind_speed_10m'] as num).toDouble(),
      windDirection: (current['wind_direction_10m'] as num).round(),
      precipitationProbability: rain.isEmpty ? 0 : rain.first.toInt(),
      rainfallMm: ((current['precipitation'] as num?) ?? 0).toDouble(),
      observedAt: observed,
      timezone: (json['timezone'] as String?) ?? 'Local time',
      weatherCode: (current['weather_code'] as num).toInt(),
      isDay: (current['is_day'] as num).toInt() == 1,
      hourly: hourly,
      uvIndex: uv,
      windGusts: _asDouble(current['wind_gusts_10m']),
      dewPoint: dew,
      daily: List.generate(times.length, (i) => DailyForecast(
        date: DateTime.parse(times[i]),
        weatherCode: codes[i].toInt(),
        max: max[i].toDouble(),
        min: min[i].toDouble(),
        rainChance: rain[i].toInt(),
      )),
    );
  }
}

double _asDouble(dynamic value) => value is num ? value.toDouble() : 0.0;

class HourlyForecast {
  const HourlyForecast({
    required this.time,
    required this.temperature,
    required this.weatherCode,
    required this.rainChance,
    required this.isDay,
  });

  final DateTime time;
  final double temperature;
  final int weatherCode;
  final int rainChance;
  final bool isDay;
}

class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.weatherCode,
    required this.max,
    required this.min,
    required this.rainChance,
  });

  final DateTime date;
  final int weatherCode;
  final double max;
  final double min;
  final int rainChance;
}

String weatherDescription(int code) {
  if (code == 0) return 'Clear sky';
  if (code <= 3) return 'Partly cloudy';
  if (code == 45 || code == 48) return 'Fog';
  if (code <= 57) return 'Drizzle';
  if (code <= 67) return 'Rain';
  if (code <= 77) return 'Snow';
  if (code <= 82) return 'Rain showers';
  if (code <= 86) return 'Snow showers';
  if (code >= 95) return 'Thunderstorm';
  return 'Cloudy';
}
