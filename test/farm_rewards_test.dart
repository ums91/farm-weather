import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  group('community order board', () {
    test('orders persist, consume stock and award coins and XP', () {
      final farm = FarmSimulation();
      final firstOrder = farm.orders.first;
      farm.inventory[firstOrder.product] = firstOrder.quantity;
      final coinsBefore = farm.coins;
      final xpBefore = farm.experience;
      final delivered = farm.deliverOrder(firstOrder.id);
      expect(delivered.delivered, isTrue);
      expect(farm.coins, coinsBefore + firstOrder.rewardCoins);
      expect(farm.experience, xpBefore + firstOrder.rewardXp);
      expect(farm.inventory.containsKey(firstOrder.product), isFalse);
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.orders.first.delivered, isTrue);
      expect(restored.orderBoardCycle, 0);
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

    test('daily board refreshes once when the calendar date changes and persists', () {
      final farm = FarmSimulation();
      final dayOne = DateTime(2026, 12, 10);
      farm.refreshDailyOrders(dayOne);
      final firstCycle = farm.orderBoardCycle;
      final firstIds = farm.orders.map((order) => order.id).toList();
      farm.orders.first.delivered = true;
      farm.refreshDailyOrders(dayOne);
      expect(farm.orderBoardCycle, firstCycle);
      expect(farm.orders.first.delivered, isTrue);
      farm.refreshDailyOrders(dayOne.add(const Duration(days: 1)));
      expect(farm.orderBoardCycle, firstCycle + 1);
      expect(farm.orders.every((order) => !order.delivered), isTrue);
      expect(farm.orders.map((order) => order.id).toList(), isNot(firstIds));
      final restored = FarmSimulation.fromJson(farm.toJson());
      restored.refreshDailyOrders(dayOne.add(const Duration(days: 1)));
      expect(restored.orderBoardCycle, farm.orderBoardCycle);
    });

    test('high-level crops remain locked until their required level', () {
      final farm = FarmSimulation(coins: 1000);
      expect(() => farm.buySeedPack('Pumpkins'), throwsException);
      final advanced = FarmSimulation(coins: 1000, experience: 750);
      advanced.buySeedPack('Pumpkins');
      expect(advanced.seeds['Pumpkins'], 5);
    });

    test('an order cannot be delivered without enough inventory', () {
      final farm = FarmSimulation();
      expect(() => farm.deliverOrder(farm.orders.first.id), throwsException);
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
