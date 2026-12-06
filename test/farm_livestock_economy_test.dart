import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  group('livestock economy', () {
    test('healthy animals generate their species products over farm time', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Clucky', type: 'Chicken', breed: 'Rhode Island Red'),
        FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Holstein Friesian'),
        FarmAnimal(name: 'Nanny', type: 'Goat', breed: 'Farm-raised'),
        FarmAnimal(name: 'Cotton', type: 'Sheep', breed: 'Merino'),
      ]);
      farm.lastTick = DateTime.now().toUtc().subtract(const Duration(minutes: 60));
      farm.advance(temperature: 18, humidity: 55, raining: false);
      expect(farm.livestockInventory['Eggs'], closeTo(.8, .0001));
      expect(farm.livestockInventory['Cow Milk'], closeTo(7, .0001));
      expect(farm.livestockInventory['Goat Milk'], closeTo(2.5, .0001));
      expect(farm.livestockInventory['Wool'], closeTo(.25, .0001));
    });

    test('poor feeding reduces livestock output', () {
      final farm = FarmSimulation(autoCareEnabled: false, animals: [
        FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Jersey', hunger: 55),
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

    test('livestock products persist and older saves remain compatible', () {
      final farm = FarmSimulation(livestockInventory: {'Wool': .75});
      final restored = FarmSimulation.fromJson(farm.toJson());
      expect(restored.livestockInventory['Wool'], .75);
      final oldSave = farm.toJson()..remove('livestockInventory');
      expect(FarmSimulation.fromJson(oldSave).livestockInventory, isEmpty);
    });
  });
}
