import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'farm_simulation.dart';

/// One reading of the farm, taken once per farm hour (one real minute).
class FarmSample {
  const FarmSample({required this.key, required this.coins, required this.moisture, required this.health, required this.water, required this.feed});

  /// farmDay * 24 + farmHour, so every farm hour has a unique, ordered key.
  final int key;
  final double coins;
  final double moisture;
  final double health;
  final double water;
  final double feed;

  factory FarmSample.from(FarmSimulation farm) {
    double average(Iterable<double> values) => values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
    return FarmSample(
      key: farm.farmDay * 24 + farm.farmHour,
      coins: farm.coins.toDouble(),
      moisture: average(farm.crops.map((c) => c.moisture)),
      health: average(farm.animals.map((a) => a.health)),
      water: farm.waterLitres,
      feed: farm.feedKg,
    );
  }

  Map<String, dynamic> toJson() => {'k': key, 'c': coins, 'm': moisture, 'h': health, 'w': water, 'f': feed};

  static FarmSample fromJson(Map<String, dynamic> json) => FarmSample(
        key: (json['k'] as num).toInt(),
        coins: (json['c'] as num).toDouble(),
        moisture: (json['m'] as num).toDouble(),
        health: (json['h'] as num).toDouble(),
        water: (json['w'] as num).toDouble(),
        feed: (json['f'] as num).toDouble(),
      );
}

/// Rolling record of recent farm hours that powers the Stats charts.
class FarmHistory {
  FarmHistory([List<FarmSample>? samples]) : samples = samples ?? [];

  static const _storageKey = 'farm_history_v1';
  static const maxSamples = 96;
  final List<FarmSample> samples;

  /// Adds a sample unless that farm hour is already recorded. Returns true when something was added.
  bool add(FarmSample sample) {
    if (samples.isNotEmpty && samples.last.key >= sample.key) return false;
    samples.add(sample);
    while (samples.length > maxSamples) {
      samples.removeAt(0);
    }
    return true;
  }

  static Future<FarmHistory> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return FarmHistory();
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return FarmHistory(list.map(FarmSample.fromJson).toList());
    } catch (_) {
      return FarmHistory();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(samples.map((s) => s.toJson()).toList()));
    } catch (_) {
      // History is a nice-to-have; ignore storage failures.
    }
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
  }
}
