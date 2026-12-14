import 'dart:convert';
import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';

class FarmCrop {
  FarmCrop({required this.name, required this.field, required this.progress, required this.moisture, required this.daysToGrow});
  String name, field;
  double progress, moisture;
  int daysToGrow;
  Map<String, dynamic> toJson() => {'name': name, 'field': field, 'progress': progress, 'moisture': moisture, 'daysToGrow': daysToGrow};
  factory FarmCrop.fromJson(Map<String, dynamic> j) => FarmCrop(name: j['name'], field: j['field'], progress: (j['progress'] as num).toDouble(), moisture: (j['moisture'] as num).toDouble(), daysToGrow: j['daysToGrow']);
}

class FarmAnimal {
  FarmAnimal({required this.name, required this.type, required this.breed, this.health = 100, this.hunger = 75, this.hydration = 75, this.energy = 100});
  String name, type, breed;
  double health, hunger, hydration, energy;
  String routineState(double farmHour) => farmHour >= 20 || farmHour < 6 ? 'Sleeping' : energy < 18 ? 'Resting' : 'Active';
  Map<String, dynamic> toJson() => {'name': name, 'type': type, 'breed': breed, 'health': health, 'hunger': hunger, 'hydration': hydration, 'energy': energy};
  factory FarmAnimal.fromJson(Map<String, dynamic> j) => FarmAnimal(name: j['name'], type: j['type'], breed: j['breed'], health: (j['health'] as num).toDouble(), hunger: (j['hunger'] as num).toDouble(), hydration: (j['hydration'] as num?)?.toDouble() ?? 75, energy: (j['energy'] as num?)?.toDouble() ?? 100);
}

String _randomFarmName() {
  const names = ['Cedarbrook Farm', 'Meadowlight Acres', 'Willow Creek Farm', 'Sunrise Orchard', 'Misty Ridge Farm', 'Oakfield Homestead', 'Riverbend Fields', 'Golden Harvest Estate', 'Bluebell Meadows', 'Highland Grove'];
  return names[DateTime.now().microsecondsSinceEpoch % names.length];
}

class FarmHarvestReward {
  const FarmHarvestReward({required this.crop, required this.quantityKg, required this.xp});
  final String crop;
  final double quantityKg;
  final int xp;
}

class FarmAchievementReward { const FarmAchievementReward({required this.id, required this.title, required this.coins}); final String id, title; final int coins; }

class FarmOrder {
  FarmOrder({required this.id, required this.product, required this.quantity, required this.livestock, required this.rewardCoins, required this.rewardXp, this.delivered = false});
  final String id;
  final String product;
  final double quantity;
  final bool livestock;
  final int rewardCoins;
  final int rewardXp;
  bool delivered;

  Map<String, dynamic> toJson() => {'id': id, 'product': product, 'quantity': quantity, 'livestock': livestock, 'rewardCoins': rewardCoins, 'rewardXp': rewardXp, 'delivered': delivered};
  factory FarmOrder.fromJson(Map<String, dynamic> json) => FarmOrder(
    id: json['id'] as String,
    product: json['product'] as String,
    quantity: (json['quantity'] as num).toDouble(),
    livestock: json['livestock'] as bool? ?? false,
    rewardCoins: (json['rewardCoins'] as num).toInt(),
    rewardXp: (json['rewardXp'] as num).toInt(),
    delivered: json['delivered'] as bool? ?? false,
  );
}

String _farmWeekKey([DateTime? date]) { final d = date ?? DateTime.now(); final day = DateTime.utc(d.year, d.month, d.day); final monday = day.subtract(Duration(days: day.weekday - 1)); return '${monday.year.toString().padLeft(4, '0')}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}'; }

String _farmDateKey([DateTime? date]) { final value = date ?? DateTime.now(); return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}'; }

List<FarmOrder> _generateFarmOrders(String dateKey, int cycle, {int level = 1}) {
  const products = ['Tomatoes', 'Eggs', 'Corn', 'Cow Milk', 'Wheat', 'Goat Milk', 'Potatoes', 'Wool', 'Lettuce', 'Carrots', 'Radishes', 'Spinach', 'Spring Onions', 'Green Beans', 'Cucumbers', 'Peas', 'Beetroot', 'Bell Peppers', 'Broccoli', 'Cauliflower', 'Eggplant', 'Garlic', 'Sweet Potatoes', 'Pumpkins', 'Strawberries', 'Blueberries', 'Sunflowers', 'Watermelons'];
  const livestock = {'Eggs', 'Cow Milk', 'Goat Milk', 'Wool'};
  const cropLevels = {'Beetroot': 4, 'Bell Peppers': 5, 'Broccoli': 6, 'Cauliflower': 7, 'Eggplant': 8, 'Garlic': 9, 'Sweet Potatoes': 10, 'Pumpkins': 11, 'Strawberries': 12, 'Blueberries': 13, 'Sunflowers': 14, 'Watermelons': 15};
  final eligibleProducts = products.where((product) => !cropLevels.containsKey(product) || level >= cropLevels[product]!).toList();
  final seed = int.parse(dateKey.replaceAll('-', '')) + cycle * 7919;
  final shuffled = List<String>.from(eligibleProducts)..shuffle(math.Random(seed));
  return List.generate(3, (index) {
    final product = shuffled[index];
    final isLivestock = livestock.contains(product);
    final quantity = product == 'Wool' ? .5 + math.Random(seed + index).nextInt(3) * .25 : product == 'Eggs' ? 4.0 + math.Random(seed + index).nextInt(5) : product.contains('Milk') ? 3.0 + math.Random(seed + index).nextInt(5) : 4.0 + math.Random(seed + index).nextInt(7);
    final random = math.Random(seed + 100 + index);
    return FarmOrder(id: '${dateKey}_${cycle}_${product.toLowerCase().replaceAll(' ', '_')}', product: product, quantity: quantity, livestock: isLivestock, rewardCoins: 70 + random.nextInt(81), rewardXp: 25 + random.nextInt(26));
  });
}

