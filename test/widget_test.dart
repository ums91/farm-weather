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

  test('market purchases deduct coins and add seed stock', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 100);
    farm.buySeedPack('Tomatoes');
    expect(farm.coins, 65);
    expect(farm.seeds['Tomatoes'], 7);
    farm.addCrop('Tomatoes');
    expect(farm.seeds['Tomatoes'], 6);
    expect(farm.crops.single.name, 'Tomatoes');
  });

  test('harvested plot can be replanted in the same field with a fresh growth cycle', () {
    final farm = FarmSimulation(
      crops: [FarmCrop(name: 'Tomatoes', field: 'Tomato Field', progress: 100, moisture: 80, daysToGrow: 12)],
      animals: [],
      seeds: {'Radishes': 2},
    );
    farm.harvest(farm.crops.single);
    farm.addCrop('Radishes', field: 'Tomato Field');

    expect(farm.crops.single.field, 'Tomato Field');
    expect(farm.crops.single.name, 'Radishes');
    expect(farm.crops.single.progress, 0);
    expect(farm.crops.single.moisture, 65);
    expect(farm.seeds['Radishes'], 1);
  });

  test('cannot plant a second crop into an occupied field', () {
    final farm = FarmSimulation(
      crops: [FarmCrop(name: 'Tomatoes', field: 'Tomato Field', progress: 20, moisture: 65, daysToGrow: 12)],
      animals: [],
      seeds: {'Radishes': 2},
    );
    expect(() => farm.addCrop('Radishes', field: 'Tomato Field'), throwsException);
    expect(farm.seeds['Radishes'], 2);
    expect(farm.crops.length, 1);
  });

  test('market animal and supply purchases update farm resources', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 500);
    farm.buyAnimal('Chicken');
    farm.buyFeed();
    farm.buyWater();
    expect(farm.animals.length, 1);
    expect(farm.feedKg, 370);
    expect(farm.waterLitres, 9200);
    expect(farm.coins, 350);
  });

  test('farm upgrades affect simulation and persist', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 1000);
    farm.buyUpgrade('Greenhouse');
    farm.buyUpgrade('Irrigation');
    farm.buyUpgrade('Barn');
    final restored = FarmSimulation.fromJson(farm.toJson());
    expect(restored.greenhouseLevel, 1);
    expect(restored.irrigationLevel, 1);
    expect(restored.barnLevel, 1);
    expect(restored.coins, 250);
  });

  test('market rejects purchases the farm cannot afford', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 10);
    expect(() => farm.buyAnimal('Cow'), throwsException);
    expect(() => farm.buySeedPack('Tomatoes'), throwsException);
    expect(farm.coins, 10);
  });

  test('quick crops use short crop-specific growing cycles', () {
    final farm = FarmSimulation(crops: [], animals: [], seeds: {
      'Radishes': 1, 'Spinach': 1, 'Spring Onions': 1,
      'Green Beans': 1, 'Cucumbers': 1, 'Peas': 1,
    });
    for (final crop in ['Radishes', 'Spinach', 'Spring Onions', 'Green Beans', 'Cucumbers', 'Peas']) {
      farm.addCrop(crop);
    }
    final cycles = {for (final crop in farm.crops) crop.name: crop.daysToGrow};
    expect(cycles['Radishes'], 5);
    expect(cycles['Spinach'], 6);
    expect(cycles['Spring Onions'], 7);
    expect(cycles['Green Beans'], 8);
    expect(cycles['Cucumbers'], 9);
    expect(cycles['Peas'], 9);
    expect(cycles.values.every((days) => days <= 9), isTrue);
  });

  test('quick crops have crop-specific harvest yields and market prices', () {
    final farm = FarmSimulation(crops: [], animals: [], coins: 0);
    farm.inventory['Radishes'] = 10;
    farm.inventory['Cucumbers'] = 10;
    expect(farm.sellProduce('Radishes', 10), 70);
    expect(farm.sellProduce('Cucumbers', 10), 60);
    expect(farm.inventory, isEmpty);
  });
}
