import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  group('livestock economy', () {
    test('healthy animals generate their species products over farm time', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Clucky', type: 'Chicken', breed: 'Rhode Island Red', hunger: 100, hydration: 100),
        FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Holstein Friesian', hunger: 100, hydration: 100),
        FarmAnimal(name: 'Nanny', type: 'Goat', breed: 'Farm-raised', hunger: 100, hydration: 100),
        FarmAnimal(name: 'Cotton', type: 'Sheep', breed: 'Merino', hunger: 100, hydration: 100),
        FarmAnimal(name: 'Penny', type: 'Pig', breed: 'Large White', hunger: 100, hydration: 100),
      ]);
      farm.lastTick = DateTime.now().toUtc().subtract(const Duration(minutes: 60));
      farm.advance(temperature: 18, humidity: 55, raining: false);
      expect(farm.livestockInventory['Eggs'], closeTo(.8, .0001));
      expect(farm.livestockInventory['Cow Milk'], closeTo(7, .0001));
      expect(farm.livestockInventory['Goat Milk'], closeTo(2.5, .0001));
      expect(farm.livestockInventory['Wool'], closeTo(.25, .0001));
      expect(farm.livestockInventory['Manure'], closeTo(.5, .0001));
    });

    test('production timers estimate next unit from current stock and animal care', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Clucky', type: 'Chicken', breed: 'Rhode Island Red', hunger: 100, hydration: 100),
      ]);
      expect(farm.livestockProductionRatePerFarmHour('Eggs'), closeTo(.8 / 24, .0001));
      expect(farm.livestockHoursToNextUnit('Eggs'), closeTo(30, .001));
      farm.livestockInventory['Eggs'] = .5;
      expect(farm.livestockProductProgress('Eggs'), .5);
      expect(farm.livestockHoursToNextUnit('Eggs'), closeTo(15, .001));
      expect(farm.livestockHoursToNextUnit('Cow Milk'), double.infinity);
    });

    test('daily livestock revenue reflects herd size, product prices and care', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Clucky', type: 'Chicken', breed: 'Rhode Island Red', hunger: 100, hydration: 100),
        FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Holstein Friesian', hunger: 100, hydration: 100),
      ]);
      expect(farm.livestockDailyRevenueEstimate(), closeTo((.8 * 2) + (7 * 3), .0001));
      farm.animals.first.hunger = 10;
      expect(farm.livestockDailyRevenueEstimate(), closeTo(21, .0001));
    });

    test('poor feeding reduces livestock output', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Jersey', hunger: 55, hydration: 100),
      ]);
      farm.lastTick = DateTime.now().toUtc().subtract(const Duration(minutes: 60));
      farm.advance(temperature: 18, humidity: 55, raining: false);
      expect(farm.livestockInventory['Cow Milk'], closeTo(3.5, .0001));
    });

    test('livestock product sales credit coins and reduce stored stock', () {
      final farm = FarmSimulation(livestockInventory: {'Eggs': 4.0}, coins: 10);
      final earned = farm.sellLivestockProduct('Eggs', 4);
      expect(earned, 8);
      expect(farm.coins, 18);
      expect(farm.livestockInventory, isEmpty);
    });

    test('pig is available to buy and produces manure', () {
      final farm = FarmSimulation(coins: 250, animals: []);
      farm.buyAnimal('Pig');
      expect(farm.animals.single.type, 'Pig');
      expect(farm.coins, 100);
      expect(FarmSimulation.livestockProductPrices['Manure'], 2);
    });

    test('existing saves receive one starter pig only once', () {
      final oldSave = FarmSimulation(animals: [FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Jersey')]).toJson()..remove('pigIntroductionComplete');
      final migrated = FarmSimulation.fromJson(oldSave);
      expect(migrated.animals.where((animal) => animal.type == 'Pig').length, 1);
      final reloaded = FarmSimulation.fromJson(migrated.toJson());
      expect(reloaded.animals.where((animal) => animal.type == 'Pig').length, 1);
      reloaded.animals.removeWhere((animal) => animal.type == 'Pig');
      expect(FarmSimulation.fromJson(reloaded.toJson()).animals.where((animal) => animal.type == 'Pig'), isEmpty);
    });

    test('livestock products persist and older saves remain compatible', () {
      final farm = FarmSimulation(livestockInventory: {'Wool': .75});
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.livestockInventory['Wool'], .75);
      final oldSave = farm.toJson()..remove('livestockInventory');
      expect(FarmSimulation.fromJson(oldSave).livestockInventory, isEmpty);
    });
  });
}