class FarmSimulation {
  FarmSimulation({String? farmName, this.gameHours = 0, this.waterLitres = 8200, this.feedKg = 320, this.lastTick, this.lastManualBackupAt, this.autoCareEnabled = true, this.coins = 250, this.experience = 0, Map<String, double>? inventory, Map<String, double>? livestockInventory, Map<String, int>? seeds, this.irrigationLevel = 0, this.greenhouseLevel = 0, this.barnLevel = 0, this.dailyStreak = 0, this.lastRewardedFarmDay = 0, this.totalDailyBonusCoins = 0, this.totalHarvests = 0, this.totalProduceSales = 0, this.totalLivestockSales = 0, List<String>? harvestedCropTypes, List<String>? claimedAchievements, List<FarmCrop>? crops, List<FarmAnimal>? animals, List<String>? activity, List<FarmOrder>? orders, this.orderBoardCycle = 0, String? orderBoardDate, this.totalOrdersDelivered = 0, this.tractorLevel = 0, this.solarPumpLevel = 0, this.siloLevel = 0, this.fieldExpansionLevel = 0, String? challengeWeekKey, this.weeklyHarvestStart = 0, this.weeklyOrdersStart = 0, this.weeklySalesStart = 0, List<String>? claimedWeeklyChallenges})
      : orderBoardDate = orderBoardDate ?? _farmDateKey(),
        challengeWeekKey = challengeWeekKey ?? _farmWeekKey(),
        claimedWeeklyChallenges = claimedWeeklyChallenges ?? [],
        farmName = farmName ?? _randomFarmName(),
        crops = crops ?? [FarmCrop(name: 'Tomatoes', field: 'Greenhouse', progress: 0, moisture: 68, daysToGrow: 12), FarmCrop(name: 'Corn', field: 'North Field', progress: 0, moisture: 61, daysToGrow: 16), FarmCrop(name: 'Wheat', field: 'East Field', progress: 0, moisture: 72, daysToGrow: 20)],
        animals = (animals ?? [FarmAnimal(name: 'Bella', type: 'Cow', breed: 'Holstein Friesian'), FarmAnimal(name: 'Daisy', type: 'Cow', breed: 'Jersey'), FarmAnimal(name: 'Clucky', type: 'Chicken', breed: 'Rhode Island Red'), FarmAnimal(name: 'Cotton', type: 'Sheep', breed: 'Merino')]).where((a) => const {'Cow','Chicken','Sheep','Goat'}.contains(a.type)).toList(),
        activity = activity ?? ['Your farm journey begins. Welcome to your new farm!'],
        inventory = inventory ?? {},
        livestockInventory = livestockInventory ?? {},
        harvestedCropTypes = harvestedCropTypes ?? [],
        claimedAchievements = claimedAchievements ?? [],
        orders = orders ?? _generateFarmOrders(orderBoardDate ?? _farmDateKey(), orderBoardCycle, level: (experience ~/ 250) + 1),
        seeds = seeds ?? {'Lettuce': 2, 'Carrots': 2, 'Potatoes': 2, 'Tomatoes': 2, 'Corn': 2, 'Wheat': 2};
  String farmName;
  double gameHours, waterLitres, feedKg;
  bool autoCareEnabled;
  int coins, experience;
  Map<String, double> inventory;
  Map<String, double> livestockInventory;
  Map<String, int> seeds;
  int irrigationLevel, greenhouseLevel, barnLevel;
  int tractorLevel, solarPumpLevel, siloLevel, fieldExpansionLevel;
  String challengeWeekKey;
  int weeklyHarvestStart, weeklyOrdersStart, weeklySalesStart;
  List<String> claimedWeeklyChallenges;
  int get cropFieldCapacity => 6 + fieldExpansionLevel * 3;
  double get feedStorageCapacity => 500 + siloLevel * 250;
  int get weeklyHarvests => (totalHarvests - weeklyHarvestStart).clamp(0, 1 << 30);
  int get weeklyOrders => (totalOrdersDelivered - weeklyOrdersStart).clamp(0, 1 << 30);
  int get weeklySales => (totalProduceSales + totalLivestockSales - weeklySalesStart).clamp(0, 1 << 30);
  int dailyStreak, lastRewardedFarmDay, totalDailyBonusCoins;
  int totalHarvests, totalProduceSales, totalLivestockSales;
  List<String> harvestedCropTypes, claimedAchievements;
  List<FarmOrder> orders;
  int orderBoardCycle;
  String orderBoardDate;
  int totalOrdersDelivered;
  int get level => experience ~/ 250 + 1;
  DateTime? lastTick;
  DateTime? lastManualBackupAt;
  List<FarmCrop> crops;
  List<FarmAnimal> animals;
  List<String> activity;

  void refreshWeeklyChallenges({DateTime? now}) {
    final week = _farmWeekKey(now);
    if (challengeWeekKey == week) return;
    challengeWeekKey = week;
    weeklyHarvestStart = totalHarvests;
    weeklyOrdersStart = totalOrdersDelivered;
    weeklySalesStart = totalProduceSales + totalLivestockSales;
    claimedWeeklyChallenges.clear();
    log('New weekly farm contracts are available.');
  }

  static const weeklyChallengeCatalog = <({String id, String title, String description, int target, int reward})>[
    (id: 'harvest', title: 'Harvest Rush', description: 'Harvest 8 crops this week.', target: 8, reward: 1800),
    (id: 'orders', title: 'Village Trade Route', description: 'Complete 5 community orders this week.', target: 5, reward: 2600),
    (id: 'sales', title: 'Market Powerhouse', description: 'Complete 10 market sales this week.', target: 10, reward: 3400),
  ];

  int weeklyChallengeProgress(String id) {
    switch (id) {
      case 'harvest': return weeklyHarvests;
      case 'orders': return weeklyOrders;
      case 'sales': return weeklySales;
      default: return 0;
    }
  }

  bool canClaimWeeklyChallenge(String id) {
    final matches = weeklyChallengeCatalog.where((item) => item.id == id);
    if (matches.isEmpty) return false;
    final challenge = matches.first;
    return !claimedWeeklyChallenges.contains(id) && weeklyChallengeProgress(id) >= challenge.target;
  }

  int claimWeeklyChallenge(String id) {
    refreshWeeklyChallenges();
    final matches = weeklyChallengeCatalog.where((item) => item.id == id);
    if (matches.isEmpty) throw Exception('Unknown weekly contract.');
    final challenge = matches.first;
    if (claimedWeeklyChallenges.contains(id)) throw Exception('This weekly contract is already claimed.');
    if (weeklyChallengeProgress(id) < challenge.target) throw Exception('Contract objective is not complete yet.');
    claimedWeeklyChallenges.add(id);
    coins += challenge.reward;
    awardExperience(challenge.reward ~/ 10, 'Completed ${challenge.title}');
    log('Weekly contract claimed: ${challenge.title} · +${challenge.reward} coins.');
    return challenge.reward;
  }

  bool refreshDailyOrders({DateTime? now}) {
    final today = _farmDateKey(now);
    if (orderBoardDate == today) return false;
    orderBoardDate = today;
    orderBoardCycle++;
    orders = _generateFarmOrders(orderBoardDate, orderBoardCycle, level: level);
    log('The community board has posted three new daily orders.');
    return true;
  }

