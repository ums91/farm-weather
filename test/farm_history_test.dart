import 'package:farm_weather/services/farm_history.dart';
import 'package:flutter_test/flutter_test.dart';

FarmSample _sample(int key) => FarmSample(key: key, coins: key.toDouble(), moisture: 50, health: 90, water: 100, feed: 10);

void main() {
  test('history keeps ordered, unique samples and trims to the limit', () {
    final history = FarmHistory();
    expect(history.add(_sample(1)), isTrue);
    expect(history.add(_sample(1)), isFalse);
    expect(history.add(_sample(0)), isFalse);
    for (var key = 2; key <= 120; key++) {
      history.add(_sample(key));
    }
    expect(history.samples.length, FarmHistory.maxSamples);
    expect(history.samples.last.key, 120);
    expect(history.samples.first.key, 120 - FarmHistory.maxSamples + 1);
  });

  test('samples survive a JSON round trip', () {
    final restored = FarmSample.fromJson(_sample(42).toJson());
    expect(restored.key, 42);
    expect(restored.coins, 42.0);
    expect(restored.moisture, 50.0);
  });
}
