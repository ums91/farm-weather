import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  group('daily farm rewards', () {
    test('credits a daily bonus when a farm day completes and increases streak reward', () {
      final farm = FarmSimulation()..lastTick = DateTime.now().toUtc().subtract(const Duration(minutes: 24));
      final first = farm.advance(temperature: 20, humidity: 55, raining: false);
      expect(first, 75);
      expect(farm.dailyStreak, 1);
      expect(farm.coins, 325);
      farm.lastTick = DateTime.now().toUtc().subtract(const Duration(minutes: 24));
      final second = farm.advance(temperature: 20, humidity: 55, raining: false);
      expect(second, 90);
      expect(farm.dailyStreak, 2);
      expect(farm.totalDailyBonusCoins, 165);
    });

    test('daily bonus scales up and caps at a ten-day streak', () {
      expect(FarmSimulation.dailyBonusForStreak(1), 75);
      expect(FarmSimulation.dailyBonusForStreak(5), 135);
      expect(FarmSimulation.dailyBonusForStreak(10), 210);
      expect(FarmSimulation.dailyBonusForStreak(20), 210);
    });

    test('achievement rewards are one-time and award coins', () {
      final farm = FarmSimulation(totalHarvests: 1);
      final first = farm.collectAchievementRewards();
      expect(first.map((r) => r.id), contains('first_harvest'));
      expect(farm.coins, 290);
      expect(farm.collectAchievementRewards(), isEmpty);
      expect(farm.coins, 290);
    });

    test('achievement progress and daily streak persist across saves', () {
      final farm = FarmSimulation(dailyStreak: 4, lastRewardedFarmDay: 7, totalDailyBonusCoins: 140, totalHarvests: 5, harvestedCropTypes: ['Tomatoes', 'Corn', 'Wheat'], claimedAchievements: ['first_harvest']);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.dailyStreak, 4);
      expect(restored.lastRewardedFarmDay, 7);
      expect(restored.totalDailyBonusCoins, 140);
      expect(restored.totalHarvests, 5);
      expect(restored.harvestedCropTypes, hasLength(3));
      expect(restored.claimedAchievements, contains('first_harvest'));
    });
  });
}
