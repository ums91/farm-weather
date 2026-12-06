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
      observedAt: DateTime.parse(current['time'] as String),
      timezone: (json['timezone'] as String?) ?? 'Local time',
      weatherCode: (current['weather_code'] as num).toInt(),
      isDay: (current['is_day'] as num).toInt() == 1,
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