  int advance({required double temperature, required int humidity, required bool raining}) {
    refreshDailyOrders();
    refreshWeeklyChallenges();
    final now = DateTime.now().toUtc();
    if (lastTick == null) { lastTick = now; return 0; }
    final elapsed = now.difference(lastTick!).inSeconds / 60.0;
    if (elapsed <= 0) return 0;
    final hours = (elapsed * 1.0).clamp(0.0, 24.0).toDouble(); // one real minute advances one farm hour
    final previousCompletedDays = (gameHours / 24).floor();
    gameHours += hours;
    var dailyReward = 0;
    final completedDays = (gameHours / 24).floor();
    for (var day = previousCompletedDays + 1; day <= completedDays; day++) {
      dailyStreak = day == lastRewardedFarmDay + 1 ? dailyStreak + 1 : 1;
      final reward = dailyBonusForStreak(dailyStreak);
      coins += reward;
      totalDailyBonusCoins += reward;
      dailyReward += reward;
      lastRewardedFarmDay = day;
      log('Daily farm bonus: +$reward coins for completing farm day $day (day $dailyStreak streak).');
    }
    final previousHour = (gameHours - hours).floor();
    if (autoCareEnabled) {
      for (var absoluteHour = previousHour + 1; absoluteHour <= gameHours.floor(); absoluteHour++) {
        final hourOfDay = absoluteHour % 24;
        if (hourOfDay == 6 || hourOfDay == 12 || hourOfDay == 18) _runScheduledCare(hourOfDay);
      }
    }
    final heatFactor = temperature < 8 ? .45 : temperature > 36 ? .55 : temperature > 30 ? .82 : 1.0;
    final humidityFactor = humidity < 30 ? .78 : humidity > 85 ? .92 : 1.0;
    for (final crop in crops) {
      if (raining) crop.moisture = (crop.moisture + hours * .8).clamp(0, 100).toDouble();
      crop.moisture = (crop.moisture - hours * (temperature > 28 ? .22 : .12) * (1 - solarPumpLevel * .10)).clamp(0, 100).toDouble();
      final waterFactor = crop.moisture < 20 ? .2 : crop.moisture < 35 ? .55 : crop.moisture > 95 ? .85 : 1.0;
      crop.progress = (crop.progress + (hours / (crop.daysToGrow * 24)) * 100 * heatFactor * humidityFactor * waterFactor * (1 + greenhouseLevel * .08 + tractorLevel * .07)).clamp(0, 100).toDouble();
    }
    for (final animal in animals) {
      final heatStress = temperature >= 30 ? 1.35 : temperature >= 25 ? 1.12 : 1.0;
      animal.hunger = (animal.hunger - hours * (.7 * (1 - barnLevel * .06))).clamp(0, 100).toDouble();
      animal.hydration = (animal.hydration - hours * .55 * heatStress).clamp(0, 100).toDouble();
      final farmHour = gameHours % 24;
      final sleeping = farmHour >= 20 || farmHour < 6;
      animal.energy = (animal.energy + hours * (sleeping ? 1.8 : -0.48)).clamp(0, 100).toDouble();
      if (animal.hunger < 20 || animal.hydration < 18 || animal.energy < 12) animal.health = (animal.health - hours * (animal.hydration < 18 ? .12 : .08)).clamp(0, 100).toDouble();
      _produceLivestockGoods(animal, hours);
    }
    lastTick = now;
    return dailyReward;
  }

  static int dailyBonusForStreak(int streak) => 60 + (streak.clamp(1, 10) * 15).toInt();

  static const achievementCatalog = <({String id, String title, String description, int coins})>[
    (id: 'first_harvest', title: 'First Harvest', description: 'Harvest your first crop.', coins: 40),
    (id: 'five_harvests', title: 'Field Regular', description: 'Harvest 5 crops.', coins: 100),
    (id: 'crop_variety', title: 'Green Fingers', description: 'Harvest 3 different crop varieties.', coins: 120),
    (id: 'first_produce_sale', title: 'First Market Sale', description: 'Sell harvested produce for the first time.', coins: 40),
    (id: 'first_livestock_sale', title: 'Farm Producer', description: 'Sell your first livestock product.', coins: 60),
    (id: 'livestock_collector', title: 'Barnyard Collection', description: 'Own a chicken, cow, goat and sheep.', coins: 150),
    (id: 'level_three', title: 'Growing Reputation', description: 'Reach farm level 3.', coins: 100),
    (id: 'level_five', title: 'Local Legend', description: 'Reach farm level 5.', coins: 250),
    (id: 'first_upgrade', title: 'Farm Improver', description: 'Purchase your first farm upgrade.', coins: 50),
    (id: 'harvest_25', title: 'Harvest Champion', description: 'Harvest 25 crops.', coins: 300),
    (id: 'harvest_50', title: 'Golden Harvester', description: 'Harvest 50 crops.', coins: 600),
    (id: 'crop_collector', title: 'Crop Collector', description: 'Harvest 8 different crop varieties.', coins: 250),
    (id: 'crop_master', title: 'Master Grower', description: 'Harvest 15 different crop varieties.', coins: 500),
    (id: 'community_supplier_5', title: 'Village Supplier', description: 'Fulfil 5 community board orders.', coins: 180),
    (id: 'community_supplier_20', title: 'Trusted Supplier', description: 'Fulfil 20 community board orders.', coins: 450),
    (id: 'level_ten', title: 'Regional Farmer', description: 'Reach farm level 10.', coins: 500),
    (id: 'level_fifteen', title: 'Agricultural Icon', description: 'Reach farm level 15.', coins: 900),
    (id: 'market_trader_10', title: 'Market Regular', description: 'Complete 10 produce or livestock sales.', coins: 250),
    (id: 'daily_streak_7', title: 'Seven-Day Dedication', description: 'Maintain a 7-day farm reward streak.', coins: 250),
    (id: 'daily_streak_30', title: 'Unstoppable Farmer', description: 'Maintain a 30-day farm reward streak.', coins: 800),
    (id: 'master_builder', title: 'Farm Architect', description: 'Upgrade irrigation, greenhouse and barn to level 3.', coins: 700),
    (id: 'livestock_keeper', title: 'Livestock Guardian', description: 'Raise 10 or more animals.', coins: 300),
  ];

  static String achievementRibbon(String id) {
    if (id.contains('harvest') || id.contains('crop')) return 'Harvest Ribbon';
    if (id.contains('community')) return 'Community Ribbon';
    if (id.contains('level')) return 'Progress Ribbon';
    if (id.contains('daily')) return 'Dedication Ribbon';
    if (id.contains('livestock')) return 'Livestock Ribbon';
    if (id.contains('market')) return 'Trader Ribbon';
    return 'Farmstead Ribbon';
  }

