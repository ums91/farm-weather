import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  group('community order board', () {
    test('orders persist, consume stock and award coins and XP', () {
      final farm = FarmSimulation();
      final firstOrder = farm.orders.first;
      final stock = firstOrder.livestock ? farm.livestockInventory : farm.inventory;
      stock[firstOrder.product] = firstOrder.quantity;
      final coinsBefore = farm.coins;
      final xpBefore = farm.experience;
      final delivered = farm.deliverOrder(firstOrder.id);
      expect(delivered.delivered, isTrue);
      expect(farm.coins, coinsBefore + firstOrder.rewardCoins);
      expect(farm.experience, xpBefore + firstOrder.rewardXp);
      expect(stock.containsKey(firstOrder.product), isFalse);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.orders.first.delivered, isTrue);
      expect(restored.orderBoardCycle, 0);
      expect(restored.totalOrdersDelivered, 1);
      expect(restored.orderBoardDate, farm.orderBoardDate);
    });

    test('all three deliveries rotate to a fresh board', () {
      final farm = FarmSimulation();
      for (final order in List<FarmOrder>.from(farm.orders)) {
        final stock = order.livestock ? farm.livestockInventory : farm.inventory;
        stock[order.product] = order.quantity;
        farm.deliverOrder(order.id);
      }
      expect(farm.orderBoardCycle, 1);
      expect(farm.orders, hasLength(3));
      expect(farm.orders.every((order) => !order.delivered), isTrue);
    });

    test('an order cannot be delivered without enough inventory', () {
      final farm = FarmSimulation();
      expect(() => farm.deliverOrder(farm.orders.first.id), throwsException);
    });

    test('daily board refreshes once per calendar date and persists its date', () {
      final farm = FarmSimulation(orderBoardDate: '2026-12-10');
      final before = farm.orders.map((order) => order.id).toSet();
      expect(farm.refreshDailyOrders(now: DateTime(2026, 12, 11)), isTrue);
      expect(farm.orderBoardDate, '2026-12-11');
      expect(farm.orders, hasLength(3));
      expect(farm.orders.every((order) => !order.delivered), isTrue);
      expect(farm.refreshDailyOrders(now: DateTime(2026, 12, 11)), isFalse);
      expect(farm.orders.map((order) => order.id).toSet().intersection(before), isEmpty);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.orderBoardDate, '2026-12-11');
      expect(restored.orders.map((order) => order.id).toSet(), farm.orders.map((order) => order.id).toSet());
    });


  });

  group('advanced farm progression', () {
    test('premium upgrades spend coins and persist their levels', () {
      final farm = FarmSimulation(coins: 100000);
      final before = farm.coins;
      farm.buyUpgrade('Tractor Shed');
      farm.buyUpgrade('Solar Pump');
      farm.buyUpgrade('Grain Silo');
      farm.buyUpgrade('Field Expansion');
      expect(farm.tractorLevel, 1);
      expect(farm.solarPumpLevel, 1);
      expect(farm.siloLevel, 1);
      expect(farm.fieldExpansionLevel, 1);
      expect(farm.cropFieldCapacity, 9);
      expect(farm.feedStorageCapacity, 750);
      expect(farm.coins, lessThan(before));
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.tractorLevel, 1);
      expect(restored.solarPumpLevel, 1);
      expect(restored.siloLevel, 1);
      expect(restored.fieldExpansionLevel, 1);
      expect(restored.cropFieldCapacity, 9);
    });

    test('field capacity blocks extra planting until expansion is purchased', () {
      final farm = FarmSimulation(coins: 100000);
      final plotsToFill = farm.cropFieldCapacity - farm.crops.length;
      for (var i = 0; i < plotsToFill; i++) {
        farm.seeds['Lettuce'] = (farm.seeds['Lettuce'] ?? 0) + 1;
        farm.addCrop('Lettuce');
      }
      farm.seeds['Lettuce'] = 10;
      expect(() => farm.addCrop('Lettuce'), throwsException);
      farm.buyUpgrade('Field Expansion');
      farm.addCrop('Lettuce');
      expect(farm.crops.length, 7);
    });

    test('weekly contracts track progress, pay once and persist claims', () {
      final farm = FarmSimulation(coins: 0);
      farm.totalHarvests = 8;
      farm.totalOrdersDelivered = 5;
      farm.totalProduceSales = 6;
      farm.totalLivestockSales = 4;
      expect(farm.canClaimWeeklyChallenge('harvest'), isTrue);
      expect(farm.canClaimWeeklyChallenge('orders'), isTrue);
      expect(farm.canClaimWeeklyChallenge('sales'), isTrue);
      final reward = farm.claimWeeklyChallenge('harvest');
      expect(reward, 1800);
      expect(farm.coins, 1800);
      expect(farm.claimedWeeklyChallenges, contains('harvest'));
      expect(() => farm.claimWeeklyChallenge('harvest'), throwsException);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.claimedWeeklyChallenges, contains('harvest'));
      expect(restored.weeklyOrders, 5);
    });

    test('weekly contracts reset their baselines on a new week', () {
      final farm = FarmSimulation(challengeWeekKey: '2026-12-07', totalHarvests: 12, totalOrdersDelivered: 9, totalProduceSales: 20);
      farm.claimedWeeklyChallenges.add('harvest');
      farm.refreshWeeklyChallenges(now: DateTime(2026, 12, 14));
      expect(farm.weeklyHarvests, 0);
      expect(farm.weeklyOrders, 0);
      expect(farm.weeklySales, 0);
      expect(farm.claimedWeeklyChallenges, isEmpty);
    });
  });

  group('experience rewards', () {
    test('planting, watering, feeding and selling award XP', () {
      final farm = FarmSimulation();
      final crop = farm.crops.first;
      final start = farm.experience;
      farm.addCrop('Lettuce');
      expect(farm.experience, start + 10);
      farm.water(crop, 100);
      expect(farm.experience, start + 15);
      final animal = farm.animals.first;
      farm.feedAnimal(animal, .5);
      expect(farm.experience, start + 18);
      farm.inventory['Tomatoes'] = 5;
      farm.sellProduce('Tomatoes', 1);
      expect(farm.experience, start + 23);
      farm.livestockInventory['Eggs'] = 2;
      farm.sellLivestockProduct('Eggs', 1);
      expect(farm.experience, start + 28);
    });

    test('experience and level persist when farm is serialized', () {
      final farm = FarmSimulation(experience: 275);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.experience, 275);
      expect(restored.level, 2);
      expect(restored.experience % 250, 25);
    });
  });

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

    test('high-level crops unlock progressively from levels 4 through 15', () {
      final farm = FarmSimulation(coins: 10000);
      expect(FarmSimulation.cropUnlockLevels.length, 12);
      expect(farm.isCropUnlocked('Beetroot'), isFalse);
      expect(() => farm.buySeedPack('Beetroot'), throwsException);
      farm.experience = 750;
      expect(farm.isCropUnlocked('Beetroot'), isTrue);
      farm.buySeedPack('Beetroot');
      farm.addCrop('Beetroot');
      expect(farm.crops.last.daysToGrow, 16);
      expect(farm.isCropUnlocked('Watermelons'), isFalse);
      farm.experience = 3500;
      expect(farm.isCropUnlocked('Watermelons'), isTrue);
    });

    test('new achievement ribbons unlock from harvest, level, orders and streaks', () {
      final farm = FarmSimulation(
        experience: 2250,
        totalHarvests: 25,
        harvestedCropTypes: List.generate(15, (i) => 'Crop $i'),
        totalOrdersDelivered: 5,
        dailyStreak: 7,
      );
      final rewards = farm.collectAchievementRewards();
      final ids = rewards.map((reward) => reward.id).toSet();
      expect(ids, containsAll(['harvest_25', 'crop_collector', 'crop_master', 'community_supplier_5', 'level_ten', 'daily_streak_7']));
      expect(FarmSimulation.achievementRibbon('community_supplier_5'), 'Community Ribbon');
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
