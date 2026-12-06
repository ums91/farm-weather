import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/services/farm_simulation.dart';

void main() {
  test('harvest stores produce, awards experience and clears the field', () {
    final crop = FarmCrop(name: 'Tomatoes', field: 'Greenhouse', progress: 100, moisture: 80, daysToGrow: 12);
    final farm = FarmSimulation(crops: [crop], animals: []);

    final reward = farm.harvest(crop);

    expect(reward.crop, 'Tomatoes');
    expect(reward.quantityKg, greaterThan(0));
    expect(reward.xp, 50);
    expect(farm.inventory['Tomatoes'], reward.quantityKg);
    expect(farm.experience, 50);
    expect(farm.crops, isEmpty);
  });

  test('selling produce credits coins and removes sold inventory', () {
    final farm = FarmSimulation(crops: [], animals: []);
    farm.inventory['Tomatoes'] = 10;

    final earned = farm.sellProduce('Tomatoes', 10);

    expect(earned, 80);
    expect(farm.coins, 330);
    expect(farm.inventory, isEmpty);
  });

  test('inventory, wallet and experience survive save restoration', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 475, experience: 310, inventory: {'Corn': 12.5});
    final restored = FarmSimulation.fromJson(farm.toJson());

    expect(restored.coins, 475);
    expect(restored.experience, 310);
    expect(restored.level, 2);
    expect(restored.inventory['Corn'], 12.5);
  });
}