  List<FarmAchievementReward> collectAchievementRewards() {
    final species = animals.map((animal) => animal.type).toSet();
    final upgrades = irrigationLevel + greenhouseLevel + barnLevel;
    bool unlocked(String id) {
      switch (id) {
        case 'first_harvest': return totalHarvests >= 1;
        case 'five_harvests': return totalHarvests >= 5;
        case 'crop_variety': return harvestedCropTypes.length >= 3;
        case 'first_produce_sale': return totalProduceSales >= 1;
        case 'first_livestock_sale': return totalLivestockSales >= 1;
        case 'livestock_collector': return ['Chicken', 'Cow', 'Goat', 'Sheep'].every(species.contains);
        case 'level_three': return level >= 3;
        case 'level_five': return level >= 5;
        case 'first_upgrade': return upgrades >= 1;
        case 'harvest_25': return totalHarvests >= 25;
        case 'harvest_50': return totalHarvests >= 50;
        case 'crop_collector': return harvestedCropTypes.length >= 8;
        case 'crop_master': return harvestedCropTypes.length >= 15;
        case 'community_supplier_5': return totalOrdersDelivered >= 5;
        case 'community_supplier_20': return totalOrdersDelivered >= 20;
        case 'level_ten': return level >= 10;
        case 'level_fifteen': return level >= 15;
        case 'market_trader_10': return totalProduceSales + totalLivestockSales >= 10;
        case 'daily_streak_7': return dailyStreak >= 7;
        case 'daily_streak_30': return dailyStreak >= 30;
        case 'master_builder': return irrigationLevel >= 3 && greenhouseLevel >= 3 && barnLevel >= 3;
        case 'livestock_keeper': return animals.length >= 10;
        default: return false;
      }
    }
    final rewards = <FarmAchievementReward>[];
    for (final achievement in achievementCatalog) {
      if (claimedAchievements.contains(achievement.id) || !unlocked(achievement.id)) continue;
      claimedAchievements.add(achievement.id);
      coins += achievement.coins;
      final reward = FarmAchievementReward(id: achievement.id, title: achievement.title, coins: achievement.coins);
      rewards.add(reward);
      log('Achievement unlocked: ${achievement.title}. +${achievement.coins} bonus coins.');
    }
    return rewards;
  }

  bool isAchievementUnlocked(String id) => claimedAchievements.contains(id);

  void _runScheduledCare(int hour) {
    var fed = 0;
    var watered = 0;
    for (final animal in animals) {
      final feedAmount = animal.type == 'Cow' ? 1.1 : animal.type == 'Chicken' ? .07 : .28;
      if (animal.hunger < 90 && feedKg >= feedAmount) { feedKg -= feedAmount; animal.hunger = (animal.hunger + feedAmount * 2.4).clamp(0, 100).toDouble(); fed++; }
      final waterAmount = animal.type == 'Cow' ? 1.4 : animal.type == 'Chicken' ? .08 : .3;
      if (animal.hydration < 90 && waterLitres >= waterAmount) { waterLitres -= waterAmount; final gain = waterAmount * (animal.type == 'Chicken' ? 400 : animal.type == 'Cow' ? 22 : 70); animal.hydration = (animal.hydration + gain).clamp(0, 100).toDouble(); watered++; }
    }
    log('Scheduled ${hour.toString().padLeft(2, '0')}:00 care: $fed animals fed and $watered given fresh water.');
  }

  int get farmHour => gameHours.floor() % 24;
  int get farmDay => (gameHours / 24).floor() + 1;

  void water(FarmCrop crop, double litres) {
    if (litres > waterLitres) throw Exception('Not enough water in the tank.');
    waterLitres -= litres;
    crop.moisture = (crop.moisture + litres / (35 - irrigationLevel * 5)).clamp(0, 100).toDouble();
    awardExperience(5, 'Watered ${crop.field}');
  }
  void feed(String type, double kg) {
    if (kg > feedKg) throw Exception('Not enough feed in storage.');
    feedKg -= kg;
    for (final a in animals.where((a) => a.type == type)) { a.hunger = (a.hunger + kg * 2).clamp(0, 100).toDouble(); a.health = (a.health + .5).clamp(0, 100).toDouble(); }
    awardExperience(3, 'Fed ${type.toLowerCase()} herd');
  }
  void feedAnimal(FarmAnimal animal, double kg) {
    if (kg <= 0) throw Exception('Feed amount must be greater than zero.');
    if (kg > feedKg) throw Exception('Not enough feed in storage.');
    if (!animals.contains(animal)) throw Exception('This animal is no longer on your farm.');
    feedKg -= kg;
    animal.hunger = (animal.hunger + kg * 2).clamp(0, 100).toDouble();
    animal.health = (animal.health + 1.5).clamp(0, 100).toDouble();
    awardExperience(3, 'Fed ${animal.name}');
  }

  void waterAnimal(FarmAnimal animal, double litres) {
    if (litres <= 0) throw Exception('Water amount must be greater than zero.');
    if (!animals.contains(animal)) throw Exception('This animal is no longer on your farm.');
    if (litres > waterLitres) throw Exception('Not enough water in the tank.');
    waterLitres -= litres;
    final gain = litres * (animal.type == 'Chicken' ? 400 : animal.type == 'Cow' ? 22 : 70);
    animal.hydration = (animal.hydration + gain).clamp(0, 100).toDouble();
    awardExperience(3, 'Watered ${animal.name}');
  }

  void waterHerd(String type, double litresPerAnimal) {
    if (litresPerAnimal <= 0) throw Exception('Water amount must be greater than zero.');
    final herd = animals.where((animal) => animal.type == type).toList();
    if (herd.isEmpty) throw Exception('No $type animals are on your farm.');
    final total = litresPerAnimal * herd.length;
    if (total > waterLitres) throw Exception('Not enough water in the tank for this herd.');
    waterLitres -= total;
    for (final animal in herd) {
      final gain = litresPerAnimal * (type == 'Chicken' ? 400 : type == 'Cow' ? 22 : 70);
      animal.hydration = (animal.hydration + gain).clamp(0, 100).toDouble();
    }
    awardExperience(3, 'Watered $type herd');
  }

  static const seedPrices = {'Lettuce': 20, 'Carrots': 24, 'Potatoes': 28, 'Tomatoes': 35, 'Corn': 30, 'Wheat': 22, 'Radishes': 18, 'Spinach': 22, 'Spring Onions': 20, 'Green Beans': 26, 'Cucumbers': 30, 'Peas': 25, 'Beetroot': 38, 'Bell Peppers': 44, 'Broccoli': 48, 'Cauliflower': 52, 'Eggplant': 56, 'Garlic': 60, 'Sweet Potatoes': 66, 'Pumpkins': 72, 'Strawberries': 82, 'Blueberries': 95, 'Sunflowers': 105, 'Watermelons': 120};
  static const cropGrowDays = {'Lettuce': 8, 'Carrots': 12, 'Potatoes': 14, 'Tomatoes': 14, 'Corn': 16, 'Wheat': 20, 'Radishes': 5, 'Spinach': 6, 'Spring Onions': 7, 'Green Beans': 8, 'Cucumbers': 9, 'Peas': 9, 'Beetroot': 16, 'Bell Peppers': 18, 'Broccoli': 19, 'Cauliflower': 20, 'Eggplant': 21, 'Garlic': 22, 'Sweet Potatoes': 23, 'Pumpkins': 25, 'Strawberries': 26, 'Blueberries': 28, 'Sunflowers': 30, 'Watermelons': 32};
  static const cropUnlockLevels = {'Beetroot': 4, 'Bell Peppers': 5, 'Broccoli': 6, 'Cauliflower': 7, 'Eggplant': 8, 'Garlic': 9, 'Sweet Potatoes': 10, 'Pumpkins': 11, 'Strawberries': 12, 'Blueberries': 13, 'Sunflowers': 14, 'Watermelons': 15};
  static int cropRequiredLevel(String crop) => cropUnlockLevels[crop] ?? 1;
  bool isCropUnlocked(String crop) => level >= cropRequiredLevel(crop);
  static const animalPrices = {'Chicken': 45, 'Sheep': 120, 'Goat': 135, 'Cow': 180};
  // Approximate output per healthy animal per 24 in-game hours.
  static const livestockProductRates = {'Chicken': {'Eggs': .8}, 'Cow': {'Cow Milk': 7.0}, 'Goat': {'Goat Milk': 2.5}, 'Sheep': {'Wool': .25}};
  static const livestockProductPrices = {'Eggs': 2, 'Cow Milk': 3, 'Goat Milk': 5, 'Wool': 16, 'Manure': 2};

  double _livestockCareFactor(FarmAnimal animal) {
    if (animal.health < 30 || animal.hunger < 20 || animal.hydration < 20) return 0;
    final healthFactor = (animal.health / 100).clamp(.35, 1.0).toDouble();
    final hungerFactor = animal.hunger < 40 ? .5 : animal.hunger < 65 ? .8 : 1.0;
    final hydrationFactor = animal.hydration < 40 ? .5 : animal.hydration < 65 ? .8 : 1.0;
    final energyFactor = animal.energy < 20 ? .75 : 1.0;
    return healthFactor * hungerFactor * hydrationFactor * energyFactor;
  }

  double livestockProductionRatePerFarmHour(String product) {
    var rate = 0.0;
    for (final animal in animals) {
      final dailyRate = livestockProductRates[animal.type]?[product] ?? 0;
      rate += dailyRate / 24 * _livestockCareFactor(animal);
    }
    return rate;
  }

  double livestockDailyRevenueEstimate() {
    var revenue = 0.0;
    for (final product in livestockProductPrices.keys) {
      revenue += livestockProductionRatePerFarmHour(product) * 24 * livestockProductPrices[product]!;
    }
    return revenue;
  }

  double livestockProductProgress(String product) =>
      ((livestockInventory[product] ?? 0) % 1).clamp(0.0, 1.0).toDouble();

  double livestockHoursToNextUnit(String product) {
    final rate = livestockProductionRatePerFarmHour(product);
    if (rate <= 0) return double.infinity;
    return (1 - livestockProductProgress(product)) / rate;
  }

  void _produceLivestockGoods(FarmAnimal animal, double hours) {
    final products = livestockProductRates[animal.type];
    if (products == null || hours <= 0) return;
    final careFactor = _livestockCareFactor(animal);
    if (careFactor <= 0) return;
    for (final entry in products.entries) {
      livestockInventory[entry.key] = (livestockInventory[entry.key] ?? 0) + entry.value * hours / 24 * careFactor;
    }
  }

  FarmOrder deliverOrder(String orderId) {
    refreshDailyOrders();
    final order = orders.firstWhere((candidate) => candidate.id == orderId, orElse: () => throw Exception('This order is no longer available.'));
    if (order.delivered) throw Exception('This order has already been delivered.');
    final stock = order.livestock ? livestockInventory : inventory;
    final available = stock[order.product] ?? 0;
    if (available + 1e-9 < order.quantity) {
      throw Exception('Not enough ${order.product}. Need ${order.quantity.toStringAsFixed(order.quantity < 1 ? 2 : 1)}; you have ${available.toStringAsFixed(1)}.');
    }
    stock[order.product] = (available - order.quantity).clamp(0, double.infinity).toDouble();
    if (stock[order.product]! < .001) stock.remove(order.product);
    order.delivered = true;
    totalOrdersDelivered++;
    coins += order.rewardCoins;
    awardExperience(order.rewardXp, 'Fulfilled ${order.product} community order');
    log('Community order completed: ${order.product} · +${order.rewardCoins} coins.');
    if (orders.every((candidate) => candidate.delivered)) {
      orderBoardCycle++;
      orders = _generateFarmOrders(orderBoardDate, orderBoardCycle, level: level);
      log('A new set of community orders has arrived.');
    }
    return order;
  }

  int sellLivestockProduct(String product, double quantity) {
    final available = livestockInventory[product] ?? 0;
    final price = livestockProductPrices[product];
    if (price == null) throw Exception('This livestock product is not accepted at the market.');
    if (quantity <= 0 || quantity > available + 1e-9) throw Exception('Invalid quantity. Available: ${available.toStringAsFixed(2)}.');
    final earned = (quantity * price).round();
    if (earned <= 0) throw Exception('Collect a little more $product before selling.');
    livestockInventory[product] = (available - quantity).clamp(0, double.infinity).toDouble();
    if (livestockInventory[product]! < .001) livestockInventory.remove(product);
    coins += earned;
    totalLivestockSales++;
    awardExperience(5, 'Sold $product at the market');
    log('Sold ${quantity.toStringAsFixed(2)} $product at market for $earned coins.');
    return earned;
  }

  void buySeedPack(String crop, {int packs = 1}) {
    final requiredLevel = cropRequiredLevel(crop);
    if (level < requiredLevel) throw Exception('$crop seeds unlock at farm level $requiredLevel. Reach that level to buy them.');
    final price = seedPrices[crop];
    if (price == null || packs < 1) throw Exception('Invalid seed pack.');
    final cost = price * packs;
    if (coins < cost) throw Exception('Not enough coins. Need $cost coins.');
    coins -= cost;
    seeds[crop] = (seeds[crop] ?? 0) + packs * 5;
    log('Bought ${packs * 5} $crop seeds for $cost coins.');
  }

  void buyAnimal(String type) {
    final price = animalPrices[type];
    if (price == null) throw Exception('This animal is not available at the market.');
    if (coins < price) throw Exception('Not enough coins. Need $price coins.');
    coins -= price;
    addAnimal(type);
    log('Purchased a $type for $price coins.');
  }

  void buyFeed({double kilograms = 50}) {
    if (kilograms <= 0) throw Exception('Invalid feed quantity.');
    if (feedKg + kilograms > feedStorageCapacity) throw Exception('Silo capacity is ${feedStorageCapacity.round()} kg. Upgrade the Grain Silo to store more feed.');
    final cost = (kilograms * 1.4).round();
    if (coins < cost) throw Exception('Not enough coins. Need $cost coins.');
    coins -= cost; feedKg += kilograms;
    log('Bought ${kilograms.round()} kg of feed for $cost coins.');
  }

  void buyWater({double litres = 1000}) {
    if (litres <= 0) throw Exception('Invalid water quantity.');
    final actual = litres.clamp(0, 10000 - waterLitres).toDouble();
    if (actual <= 0) throw Exception('Water tank is already full.');
    final cost = (actual / 1000 * 35).ceil();
    if (coins < cost) throw Exception('Not enough coins. Need $cost coins.');
    coins -= cost; waterLitres += actual;
    log('Bought ${actual.round()} L of water for $cost coins.');
  }

  int upgradeCost(String upgrade) {
    final level = switch (upgrade) {
      'Irrigation' => irrigationLevel, 'Greenhouse' => greenhouseLevel, 'Barn' => barnLevel,
      'Tractor Shed' => tractorLevel, 'Solar Pump' => solarPumpLevel, 'Grain Silo' => siloLevel,
      'Field Expansion' => fieldExpansionLevel, _ => -1,
    };
    if (level < 0) throw Exception('Unknown farm upgrade.');
    const base = {'Irrigation': 250, 'Greenhouse': 250, 'Barn': 250, 'Tractor Shed': 2400, 'Solar Pump': 2100, 'Grain Silo': 1800, 'Field Expansion': 3200};
    const step = {'Irrigation': 250, 'Greenhouse': 250, 'Barn': 250, 'Tractor Shed': 3600, 'Solar Pump': 3000, 'Grain Silo': 2600, 'Field Expansion': 4800};
    return base[upgrade]! + level * step[upgrade]!;
  }

  void buyUpgrade(String upgrade) {
    final level = switch (upgrade) {
      'Irrigation' => irrigationLevel, 'Greenhouse' => greenhouseLevel, 'Barn' => barnLevel,
      'Tractor Shed' => tractorLevel, 'Solar Pump' => solarPumpLevel, 'Grain Silo' => siloLevel,
      'Field Expansion' => fieldExpansionLevel, _ => -1,
    };
    if (level < 0) throw Exception('Unknown farm upgrade.');
    if (level >= 3) throw Exception('$upgrade is already at maximum level.');
    final cost = upgradeCost(upgrade);
    if (coins < cost) throw Exception('Not enough coins. Need $cost coins.');
    coins -= cost;
    if (upgrade == 'Irrigation') irrigationLevel++;
    if (upgrade == 'Greenhouse') greenhouseLevel++;
    if (upgrade == 'Barn') barnLevel++;
    if (upgrade == 'Tractor Shed') tractorLevel++;
    if (upgrade == 'Solar Pump') solarPumpLevel++;
    if (upgrade == 'Grain Silo') siloLevel++;
    if (upgrade == 'Field Expansion') fieldExpansionLevel++;
    log('Upgraded $upgrade to level ${level + 1} for $cost coins.');
  }

  void addAnimal(String type) {
    final count = animals.where((a) => a.type == type).length + 1;
    animals.add(FarmAnimal(name: '${type} $count', type: type, breed: 'Farm-raised'));
    log('Added a new $type to your livestock.');
  }
  void addCrop(String name, {String? field}) {
    final requiredLevel = cropRequiredLevel(name);
    if (level < requiredLevel) throw Exception('$name unlocks at farm level $requiredLevel. Keep earning XP to unlock it.');
    if ((seeds[name] ?? 0) <= 0) throw Exception('No $name seeds available. Buy a seed pack at the market.');
    if (crops.length >= cropFieldCapacity) throw Exception('All ${cropFieldCapacity} crop plots are occupied. Purchase a Field Expansion to unlock more plots.');
    const fields = ['West Field', 'South Field', 'Orchard', 'North Ridge', 'River Meadow', 'East Terrace', 'Golden Acre', 'Hilltop Plot', 'Lower Pasture', 'Sunrise Field', 'Willow Plot', 'Cedar Field', 'Meadow Plot', 'Creekside'];
    final targetField = field ?? fields[crops.length % fields.length];
    if (field != null && crops.any((crop) => crop.field == targetField)) {
      throw Exception('$targetField already has a growing crop. Harvest it before replanting.');
    }
    seeds[name] = seeds[name]! - 1;
    final days = cropGrowDays[name] ?? 14;
    crops.add(FarmCrop(name: name, field: targetField, progress: 0, moisture: 65, daysToGrow: days));
    awardExperience(10, 'Planted $name in $targetField');
  }
  FarmHarvestReward harvest(FarmCrop crop) {
    if (crop.progress < 100) throw Exception('This crop is not ready to harvest yet.');
    if (!crops.contains(crop)) throw Exception('This crop is no longer in your fields.');
    final name = crop.name.toLowerCase();
    final baseYield = name.contains('tomato') ? 24.0 : name.contains('corn') || name.contains('maize') ? 32.0 : name.contains('wheat') ? 28.0 : name.contains('potato') ? 30.0 : name.contains('lettuce') ? 16.0 : name.contains('radish') ? 18.0 : name.contains('spinach') ? 14.0 : name.contains('spring onion') ? 12.0 : name.contains('green bean') ? 20.0 : name.contains('cucumber') ? 26.0 : name.contains('pea') ? 18.0 : name.contains('beetroot') ? 27.0 : name.contains('bell pepper') ? 22.0 : name.contains('broccoli') ? 24.0 : name.contains('cauliflower') ? 28.0 : name.contains('eggplant') ? 25.0 : name.contains('garlic') ? 18.0 : name.contains('sweet potato') ? 34.0 : name.contains('pumpkin') ? 42.0 : name.contains('strawberry') ? 20.0 : name.contains('blueberry') ? 18.0 : name.contains('sunflower') ? 16.0 : name.contains('watermelon') ? 48.0 : 20.0;
    final condition = (.75 + crop.moisture.clamp(0, 100) / 400).clamp(.75, 1.0);
    final quantity = (baseYield * condition * (crop.progress / 100)).toDouble();
    const rewardXp = 50;
    inventory[crop.name] = (inventory[crop.name] ?? 0) + quantity;
    totalHarvests++;
    if (!harvestedCropTypes.contains(crop.name)) harvestedCropTypes.add(crop.name);
    awardExperience(rewardXp, 'Harvested ${crop.name} · ${quantity.toStringAsFixed(1)} kg');
    crops.remove(crop);
    log('Produce added to inventory from ${crop.field}.');
    return FarmHarvestReward(crop: crop.name, quantityKg: quantity, xp: rewardXp);
  }

  int sellProduce(String crop, double quantityKg) {
    final available = inventory[crop] ?? 0;
    if (quantityKg <= 0 || quantityKg > available) throw Exception('Invalid quantity. Available: ${available.toStringAsFixed(1)} kg.');
    final name = crop.toLowerCase();
    final unitPrice = name.contains('tomato') ? 8 : name.contains('corn') ? 5 : name.contains('wheat') ? 4 : name.contains('potato') ? 5 : name.contains('radish') ? 7 : name.contains('spinach') ? 7 : name.contains('spring onion') ? 8 : name.contains('green bean') ? 7 : name.contains('cucumber') ? 6 : name.contains('pea') ? 7 : name.contains('beetroot') ? 8 : name.contains('bell pepper') ? 10 : name.contains('broccoli') ? 9 : name.contains('cauliflower') ? 9 : name.contains('eggplant') ? 10 : name.contains('garlic') ? 11 : name.contains('sweet potato') ? 8 : name.contains('pumpkin') ? 7 : name.contains('strawberry') ? 14 : name.contains('blueberry') ? 16 : name.contains('sunflower') ? 12 : name.contains('watermelon') ? 9 : 6;
    final earned = (quantityKg * unitPrice).round();
    inventory[crop] = (available - quantityKg).clamp(0, double.infinity).toDouble();
    if (inventory[crop]! < .01) inventory.remove(crop);
    coins += earned;
    totalProduceSales++;
    awardExperience(5, 'Sold $crop at the market');
    return earned;
  }

  void awardExperience(int amount, String reason) { if (amount <= 0) return; experience += amount; log('$reason · +$amount XP'); }

  void log(String entry) { activity.insert(0, '${DateTime.now().toUtc().toIso8601String()}|$entry'); if (activity.length > 80) activity.removeLast(); }

  Map<String, dynamic> toJson() => {'farmName': farmName, 'gameHours': gameHours, 'waterLitres': waterLitres, 'feedKg': feedKg, 'autoCareEnabled': autoCareEnabled, 'coins': coins, 'experience': experience, 'inventory': inventory, 'livestockInventory': livestockInventory, 'seeds': seeds, 'dailyStreak': dailyStreak, 'lastRewardedFarmDay': lastRewardedFarmDay, 'totalDailyBonusCoins': totalDailyBonusCoins, 'totalHarvests': totalHarvests, 'totalProduceSales': totalProduceSales, 'totalLivestockSales': totalLivestockSales, 'harvestedCropTypes': harvestedCropTypes, 'claimedAchievements': claimedAchievements, 'orders': orders.map((order) => order.toJson()).toList(), 'orderBoardCycle': orderBoardCycle, 'orderBoardDate': orderBoardDate, 'totalOrdersDelivered': totalOrdersDelivered, 'irrigationLevel': irrigationLevel, 'greenhouseLevel': greenhouseLevel, 'barnLevel': barnLevel, 'tractorLevel': tractorLevel, 'solarPumpLevel': solarPumpLevel, 'siloLevel': siloLevel, 'fieldExpansionLevel': fieldExpansionLevel, 'challengeWeekKey': challengeWeekKey, 'weeklyHarvestStart': weeklyHarvestStart, 'weeklyOrdersStart': weeklyOrdersStart, 'weeklySalesStart': weeklySalesStart, 'claimedWeeklyChallenges': claimedWeeklyChallenges, 'lastTick': lastTick?.toIso8601String(), 'lastManualBackupAt': lastManualBackupAt?.toIso8601String(), 'crops': crops.map((e) => e.toJson()).toList(), 'animals': animals.map((e) => {...e.toJson(), 'routineState': e.routineState(farmHour.toDouble())}).toList(), 'activity': activity};
  factory FarmSimulation.fromJson(Map<String, dynamic> j) => FarmSimulation(farmName: j['farmName'] as String?, gameHours: (j['gameHours'] as num?)?.toDouble() ?? 0, waterLitres: (j['waterLitres'] as num?)?.toDouble() ?? 8200, feedKg: (j['feedKg'] as num?)?.toDouble() ?? 320, autoCareEnabled: j['autoCareEnabled'] as bool? ?? true, coins: (j['coins'] as num?)?.toInt() ?? 250, experience: (j['experience'] as num?)?.toInt() ?? 0, inventory: (j['inventory'] as Map?)?.map((k,v) => MapEntry(k.toString(), (v as num).toDouble())) ?? {}, livestockInventory: (j['livestockInventory'] as Map?)?.map((k,v) => MapEntry(k.toString(), (v as num).toDouble())) ?? {}, dailyStreak: (j['dailyStreak'] as num?)?.toInt() ?? 0, lastRewardedFarmDay: (j['lastRewardedFarmDay'] as num?)?.toInt() ?? 0, totalDailyBonusCoins: (j['totalDailyBonusCoins'] as num?)?.toInt() ?? 0, totalHarvests: (j['totalHarvests'] as num?)?.toInt() ?? 0, totalProduceSales: (j['totalProduceSales'] as num?)?.toInt() ?? 0, totalLivestockSales: (j['totalLivestockSales'] as num?)?.toInt() ?? 0, harvestedCropTypes: List<String>.from(j['harvestedCropTypes'] ?? []), claimedAchievements: List<String>.from(j['claimedAchievements'] ?? []), orders: (j['orders'] as List?)?.map((e) => FarmOrder.fromJson(Map<String, dynamic>.from(e))).toList(), orderBoardCycle: (j['orderBoardCycle'] as num?)?.toInt() ?? 0, orderBoardDate: j['orderBoardDate'] as String? ?? '1970-01-01', totalOrdersDelivered: (j['totalOrdersDelivered'] as num?)?.toInt() ?? 0, seeds: (j['seeds'] as Map?)?.map((k,v) => MapEntry(k.toString(), (v as num).toInt())) ?? {'Lettuce': 2, 'Carrots': 2, 'Potatoes': 2, 'Tomatoes': 2, 'Corn': 2, 'Wheat': 2}, irrigationLevel: (j['irrigationLevel'] as num?)?.toInt() ?? 0, greenhouseLevel: (j['greenhouseLevel'] as num?)?.toInt() ?? 0, barnLevel: (j['barnLevel'] as num?)?.toInt() ?? 0, tractorLevel: (j['tractorLevel'] as num?)?.toInt() ?? 0, solarPumpLevel: (j['solarPumpLevel'] as num?)?.toInt() ?? 0, siloLevel: (j['siloLevel'] as num?)?.toInt() ?? 0, fieldExpansionLevel: (j['fieldExpansionLevel'] as num?)?.toInt() ?? 0, challengeWeekKey: j['challengeWeekKey'] as String?, weeklyHarvestStart: (j['weeklyHarvestStart'] as num?)?.toInt() ?? 0, weeklyOrdersStart: (j['weeklyOrdersStart'] as num?)?.toInt() ?? 0, weeklySalesStart: (j['weeklySalesStart'] as num?)?.toInt() ?? 0, claimedWeeklyChallenges: List<String>.from(j['claimedWeeklyChallenges'] ?? []), lastTick: j['lastTick'] == null ? null : DateTime.parse(j['lastTick']), lastManualBackupAt: j['lastManualBackupAt'] == null ? null : DateTime.tryParse(j['lastManualBackupAt'].toString()), crops: (j['crops'] as List).map((e) => FarmCrop.fromJson(Map<String, dynamic>.from(e))).toList(), animals: _animalsFromSave(j), activity: List<String>.from(j['activity'] ?? []));
}

List<FarmAnimal> _animalsFromSave(Map<String, dynamic> json) {
  // Remove unsupported species from legacy saves and imported backups.
  return (json['animals'] as List)
      .map((entry) => FarmAnimal.fromJson(Map<String, dynamic>.from(entry)))
      .where((a) => const {'Cow','Chicken','Sheep','Goat'}.contains(a.type))
      .toList();
}

class FarmSimulationStore {
  static const _key = 'green_valley_farm_save_v1';
  static const _backupKey = 'green_valley_farm_save_backup_v1';
  static const _previousKey = 'green_valley_farm_save_previous_v1';
  Future<void> _writeQueue = Future<void>.value();
  bool recoveredBackup = false;

  FarmSimulation? _decodeSave(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['crops'] is! List || decoded['animals'] is! List ||
          decoded['farmName'] is! String || decoded['coins'] is! num) return null;
      final farm = FarmSimulation.fromJson(decoded);
      if (farm.farmName.trim().isEmpty || farm.coins < 0) return null;
      return farm;
    } catch (_) {
      return null;
    }
  }

  Future<FarmSimulation> load() async {
    final prefs = await SharedPreferences.getInstance();
    final primaryRaw = prefs.getString(_key);
    final primary = _decodeSave(primaryRaw);
    if (primary != null) return primary;

    // Recover the latest valid snapshot if the primary save is damaged.
    for (final backupKey in [_backupKey, _previousKey]) {
      final backup = _decodeSave(prefs.getString(backupKey));
      if (backup != null) {
        recoveredBackup = true;
        await prefs.setString(_key, jsonEncode(backup.toJson()));
        return backup;
      }
    }

    // Never silently replace an unreadable existing save with a new farm.
    if (primaryRaw != null) {
      throw StateError('Your saved farm could not be read. The original save has been preserved; no new farm was created.');
    }
    return FarmSimulation();
  }

  Future<void> save(FarmSimulation farm) {
    final snapshot = jsonEncode(farm.toJson());
    _writeQueue = _writeQueue.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getString(_key);
      if (_decodeSave(current) != null) {
        final olderBackup = prefs.getString(_backupKey);
        if (_decodeSave(olderBackup) != null) {
          await prefs.setString(_previousKey, olderBackup!);
        }
        await prefs.setString(_backupKey, current!);
      }
      await prefs.setString(_key, snapshot);
      if (_decodeSave(prefs.getString(_key)) == null) {
        throw StateError('Farm save verification failed. The previous backup was retained.');
      }
      await prefs.setString(_lastSavedKey, DateTime.now().toUtc().toIso8601String());
    });
    return _writeQueue;
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_backupKey);
    await prefs.remove(_previousKey);
    await prefs.remove(_lastExportKey);
    await prefs.remove(_lastSavedKey);
  }

  static const _lastSavedKey = 'green_valley_farm_last_saved_v1';
  Future<DateTime?> lastSavedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastSavedKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  static const _lastExportKey = 'green_valley_farm_last_export_v1';
  Future<DateTime?> lastExportedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastExportKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<DateTime> recordExport() async {
    final prefs = await SharedPreferences.getInstance();
    final exportedAt = DateTime.now().toUtc();
    final value = exportedAt.toIso8601String();
    final saved = await prefs.setString(_lastExportKey, value);
    if (!saved || prefs.getString(_lastExportKey) != value) {
      throw StateError('The backup file was exported, but its export date could not be saved on this device.');
    }
    return exportedAt;
  }

  Map<String, dynamic> createBackup(FarmSimulation farm) => {
    'format': 'green_valley_farm_backup',
    'version': 1,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'farm': farm.toJson(),
  };

  FarmSimulation decodeBackup(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'green_valley_farm_backup' ||
        decoded['version'] != 1 ||
        decoded['farm'] is! Map<String, dynamic>) {
      throw const FormatException('This is not a supported Farm Weather backup file.');
    }
    final restored = _decodeSave(jsonEncode(decoded['farm']));
    if (restored == null) {
      throw const FormatException('The backup is incomplete or damaged. Your current farm has not been changed.');
    }
    return restored;
  }

  Future<void> importBackup(FarmSimulation restored, FarmSimulation current) async {
    final prefs = await SharedPreferences.getInstance();
    final currentSnapshot = jsonEncode(current.toJson());
    final restoredSnapshot = jsonEncode(restored.toJson());
    // Keep the current farm as the recovery copy before replacing it.
    await prefs.setString(_backupKey, currentSnapshot);
    await prefs.setString(_previousKey, currentSnapshot);
    await prefs.setString(_key, restoredSnapshot);
    if (_decodeSave(prefs.getString(_key)) == null) {
      await prefs.setString(_key, currentSnapshot);
      throw StateError('Import verification failed. Your original farm has been restored.');
    }
  }
}
