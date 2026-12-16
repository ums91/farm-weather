import 'dart:math' as math;
import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/farm_weather.dart';
import '../services/weather_service.dart';
import '../services/farm_simulation.dart';
import '../widgets/pixel_farm_map.dart';
import '../widgets/farm_3d_view_web.dart';
import '../widgets/weather_farm_animation.dart';
import '../widgets/farm_ui.dart';
import '../widgets/zone_scene_view.dart';
import '../widgets/reward_burst.dart';
import '../widgets/farm_guide.dart';
import '../widgets/analytics_view.dart';
import '../services/farm_fx.dart';
import '../services/farm_history.dart';

const forest = Color(0xFF174D35), green = Color(0xFF267247), ink = Color(0xFF26382E), muted = Color(0xFF879087), paper = Color(0xFFF5F1E8), card = Color(0xFFFFFEFA);

DateTime _istNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String _greeting() { final h = _istNow().hour; return h < 12 ? 'Good morning ☀️' : h < 17 ? 'Good afternoon 🌤️' : h < 20 ? 'Good evening 🌇' : 'Good night 🌙'; }
String _istDate() => DateFormat('EEEE, d MMMM yyyy').format(_istNow());

class _ScenePreset {
  const _ScenePreset(this.code, this.wind, this.rainbow, this.headline);
  final int code;
  final double wind;
  final bool rainbow;
  final String headline;
}

const _scenePresets = <String, _ScenePreset>{
  'sun': _ScenePreset(0, .1, false, 'Sunny and bright'),
  'cloud': _ScenePreset(3, .15, false, 'Cloud cover building'),
  'wind': _ScenePreset(3, .9, false, 'Wind picking up'),
  'rain': _ScenePreset(61, .35, false, 'Rain shower'),
  'storm': _ScenePreset(95, .7, false, 'Storm rolling in'),
  'clear': _ScenePreset(1, .2, true, 'Clearing up'),
};

const _sceneOptions = <SceneOption>[
  SceneOption('sun', Icons.wb_sunny_rounded, 'Sunny'),
  SceneOption('cloud', Icons.cloud_rounded, 'Cloudy'),
  SceneOption('wind', Icons.air_rounded, 'Windy'),
  SceneOption('rain', Icons.umbrella_rounded, 'Rain'),
  SceneOption('storm', Icons.thunderstorm_rounded, 'Storm'),
  SceneOption('clear', Icons.wb_twilight_rounded, 'Clearing'),
];

class FarmAppScreen extends StatefulWidget {
  const FarmAppScreen({super.key});
  @override
  State<FarmAppScreen> createState() => _FarmAppScreenState();
}

class _FarmAppScreenState extends State<FarmAppScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int tab = 0;
  String selectedZone = 'Overview';
  String livestockFilter = 'All';
  String cropFilter = 'All';
  String? scenePreview;
  int _stagger = 0;
  int _feedPulse = 0;
  int _lastCoins = -1;
  int _lastLevel = -1;
  FarmHistory history = FarmHistory();
  final store = FarmSimulationStore();
  final weatherService = WeatherService();
  FarmSimulation? farm;
  String? farmLoadError;
  FarmWeather? weather;
  bool loading = true, weatherLoading = true;
  Timer? ticker;
  bool _weatherRequestInFlight = false;
  late final AnimationController ambient;
  String weatherMessage = 'Fetching live farm weather…';
  String selectedCity = 'Srinagar';
  String selectedCountry = 'India';
  String? wateringField;
  final GlobalKey _areaViewKey = GlobalKey();
  String? feedingAnimalName;
  String? quickNotice;
  Timer? quickNoticeTimer;
  DateTime? lastBackupAt;
  DateTime? lastSavedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ambient = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
    _initialize();
    _restoreWeatherCity();
    FarmFx.init();
    FarmHistory.load().then((loaded) {
      if (mounted) setState(() => history = loaded);
    });
    Future<void>.delayed(const Duration(milliseconds: 1600), _maybeShowGuide);
    ticker = Timer.periodic(const Duration(seconds: 15), (_) => _advance());
  }

  Future<void> _initialize() async {
    FarmSimulation saved;
    try {
      saved = await store.load();
    } catch (error) {
      // Do not create a replacement farm over an unreadable existing save.
      if (!mounted) return;
      setState(() {
        farmLoadError = error.toString().replaceFirst('Bad state: ', '');
        loading = false;
      });
      return;
    }
    saved.lastTick ??= DateTime.now().toUtc();
    if (!mounted) return;
    setState(() { farm = saved; loading = false; });
    final storedExportDate = await store.lastExportedAt();
    lastBackupAt = saved.lastManualBackupAt ?? storedExportDate;
    if (mounted) setState(() {});
    if (store.recoveredBackup) {
      _toast('Recovered your farm from its automatic backup');
    }
    try {
      await store.save(saved);
      lastSavedAt = await store.lastSavedAt();
      if (mounted) setState(() {});
    } catch (_) {
      // Keep the loaded session playable; the previous backup remains intact.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_weatherRequestInFlight) _loadWeather();
  }

  Future<void> _loadWeather() async {
    if (_weatherRequestInFlight) return;
    _weatherRequestInFlight = true;
    if (mounted) setState(() => weatherLoading = true);
    try {
      final places = await weatherService.searchLocations(selectedCity);
      if (places.isEmpty) throw Exception('No matching city was found.');
      final cityMatches = places.where((p) => p.name.toLowerCase() == selectedCity.toLowerCase()).toList();
      if (cityMatches.isEmpty) throw Exception('No exact match for $selectedCity was found.');
      final countryMatches = cityMatches.where((p) => p.country.toLowerCase() == selectedCountry.toLowerCase()).toList();
      LocationResult place;
      if (selectedCity.toLowerCase() == 'srinagar') {
        final srinagarMatches = countryMatches.where((p) =>
          p.admin1.toLowerCase().contains('jammu') &&
          p.admin1.toLowerCase().contains('kashmir')).toList();
        if (srinagarMatches.isEmpty) {
          throw Exception('Could not verify Srinagar, Jammu and Kashmir, India.');
        }
        place = srinagarMatches.first;
      } else {
        if (countryMatches.isEmpty) throw Exception('Could not verify $selectedCity in $selectedCountry.');
        place = countryMatches.first;
      }
      final result = await weatherService.fetchWeather(place);
      if (!mounted) return;
      setState(() { weather = result; selectedCity = place.name; selectedCountry = place.country; weatherLoading = false; weatherMessage = 'Open-Meteo · ${place.name}, ${place.admin1}, ${place.country} · updated ${DateFormat('h:mm a').format(result.observedAt)}'; });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('farm_weather_city', place.name);
      await prefs.setString('farm_weather_country', place.country);
    } catch (error) {
      if (!mounted) return;
      final detail = error.toString().replaceFirst('Exception: ', '');
      setState(() { weatherLoading = false; weatherMessage = 'Weather refresh failed · ${detail.length > 48 ? '${detail.substring(0, 48)}…' : detail}'; });
    } finally {
      _weatherRequestInFlight = false;
    }
  }

  Future<void> _restoreWeatherCity() async {
    final prefs = await SharedPreferences.getInstance();
    selectedCity = prefs.getString('farm_weather_city') ?? 'Srinagar';
    selectedCountry = prefs.getString('farm_weather_country') ?? 'India';
    if (mounted) await _loadWeather();
  }

  Future<void> _chooseCity() async {
    final controller = TextEditingController(text: selectedCity);
    List<LocationResult> matches = [];
    bool searching = false;
    String? error;
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, refresh) => AlertDialog(
      title: const Text('Choose farm weather location'),
      content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: controller, textInputAction: TextInputAction.search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search any city', border: OutlineInputBorder()), onSubmitted: (_) async { refresh(() { searching = true; error = null; }); try { final found = await weatherService.searchLocations(controller.text.trim()); refresh(() { matches = found; searching = false; if (found.isEmpty) error = 'No cities found. Try another spelling.'; }); } catch (_) { refresh(() { searching = false; error = 'Could not search cities. Check your connection.'; }); } }),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: searching ? null : () async { refresh(() { searching = true; error = null; }); try { final found = await weatherService.searchLocations(controller.text.trim()); refresh(() { matches = found; searching = false; if (found.isEmpty) error = 'No cities found. Try another spelling.'; }); } catch (_) { refresh(() { searching = false; error = 'Could not search cities. Check your connection.'; }); } }, icon: const Icon(Icons.search), label: const Text('Search'))),
        if (searching) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
        if (error != null) Text(error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
        if (matches.isNotEmpty) SizedBox(height: 220, child: ListView.builder(shrinkWrap: true, itemCount: matches.length, itemBuilder: (_, i) { final place = matches[i]; return ListTile(dense: true, leading: const Icon(Icons.location_city, color: green), title: Text(place.name), subtitle: Text(place.country), onTap: () { setState(() { selectedCity = place.name; selectedCountry = place.country; }); Navigator.pop(dialogContext); _loadWeather(); }); })),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
    )));
    controller.dispose();
  }

  Future<void> _exportFarmBackup() async {
    try {
      final backup = store.createBackup(farm!);
      final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(backup)));
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Farm Weather backup',
        fileName: 'farm-weather-backup-$stamp.json',
        bytes: bytes,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (savedPath == null) return;
      final exportedAt = DateTime.now().toUtc();
      farm!.lastManualBackupAt = exportedAt;
      if (mounted) setState(() => lastBackupAt = exportedAt);
      // Keep a separate preference for compatibility, and persist the date inside the farm save too.
      try { await store.recordExport(); } catch (_) {}
      try { await store.save(farm!); } catch (_) {}
      _toast('Farm backup exported successfully');
    } catch (error) {
      _toast('Backup export failed: $error');
    }
  }

  Future<void> _importFarmBackup() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException('Could not read the selected backup file.');
      final restored = store.decodeBackup(utf8.decode(bytes));
      if (!mounted) return;
      final exported = DateTime.tryParse(jsonDecode(utf8.decode(bytes))['exportedAt']?.toString() ?? '');
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore this farm?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('This backup contains:'),
            const SizedBox(height: 10),
            Text(restored.farmName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 6),
            Text('Level ${restored.level} · ${restored.coins} coins'),
            Text('${restored.crops.length} growing fields · ${restored.animals.length} animals'),
            if (exported != null) Text('Backup date: ${DateFormat('d MMM yyyy · h:mm a').format(exported.toLocal())}'),
            const SizedBox(height: 10),
            const Text('Your current farm will first be saved as a recovery backup.', style: TextStyle(color: muted, fontSize: 12.5)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore farm')),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      await store.importBackup(restored, farm!);
      setState(() { farm = restored; tab = 0; _lastCoins = -1; history = FarmHistory(); });
      await FarmHistory.clear();
      _toast('Farm restored from backup · ${restored.farmName}');
    } catch (error) {
      _toast('Import failed: ${error.toString().replaceFirst('FormatException: ', '')}');
    }
  }

  Future<void> _renameFarm() async {
    final controller = TextEditingController(text: farm!.farmName);
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Name your farm'), content: TextField(controller: controller, autofocus: true, maxLength: 32, decoration: const InputDecoration(hintText: 'Enter a farm name')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save'))]));
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => farm!.farmName = name);
    await _save();
  }

  double _heatGrowthFactor() { final t = weather?.temperature ?? 24; return t < 8 ? .45 : t > 36 ? .55 : t > 30 ? .82 : 1.0; }
  double _humidityGrowthFactor() { final h = weather?.humidity ?? 55; return h < 30 ? .78 : h > 85 ? .92 : 1.0; }
  double _moistureGrowthFactor(FarmCrop crop) => crop.moisture < 20 ? .2 : crop.moisture < 35 ? .55 : crop.moisture > 95 ? .85 : 1.0;
  String _growthStatus(FarmCrop crop) {
    if (weather == null) return 'Weather data unavailable — using mild default conditions';
    final factors = [_heatGrowthFactor(), _humidityGrowthFactor(), _moistureGrowthFactor(crop)];
    final lowest = factors.reduce((a, b) => a < b ? a : b);
    if (lowest < .6) return 'Growth slowed by ${factors.indexOf(lowest) == 0 ? 'temperature' : factors.indexOf(lowest) == 1 ? 'humidity' : 'low soil moisture'}';
    if (lowest < .9) return 'Growth slightly reduced by current conditions';
    if (weather!.rainfallMm >= 0.2) return 'Rain is replenishing soil moisture';
    return 'Conditions are favourable for growth';
  }

  Widget _growthImpact(FarmCrop crop) {
    final heat = _heatGrowthFactor(), humidity = _humidityGrowthFactor(), moisture = _moistureGrowthFactor(crop);
    final total = heat * humidity * moisture;
    Widget factor(String label, double value) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: muted, fontSize: 10.5)), const SizedBox(height: 3), Text('${(value * 100).round()}%', style: TextStyle(color: value < .6 ? const Color(0xFFB45D45) : value < .9 ? const Color(0xFFB17A36) : green, fontSize: 12.5, fontWeight: FontWeight.w900))]));
    return Container(width: double.infinity, padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: const Color(0xFFF0F4EA), borderRadius: BorderRadius.circular(13)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Icon(Icons.insights, color: green, size: 15), const SizedBox(width: 6), const Expanded(child: Text('What is affecting growth now?', style: TextStyle(color: forest, fontSize: 11.5, fontWeight: FontWeight.w900))), Text('${(total * 100).round()}% rate', style: const TextStyle(color: forest, fontSize: 11.5, fontWeight: FontWeight.w900))]), const SizedBox(height: 8), Row(children: [factor('Temperature', heat), factor('Humidity', humidity), factor('Soil moisture', moisture)]), const SizedBox(height: 6), Text(_growthStatus(crop), style: const TextStyle(color: ink, fontSize: 11, height: 1.35)), if (weather != null) Text('${weather!.temperature.toStringAsFixed(1)}°C · ${weather!.humidity}% humidity · ${weather!.rainfallMm >= 0.2 ? '${weather!.rainfallMm.toStringAsFixed(1)} mm rain recorded' : 'No measurable current rain'}', style: const TextStyle(color: muted, fontSize: 10.5))]));
  }


  double _dailyHeatFactor(double temperature) => temperature < 8 ? .45 : temperature > 36 ? .55 : temperature > 30 ? .82 : 1.0;
  double _dailyHumidityFactor() { final h = weather?.humidity ?? 55; return h < 30 ? .78 : h > 85 ? .92 : 1.0; }

  double _weatherForecastFactor(FarmCrop crop) {
    if (weather == null || weather!.daily.isEmpty) return _heatGrowthFactor() * _humidityGrowthFactor() * _moistureGrowthFactor(crop);
    final days = weather!.daily.take(7).toList();
    var projectedMoisture = crop.moisture;
    var sum = 0.0;
    for (final day in days) {
      final averageTemperature = (day.max + day.min) / 2;
      projectedMoisture = (projectedMoisture + day.rainChance / 100 * 9 - (averageTemperature > 28 ? .22 : .12)).clamp(0.0, 100.0);
      final waterFactor = projectedMoisture < 20 ? .2 : projectedMoisture < 35 ? .55 : projectedMoisture > 95 ? .85 : 1.0;
      sum += _dailyHeatFactor(averageTemperature) * _dailyHumidityFactor() * waterFactor;
    }
    return (sum / days.length).clamp(.2, 1.0);
  }

  ({double baselineDays, double adjustedDays, double factor, DateTime baselineDate, DateTime adjustedDate}) _harvestEstimate(FarmCrop crop) {
    final remaining = (100 - crop.progress).clamp(0.0, 100.0);
    final baselineDays = crop.daysToGrow * remaining / 100;
    final factor = _weatherForecastFactor(crop);
    final adjustedDays = baselineDays / factor;
    final now = _istNow();
    return (baselineDays: baselineDays, adjustedDays: adjustedDays, factor: factor,
      baselineDate: now.add(Duration(minutes: (baselineDays * 24).round())),
      adjustedDate: now.add(Duration(minutes: (adjustedDays * 24).round())));
  }

  String _cropEmoji(String cropName) {
    final name = cropName.toLowerCase();
    if (name.contains('corn') || name.contains('maize')) return '🌽';
    if (name.contains('wheat')) return '🌾';
    if (name.contains('radish')) return '🌱';
    if (name.contains('cucumber')) return '🥒';
    if (name.contains('pea') || name.contains('green bean')) return '🫛';
    if (name.contains('spring onion')) return '🧅';
    if (name.contains('lettuce') || name.contains('cabbage') || name.contains('spinach')) return '🥬';
    if (name.contains('tomato')) return '🍅';
    if (name.contains('carrot')) return '🥕';
    if (name.contains('potato')) return '🥔';
    if (name.contains('rice')) return '🌾';
    if (name.contains('strawberry')) return '🍓';
    if (name.contains('apple')) return '🍎';
    if (name.contains('pumpkin')) return '🎃';
    if (name.contains('grape')) return '🍇';
    if (name.contains('pepper') || name.contains('chilli') || name.contains('chili')) return '🫑';
    if (name.contains('cucumber')) return '🥒';
    if (name.contains('broccoli')) return '🥦';
    if (name.contains('eggplant') || name.contains('aubergine')) return '🍆';
    if (name.contains('onion')) return '🧅';
    if (name.contains('garlic')) return '🧄';
    return '🌱';
  }

  Widget _cropArtwork(String cropName, {double size = 38}) {
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF0F5E8), Color(0xFFE2EEDC)]),
        borderRadius: BorderRadius.circular(size * .31), border: Border.all(color: const Color(0xFFDCE8D5)),
        boxShadow: [BoxShadow(color: forest.withValues(alpha: .06), blurRadius: 7, offset: const Offset(0, 2))],
      ),
      child: AnimatedBuilder(
        animation: ambient,
        builder: (_, child) => Transform.rotate(
          angle: math.sin(ambient.value * math.pi * 8 + cropName.hashCode % 7) * .07,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
        child: Text(_cropEmoji(cropName), style: TextStyle(fontSize: size * .57, height: 1.15)),
      ),
    );
  }

  String _animalThumbnailEmoji(String animalName) {
    switch (animalName.toLowerCase()) {
      case 'cow': return '🐄';
      case 'chicken': return '🐔';
      case 'sheep': return '🐑';
      case 'goat': return '🐐';
      default: return '🐾';
    }
  }

  Widget _animalArtwork(String animalName, {double size = 54}) => Container(
    width: size, height: size, alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF0F5E8), Color(0xFFE2EEDC)]),
      borderRadius: BorderRadius.circular(size * .25),
      border: Border.all(color: const Color(0xFFDCE8D5)),
    ),
    child: AnimatedBuilder(
      animation: ambient,
      builder: (_, child) {
        final wave = math.sin(ambient.value * math.pi * 8 + animalName.hashCode % 7);
        return Transform.translate(offset: Offset(0, wave * 1.6), child: Transform.scale(scale: 1 + wave * .03, child: child));
      },
      child: Text(_animalThumbnailEmoji(animalName), style: TextStyle(fontSize: size * .57)),
    ),
  );

  Widget _harvestForecastTile(FarmCrop crop) {
    final estimate = _harvestEstimate(crop);
    final shift = estimate.adjustedDays - estimate.baselineDays;
    final ready = crop.progress >= 100;
    const dateStyle = TextStyle(color: forest, fontSize: 13, fontWeight: FontWeight.w900);
    return Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFE6EBDD))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _cropArtwork(crop.name, size: 42),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(crop.name, style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900)),
            Text('${crop.field} · ${crop.progress.round()}% grown', style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          Text(ready ? 'READY' : '${estimate.adjustedDays.toStringAsFixed(1)} farm days', style: const TextStyle(color: green, fontSize: 11.5, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 11),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Baseline harvest', style: TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(ready ? 'Ready now' : DateFormat('EEE, d MMM · h:mm a').format(estimate.baselineDate), style: dateStyle),
          ])),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Weather-adjusted', style: TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(ready ? 'Ready now' : DateFormat('EEE, d MMM · h:mm a').format(estimate.adjustedDate), style: dateStyle),
          ])),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: estimate.factor, minHeight: 6, color: estimate.factor < .65 ? const Color(0xFFC17A43) : green, backgroundColor: const Color(0xFFE9EDE5))),
        const SizedBox(height: 6),
        Text(ready ? 'Harvest this crop when convenient.' : shift > .15
          ? 'Current outlook may delay harvest by about ${shift.toStringAsFixed(1)} farm days.'
          : shift < -.15
            ? 'Current outlook may bring harvest forward by about ${shift.abs().toStringAsFixed(1)} farm days.'
            : 'Current outlook is close to the crop’s baseline schedule.',
          style: const TextStyle(color: muted, fontSize: 11, height: 1.35)),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: ready ? () => _harvestAction(crop) : null,
          icon: const Icon(Icons.agriculture, size: 17),
          label: Text(ready ? 'Harvest ${crop.name}' : 'Harvest · ${crop.progress.round()}% grown'),
          style: FilledButton.styleFrom(
            backgroundColor: forest,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFE2E5DF),
            disabledForegroundColor: const Color(0xFF858B82),
            minimumSize: const Size(0, 42),
            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
        )),
        const SizedBox(height: 5),
        const Text('Projection averages the next 7 days of weather with current humidity and soil moisture. One farm day = 24 real minutes in this simulation.', style: TextStyle(color: muted, fontSize: 10.5, height: 1.3)),
      ]),
    );
  }

  List<Map<String, dynamic>> _weatherAdvice() {
    final advice = <Map<String, dynamic>>[];
    if (weather == null) {
      advice.add({'icon': Icons.cloud_off, 'title': 'Weather not available', 'summary': 'Forecast-based advice will appear when weather loads.', 'detail': 'Select a city or refresh weather to calculate field conditions.', 'action': 'Check your weather connection.', 'color': muted});
      return advice;
    }
    final moisture = _averageMoisture();
    final rain = weather!.daily.isEmpty ? 0 : weather!.daily.take(3).map((d) => d.rainChance).fold<int>(0, (a, b) => a > b ? a : b);
    if (weather!.humidity >= 80 || moisture >= 88) {
      advice.add({'icon': Icons.spa, 'title': moisture >= 95 ? 'Waterlogging watch' : 'Fungal disease watch', 'summary': 'High humidity / damp foliage can favour fungal problems.', 'detail': 'Humid air and persistently wet leaves can increase the risk of diseases such as mildew, blight or leaf spots in susceptible crops. This is a risk signal, not a diagnosis.', 'action': 'Inspect leaf undersides, improve airflow, avoid overhead watering and let saturated soil drain.', 'color': const Color(0xFFB17A36)});
    }
    if (rain >= 60 || weather!.rainfallMm >= 0.2) {
      advice.add({'icon': Icons.grain, 'title': 'Rain in the outlook', 'summary': '${rain}% peak rain chance over the next 3 days.', 'detail': 'Rain may replenish soil moisture, but repeated heavy rain can waterlog roots, wash nutrients away and make field access difficult.', 'action': 'Check drainage, postpone irrigation where soil is already moist and avoid working saturated beds.', 'color': const Color(0xFF4F8DA0)});
    }
    if (weather!.temperature >= 31) {
      advice.add({'icon': Icons.wb_sunny, 'title': 'Heat & evaporation', 'summary': '${weather!.temperature.round()}°C can increase crop water demand.', 'detail': 'Hot conditions can increase evaporation and cause temporary wilting or heat stress, especially in young plants and shallow-rooted crops.', 'action': 'Check soil before watering; irrigate early morning and use mulch where appropriate.', 'color': const Color(0xFFC17A43)});
    }
    if (weather!.temperature <= 7) {
      advice.add({'icon': Icons.ac_unit, 'title': 'Cold stress watch', 'summary': 'Low temperatures may slow sensitive crops.', 'detail': 'Cold nights can slow growth and may damage frost-sensitive leaves or flowers. Actual frost risk depends on minimum temperature and local exposure.', 'action': 'Watch overnight lows and protect sensitive seedlings with suitable row cover.', 'color': const Color(0xFF668FA8)});
    }
    if (moisture < 35) {
      advice.add({'icon': Icons.water_drop, 'title': 'Soil moisture deficit', 'summary': 'Average field moisture is ${moisture.round()}%.', 'detail': 'Dry root zones restrict nutrient uptake and can slow leaf and fruit development.', 'action': 'Water the driest beds in measured amounts and recheck moisture before repeating.', 'color': const Color(0xFF4F8DA0)});
    }
    if (advice.isEmpty) {
      advice.add({'icon': Icons.check_circle, 'title': 'Growing conditions look balanced', 'summary': 'No major weather stress signal right now.', 'detail': 'Current temperature, humidity and soil moisture do not trigger the app’s main weather-risk thresholds. Keep monitoring as the forecast changes.', 'action': 'Maintain steady watering and inspect crops regularly.', 'color': green});
    }
    return advice;
  }

  void _showWeatherAdvice(Map<String, dynamic> item) {
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      icon: Icon(item['icon'] as IconData, color: item['color'] as Color, size: 30),
      title: Text(item['title'] as String),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(item['detail'] as String, style: const TextStyle(fontSize: 13, height: 1.5)),
        const SizedBox(height: 12),
        const Text('Recommended action', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 13)),
        const SizedBox(height: 4),
        Text(item['action'] as String, style: const TextStyle(fontSize: 13, height: 1.45)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got it'))],
    ));
  }

  Widget _weatherAdvisoryCards() {
    final items = _weatherAdvice();
    return SizedBox(height: 142, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 9),
      itemBuilder: (context, i) {
        final item = items[i];
        final color = item['color'] as Color;
        return SizedBox(width: 252, child: Material(color: card, borderRadius: BorderRadius.circular(17),
          child: InkWell(borderRadius: BorderRadius.circular(17), onTap: () => _showWeatherAdvice(item),
            child: Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: color.withValues(alpha: .24))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Icon(item['icon'] as IconData, color: color, size: 19), const Spacer(), const Icon(Icons.arrow_outward, color: muted, size: 14)]),
                const SizedBox(height: 8),
                Text(item['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Expanded(child: Text(item['summary'] as String, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11, height: 1.35))),
                const Text('TAP FOR FARM TIP', style: TextStyle(color: forest, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: .5)),
              ]),
            ),
          ),
        ));
      },
    ));
  }

  List<String> _farmAlerts() {
    final alerts = <String>[];
    for (final crop in farm!.crops) {
      if (crop.progress >= 100) alerts.add('${crop.name} in ${crop.field} is ready to harvest.');
      else if (crop.moisture < 30) alerts.add('${crop.field} is dry (${crop.moisture.round()}% soil moisture). Water the ${crop.name.toLowerCase()} crop.');
    }
    for (final animal in farm!.animals) { if (animal.hunger < 25) alerts.add('${animal.name} needs feeding. Hunger is ${animal.hunger.round()}%.'); if (animal.hydration < 25) alerts.add('${animal.name} needs drinking water. Hydration is ${animal.hydration.round()}%.'); if (animal.energy < 18) alerts.add('${animal.name} is exhausted and needs rest.'); if (animal.health < 55) alerts.add('${animal.name} health needs attention (${animal.health.round()}%).'); }
    for (final entry in farm!.livestockInventory.entries) {
      if (entry.value >= 1) {
        final quantity = entry.value >= 10 ? entry.value.toStringAsFixed(0) : entry.value.toStringAsFixed(1);
        alerts.add('$quantity ${entry.key} ready to sell · estimated value ${(entry.value * (FarmSimulation.livestockProductPrices[entry.key] ?? 0)).round()} coins.');
      }
    }
    if (farm!.waterLitres < 1000) alerts.add('Water reserve is low. Refill the tank soon.');
    if (farm!.feedKg < 25) alerts.add('Animal feed stock is running low.');
    if (weather != null && weather!.temperature > 34) alerts.add('Heat stress risk: check soil moisture and avoid midday watering.');
    if (weather != null && weather!.temperature < 5) alerts.add('Cold stress risk: monitor frost-sensitive crops.');
    return alerts;
  }

  void _showNotifications() {
    final alerts = _farmAlerts();
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Row(children: [const Expanded(child: Text('Farm notifications')), if (alerts.isNotEmpty) Text('${alerts.length} active', style: const TextStyle(color: green, fontSize: 12.5, fontWeight: FontWeight.w800))]),
      content: SizedBox(width: 420, child: alerts.isEmpty ? const Text('All clear. Your crops, livestock and farm supplies are looking good.') : ListView(shrinkWrap: true, children: alerts.map((a) => ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.notifications_active_outlined, color: green), title: Text(a, style: const TextStyle(fontSize: 13)), dense: true)).toList())),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
    ));
  }

  void _advance() {
    if (farm == null || !mounted) return;
    final dailyBonus = farm!.advance(temperature: weather?.temperature ?? 24, humidity: weather?.humidity ?? 55, raining: (weather?.rainfallMm ?? 0) >= 0.2);
    final achievements = farm!.collectAchievementRewards();
    _checkRewards();
    if (history.add(FarmSample.from(farm!))) unawaited(history.save());
    setState(() {});
    unawaited(store.save(farm!).then((_) async {
      final savedAt = await store.lastSavedAt();
      if (mounted) setState(() => lastSavedAt = savedAt);
    }).catchError((_) {}));
    if (dailyBonus > 0) _toast('Farm day ${farm!.farmDay - 1} completed · +$dailyBonus daily bonus coins!');
    if (achievements.isNotEmpty) _toast('Achievement unlocked: ${achievements.map((a) => a.title).join(', ')} · +${achievements.fold<int>(0, (sum, a) => sum + a.coins)} coins');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    quickNoticeTimer?.cancel();
    ambient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(backgroundColor: paper, body: Center(child: CircularProgressIndicator(color: forest)));
    if (farm == null) return Scaffold(
      backgroundColor: paper,
      body: SafeArea(child: Center(child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.backup_outlined, color: forest, size: 42),
          const SizedBox(height: 14),
          const Text('Farm save needs attention', style: TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(farmLoadError ?? 'Your saved farm could not be loaded. No new farm has been created.',
            textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 13, height: 1.5)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: () {
            setState(() { loading = true; farmLoadError = null; });
            _initialize();
          }, icon: const Icon(Icons.refresh), label: const Text('Try again')),
        ]),
      ))),
    );
    _stagger = 0;
    final loadedFarm = farm;
    if (loadedFarm != null && _lastCoins < 0) {
      _lastCoins = loadedFarm.coins;
      _lastLevel = loadedFarm.level;
    }
    if (loadedFarm != null && history.samples.isEmpty) history.add(FarmSample.from(loadedFarm));
    final pages = <Widget Function()>[_home, _farmPage, _livestockPage, _cropsPage, _marketPage, _statsPage, _profilePage];
    return Scaffold(
      backgroundColor: paper,
      extendBody: false,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        top: tab != 0,
        bottom: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, .012), end: Offset.zero)
                .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]()),
        ),
      ),
      // Reserve a fixed, visible dock outside the page viewport.
      bottomNavigationBar: Material(
        color: card,
        elevation: 14,
        shadowColor: Colors.black.withValues(alpha: .28),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _quickNoticeBar(),
              SizedBox(height: 62, child: _navigation()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scroll(Widget child) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 28), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: RiseIn(dy: 14, fade: false, child: child))));
  Widget _heading(String title, String subtitle, {Widget? action, bool showNotifications = false}) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: ink, fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: -1.0, height: 1.05)),
      const SizedBox(height: 6), Text(subtitle, style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: .1)),
    ])),
    if (action != null) action,
    if (showNotifications) ...[if (action != null) const SizedBox(width: 7), _notificationButton()],
  ]);
  Widget _notificationButton() => Stack(clipBehavior: Clip.none, children: [ _iconButton(Icons.notifications_none, _showNotifications), if (_farmAlerts().isNotEmpty) Positioned(right: 0, top: 0, child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: Color(0xFFD65F45), shape: BoxShape.circle))) ]);
  Widget _iconButton(IconData icon, VoidCallback action) => Material(color: card, elevation: 1.5, shadowColor: forest.withValues(alpha: .10), shape: const CircleBorder(), child: InkWell(onTap: action, customBorder: const CircleBorder(), child: SizedBox(width: 44, height: 44, child: Icon(icon, color: forest, size: 20))));
  Widget _section(String title, {Widget? trailing}) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(child: Text(title, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -.45))), if (trailing != null) trailing]);
  String _productionEtaLabel(double farmHours, String product) {
    if (!farmHours.isFinite) {
      final animal = product == 'Eggs' ? 'chickens' : product == 'Cow Milk' ? 'cows' : product == 'Goat Milk' ? 'goats' : 'sheep';
      return 'Raise and care for $animal to start production';
    }
    final minutes = farmHours.ceil().clamp(1, 999999);
    if (minutes < 60) return 'Next unit in about $minutes real min';
    if (minutes < 1440) {
      final hours = minutes ~/ 60, remaining = minutes % 60;
      return 'Next unit in about ${hours}h ${remaining}m real time';
    }
    final days = minutes ~/ 1440, remainingHours = (minutes % 1440) ~/ 60;
    return 'Next unit in about ${days}d ${remainingHours}h real time';
  }

  Widget _livestockProductTile(String product) {
    final quantity = farm!.livestockInventory[product] ?? 0;
    final progress = farm!.livestockProductProgress(product);
    final ratePerDay = farm!.livestockProductionRatePerFarmHour(product) * 24;
    final eta = farm!.livestockHoursToNextUnit(product);
    final unit = product == 'Eggs' ? 'eggs' : product == 'Wool' ? 'kg' : 'L';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(product, style: const TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w900)),
            Text('${quantity.toStringAsFixed(2)} $unit stored · ${FarmSimulation.livestockProductPrices[product]} coins per unit', style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          FilledButton.tonal(
            onPressed: quantity >= .01 ? () => _sellLivestockProduct(product, quantity) : null,
            child: const Text('Sell all'),
          ),
        ]),
        const SizedBox(height: 7),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('PROGRESS TO NEXT UNIT', style: TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: .45)),
          Text(ratePerDay <= 0 ? '0%' : '${(progress * 100).round()}%', style: const TextStyle(color: forest, fontSize: 10.5, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
          value: ratePerDay <= 0 ? 0 : progress,
          minHeight: 8,
          backgroundColor: const Color(0xFFE9EDE4),
          valueColor: const AlwaysStoppedAnimation<Color>(green),
        )),
        const SizedBox(height: 5),
        Row(children: [
          Expanded(child: Text(ratePerDay <= 0 ? _productionEtaLabel(double.infinity, product) : _productionEtaLabel(eta, product), style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700))),
          Text(ratePerDay <= 0 ? 'PAUSED' : '${ratePerDay.toStringAsFixed(2)} $unit / farm day', style: const TextStyle(color: forest, fontSize: 10.5, fontWeight: FontWeight.w800)),
        ]),
      ]),
    );
  }

  Widget _livestockEarningsSummary() {
    final daily = farm!.livestockDailyRevenueEstimate();
    final stockValue = farm!.livestockInventory.entries.fold<double>(
      0, (sum, entry) => sum + entry.value * (FarmSimulation.livestockProductPrices[entry.key] ?? 0),
    );
    Widget metric(String label, String value, IconData icon) => Expanded(child: Row(children: [
      Icon(icon, color: green, size: 17),
      const SizedBox(width: 7),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: forest, fontSize: 15, fontWeight: FontWeight.w900)),
      ])),
    ]));
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: const Color(0xFFF0F4EA), borderRadius: BorderRadius.circular(13)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('HERD EARNINGS OUTLOOK', style: TextStyle(color: forest, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: .6)),
        const SizedBox(height: 8),
        Row(children: [
          metric('Projected per farm day', '${daily.toStringAsFixed(0)} coins', Icons.trending_up_rounded),
          const SizedBox(width: 8),
          metric('Current stock value', '${stockValue.toStringAsFixed(0)} coins', Icons.inventory_2_outlined),
        ]),
        const SizedBox(height: 7),
        const Text('Estimate uses current animal health and care. One farm day equals 24 real minutes; actual earnings change as care conditions change.', style: TextStyle(color: muted, fontSize: 10.5, height: 1.35)),
      ]),
    );
  }

  Widget _homeAchievementRow() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _section('Milestones & rewards', trailing: TextButton(onPressed: () => setState(() => tab = 6), child: Text('${farm!.claimedAchievements.length}/${FarmSimulation.achievementCatalog.length} · View all'))),
    const SizedBox(height: 8),
    SizedBox(height: 82, child: ListView(
      scrollDirection: Axis.horizontal,
      children: FarmSimulation.achievementCatalog.map((achievement) {
        final claimed = farm!.isAchievementUnlocked(achievement.id);
        return Container(
          width: 148,
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(13), border: Border.all(color: claimed ? const Color(0xFFC9DEC8) : const Color(0xFFE9EDE4))),
          child: Row(children: [
            Container(width: 30, height: 30, decoration: BoxDecoration(color: claimed ? const Color(0xFFE5F1E3) : const Color(0xFFF0F0E9), borderRadius: BorderRadius.circular(10)), child: Icon(claimed ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: claimed ? forest : muted, size: 16)),
            const SizedBox(width: 7),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(achievement.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(claimed ? 'Unlocked' : '+${achievement.coins} coins', style: TextStyle(color: claimed ? green : const Color(0xFFB47A24), fontSize: 10.5, fontWeight: FontWeight.w800)),
            ])),
          ]),
        );
      }).toList(),
    )),
  ]);


  // ---------------------------------------------------------------------
  // Home: animated scene hero + live conditions sheet
  // ---------------------------------------------------------------------
  Widget _home() {
    final inset = MediaQuery.of(context).padding.top;
    return RefreshIndicator(
      color: forest,
      onRefresh: _loadWeather,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(builder: (context, box) {
              final heroHeight = math.max(340.0, math.min(410.0, box.maxWidth * .9)) + inset;
              return Stack(children: [
                Positioned(top: 0, left: 0, right: 0, height: heroHeight, child: _weatherHero(inset)),
                Padding(padding: EdgeInsets.only(top: heroHeight - 32), child: _homeSheet()),
              ]);
            }),
          ),
        ),
      ),
    );
  }

  Widget _homeSheet() {
    final f = farm!;
    final w = weather;
    var step = 0;
    Widget rise(Widget child) => RiseIn(index: step++, child: child);
    final temps = w == null ? <double>[] : w.hourly.take(12).map((h) => h.temperature).toList();
    final hourSlots = <HourSlot>[
      if (w != null)
        for (var i = 0; i < w.hourly.length && i < 12; i++)
          HourSlot(
            label: i == 0 ? 'Now' : DateFormat('ha').format(w.hourly[i].time),
            icon: _weatherIcon(w.hourly[i].weatherCode, w.hourly[i].isDay),
            iconColor: _iconTint(w.hourly[i].weatherCode, w.hourly[i].isDay),
            temp: w.hourly[i].temperature.round(),
            rain: w.hourly[i].rainChance,
          ),
    ];
    final moisture = _averageMoisture();
    final tankPercent = (f.waterLitres / 100).round();
    final loadingColor = weatherLoading ? const Color(0xFFB07A24) : const Color(0xFFC0503A);
    final tiles = <Widget>[
      ConditionTile(
        icon: Icons.thermostat,
        tint: FarmPalette.sun,
        label: 'Temperature',
        value: w == null ? '--' : '${w.temperature.round()}°',
        note: w == null ? 'Waiting for live data' : 'Feels like ${w.feelsLike.round()}°',
        visual: temps.length > 1 ? MiniSparkline(values: temps) : null,
      ),
      ConditionTile(
        icon: Icons.water_drop_outlined,
        tint: FarmPalette.sky,
        label: 'Humidity',
        value: w == null ? '--' : '${w.humidity}%',
        note: w == null || w.hourly.isEmpty ? 'Relative humidity' : 'Dew point ${w.dewPoint.round()}°',
        visual: VerticalMeter(value: (w?.humidity ?? 0) / 100, color: FarmPalette.sky),
      ),
      ConditionTile(
        icon: Icons.grass,
        tint: FarmPalette.green,
        label: 'Soil moisture',
        value: '${moisture.round()}%',
        note: f.crops.isEmpty ? 'No active crops' : moisture < 35 ? 'Needs water' : moisture < 75 ? 'Well watered' : 'Very wet',
        visual: VerticalMeter(value: moisture / 100, color: FarmPalette.soil),
      ),
      ConditionTile(
        icon: Icons.water,
        tint: FarmPalette.sky,
        label: 'Water tank',
        value: '${(f.waterLitres / 1000).toStringAsFixed(1)}k L',
        note: '$tankPercent% full',
        visual: VerticalMeter(value: f.waterLitres / 10000, color: const Color(0xFF3F8FB0)),
      ),
      ConditionTile(
        icon: Icons.air_rounded,
        tint: FarmPalette.green,
        label: 'Wind',
        value: w == null ? '--' : '${w.windSpeed.round()} km/h',
        note: w == null ? 'Waiting for live data' : w.windGusts > 0 ? '${_compass(w.windDirection)} · Gusts ${w.windGusts.round()}' : 'From the ${_compass(w.windDirection)}',
        visual: SpinningTurbine(speedKmh: w?.windSpeed ?? 6, size: 42),
      ),
      ConditionTile(
        icon: Icons.umbrella_rounded,
        tint: FarmPalette.sky,
        label: 'Rain chance',
        value: w == null ? '--' : '${w.precipitationProbability}%',
        note: w == null ? 'Waiting for live data' : w.rainfallMm > 0 ? '${w.rainfallMm.toStringAsFixed(1)} mm falling now' : 'Dry right now',
        visual: VerticalMeter(value: (w?.precipitationProbability ?? 0) / 100, color: FarmPalette.sky),
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .10), blurRadius: 28, offset: const Offset(0, -8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 42, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: const Color(0xFFD9D8CC), borderRadius: BorderRadius.circular(4)))),
        rise(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_greeting(), style: const TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -.8)),
          const SizedBox(height: 4),
          Text('${_istDate()} · ${f.farmName}', style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(_conditionSummary(_liveSceneKey()), style: const TextStyle(color: ink, fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w500)),
        ])),
        const SizedBox(height: 18),
        rise(_todayPlan()),
        const SizedBox(height: 22),
        rise(_section("Today's conditions", trailing: LivePill(
          label: w != null ? 'Live' : (weatherLoading ? 'Loading' : 'Offline'),
          color: w != null ? FarmPalette.green : loadingColor,
        ))),
        const SizedBox(height: 3),
        Text(weatherMessage, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        rise(TileGrid(children: tiles)),
        if (w != null && w.hourly.isNotEmpty) ...[
          const SizedBox(height: 10),
          rise(UvGauge(uv: w.uvIndex)),
        ],
        if (hourSlots.isNotEmpty) ...[
          const SizedBox(height: 22),
          rise(_section('Hourly', trailing: Text('Next ${hourSlots.length} hours', style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w700)))),
          const SizedBox(height: 8),
          rise(HourlyStrip(slots: hourSlots)),
        ],
        const SizedBox(height: 22),
        rise(_section('7-day forecast')),
        const SizedBox(height: 8),
        rise(_weatherForecastPanel()),
        const SizedBox(height: 22),
    _section('Weather impact & field tips', trailing: Text('LIVE', style: TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .7))),
    const SizedBox(height: 8),
    _weatherAdvisoryCards(),
        const SizedBox(height: 22),
    _section('Your farm at a glance'),
    const SizedBox(height: 9),
    _cardBox(child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFFFF1D7), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFB47A24), size: 23)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Farm Day ${farm!.farmDay} · ${farm!.dailyStreak}-day reward streak', style: const TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3),
        Text('Next daily bonus: ${FarmSimulation.dailyBonusForStreak(farm!.dailyStreak + 1)} coins when this farm day is complete', style: const TextStyle(color: muted, fontSize: 11)),
      ])),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('EARNED', style: TextStyle(color: muted, fontSize: 9.5, fontWeight: FontWeight.w900)), Text('${farm!.totalDailyBonusCoins}', style: const TextStyle(color: forest, fontSize: 15, fontWeight: FontWeight.w900)), const Text('bonus coins', style: TextStyle(color: muted, fontSize: 9.5))]),
    ])),
    const SizedBox(height: 14),
    _homeAchievementRow(),
    const SizedBox(height: 9),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.stars_rounded, color: Color(0xFFB47A24), size: 20),
        const SizedBox(width: 7),
        const Expanded(child: Text('Experience & farm level', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 12.5))),
        Text('LEVEL ${farm!.level}', style: const TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 11.5)),
      ]),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${farm!.experience}', style: const TextStyle(color: forest, fontSize: 25, fontWeight: FontWeight.w900)),
        const Padding(padding: EdgeInsets.only(bottom: 3, left: 4), child: Text('total XP', style: TextStyle(color: muted, fontSize: 11))),
        const Spacer(),
        Text('${farm!.experience % 250}/250 to next level', style: const TextStyle(color: muted, fontSize: 11)),
      ]),
      const SizedBox(height: 7),
      AnimatedBar(value: (farm!.experience % 250) / 250, color: const Color(0xFFB58A3B), height: 9, track: const Color(0xFFE8EDE4)),
      const SizedBox(height: 6),
      const Text('Earn XP by planting, watering, caring for livestock, harvesting and selling produce.', style: TextStyle(color: muted, fontSize: 11)),
    ])),
    const SizedBox(height: 12),
    _communityOrdersCard(),
    const SizedBox(height: 14),

    Row(children: [
      Expanded(child: _stat('${farm!.crops.length}', 'Growing crops', Icons.eco)),
      const SizedBox(width: 8), Expanded(child: _stat('${farm!.animals.length}', 'Animals', Icons.pets)),
      const SizedBox(width: 8), Expanded(child: _stat('${farm!.gameHours.floor()}', 'Farm hours', Icons.schedule)),
    ]),
    const SizedBox(height: 17),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.auto_awesome, color: green), SizedBox(width: 8), Text('Farm tip', style: TextStyle(color: forest, fontWeight: FontWeight.w900))]),
      const SizedBox(height: 7),
      Text(_farmTip(), style: const TextStyle(color: muted, fontSize: 12.5, height: 1.5)),
    ])),
        const SizedBox(height: 22),
    _section('Recent farm activity'),
    const SizedBox(height: 8),
    ...farm!.activity.take(3).map(_activityTile),
      ]),
    );
  }

  // ---------------------------------------------------------------------
  // Rewards, guide and the Today's plan checklist
  // ---------------------------------------------------------------------
  void _checkRewards() {
    final f = farm;
    if (f == null || !mounted) return;
    if (_lastCoins < 0) {
      _lastCoins = f.coins;
      _lastLevel = f.level;
      return;
    }
    final gain = f.coins - _lastCoins;
    final leveledUp = f.level > _lastLevel;
    _lastCoins = f.coins;
    _lastLevel = f.level;
    if (leveledUp) {
      FarmFx.play('level');
      RewardBurst.show(context, level: f.level, pieces: 120);
    } else if (gain > 0) {
      FarmFx.play('coin');
      RewardBurst.show(context, label: '+$gain coins', pieces: gain >= 100 ? 90 : 48);
    }
  }

  Future<void> _maybeShowGuide([int attempt = 0]) async {
    if (!mounted) return;
    if (farm == null) {
      if (attempt < 6) Future<void>.delayed(const Duration(seconds: 1), () => _maybeShowGuide(attempt + 1));
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('guide_seen_v1') == true) return;
      await prefs.setBool('guide_seen_v1', true);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await showFarmGuide(context);
  }

  Future<void> _showGuide() async {
    if (!mounted) return;
    await showFarmGuide(context);
  }

  Future<void> _waterCropNow(FarmCrop crop) async {
    final perMoisture = 35.0 - farm!.irrigationLevel * 5;
    final needed = ((80 - crop.moisture) * perMoisture).clamp(5.0, 900.0).toDouble();
    final litres = math.min(needed, farm!.waterLitres);
    if (litres < 1) { _toast('The water tank is empty. Buy water in the Market.'); return; }
    try {
      setState(() { farm!.water(crop, litres); wateringField = crop.field; });
      FarmFx.play('water');
      await _save();
      _toast('${crop.field} watered · ${litres.round()} L used · +5 XP');
      await Future<void>.delayed(const Duration(seconds: 3));
      if (mounted) setState(() => wateringField = null);
    } catch (e) { _toast(e.toString()); }
  }

  Future<void> _waterThirstyAnimalsNow() async {
    final f = farm!;
    final thirsty = f.animals.where((a) => a.hydration < 40).toList();
    if (thirsty.isEmpty) return;
    var watered = 0;
    try {
      for (final type in thirsty.map((a) => a.type).toSet()) {
        final lowest = thirsty.where((a) => a.type == type).map((a) => a.hydration).reduce(math.min);
        final factor = type == 'Chicken' ? 400.0 : type == 'Cow' ? 22.0 : 70.0;
        final perAnimal = ((100 - lowest) / factor).clamp(.05, 6.0).toDouble();
        final herd = f.animals.where((a) => a.type == type).length;
        if (perAnimal * herd > f.waterLitres) { _toast('Not enough water in the tank for every herd. Buy water in the Market.'); break; }
        setState(() => f.waterHerd(type, perAnimal));
        watered += herd;
      }
      if (watered > 0) {
        FarmFx.play('water');
        await _save();
        _toast('$watered animals watered · +XP');
      }
    } catch (e) { _toast(e.toString()); }
  }

  List<_PlanTask> _planTasks() {
    final f = farm!;
    final w = weather;
    final tasks = <_PlanTask>[];
    for (final c in f.crops.where((c) => c.progress >= 100).take(3)) {
      tasks.add(_PlanTask('harvest-${c.field}-${c.name}', Icons.agriculture_rounded, const Color(0xFFD9962B), 'Harvest ${c.name}', '${c.field} is ready', 'Harvest', () => _harvest(c)));
    }
    final rainLikely = (w?.precipitationProbability ?? 0) >= 60 || (w?.rainfallMm ?? 0) > .2;
    final dry = f.crops.where((c) => c.progress < 100 && c.moisture < 40).toList();
    for (final c in dry.take(3)) {
      tasks.add(_PlanTask('water-${c.field}-${c.name}', Icons.water_drop_rounded, FarmPalette.sky, 'Water ${c.name}', '${c.field} · soil ${c.moisture.round()}%${rainLikely ? ' · rain is likely' : ''}', 'Water', () => _waterCropNow(c)));
    }
    final hungry = f.animals.where((a) => a.hunger < 40).length;
    if (hungry > 0) {
      tasks.add(_PlanTask('feed-animals', Icons.restaurant_rounded, const Color(0xFFB07A24), 'Feed $hungry hungry animal${hungry == 1 ? '' : 's'}', 'Feed store: ${f.feedKg.toStringAsFixed(0)} kg', 'Feed', _feedAllNow));
    }
    final thirsty = f.animals.where((a) => a.hydration < 40).length;
    if (thirsty > 0) {
      tasks.add(_PlanTask('water-animals', Icons.opacity_rounded, FarmPalette.sky, '$thirsty thirsty animal${thirsty == 1 ? '' : 's'}', 'Water tank: ${f.waterLitres.round()} L', 'Water', _waterThirstyAnimalsNow));
    }
    if (f.crops.isEmpty) {
      tasks.add(_PlanTask('plant', Icons.eco, FarmPalette.green, 'Plant your first crop', 'Empty fields earn nothing', 'Plant', () => _addCrop()));
    }
    if (rainLikely && dry.isEmpty && f.crops.isNotEmpty) {
      tasks.add(_PlanTask('rain-info', Icons.umbrella_rounded, FarmPalette.sky, 'Rain is on the way', 'You can skip watering today', null, null));
    }
    if (f.feedKg < 60) {
      tasks.add(_PlanTask('feed-low', Icons.inventory_2_outlined, const Color(0xFFC0503A), 'Feed store is low', '${f.feedKg.toStringAsFixed(0)} kg left', 'Market', () => setState(() => tab = 4)));
    }
    if (f.waterLitres < 1500) {
      tasks.add(_PlanTask('water-low', Icons.water, const Color(0xFFC0503A), 'Water tank is low', '${f.waterLitres.round()} L left', 'Market', () => setState(() => tab = 4)));
    }
    return tasks;
  }

  Widget _planRow(_PlanTask task) => Padding(
        key: ValueKey(task.id),
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: task.color.withValues(alpha: .15), borderRadius: BorderRadius.circular(13)),
            child: Icon(task.icon, color: task.color, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 1),
            Text(task.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ])),
          if (task.action != null && task.onTap != null) ...[
            const SizedBox(width: 8),
            Pressable(
              onTap: task.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: forest,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: forest.withValues(alpha: .22), blurRadius: 8, offset: const Offset(0, 3))],
                ),
                child: Text(task.action!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ]),
      );

  Widget _todayPlan() {
    final tasks = _planTasks();
    final actionable = tasks.where((t) => t.onTap != null).length;
    return FarmCard(
      padding: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(12)),
            child: Icon(tasks.isEmpty ? Icons.task_alt_rounded : Icons.checklist_rounded, color: green, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text("Today's plan", style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
            Text(
              tasks.isEmpty ? 'All caught up' : actionable == 0 ? 'Nothing urgent' : '$actionable thing${actionable == 1 ? '' : 's'} need${actionable == 1 ? 's' : ''} you',
              style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ])),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: tasks.isEmpty
              ? const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Crops are watered, animals are fed and nothing is ready yet. Check back as the farm clock moves on.', style: TextStyle(color: muted, fontSize: 12, height: 1.4)),
                )
              : Column(children: [for (final task in tasks) _planRow(task)]),
        ),
      ]),
    );
  }

  Widget _statsPage() => _scroll(AnalyticsView(farm: farm!, samples: history.samples));

  String _compass(int degrees) {
    const points = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return points[((degrees % 360) / 45).round() % 8];
  }

  String _liveSceneKey() {
    final w = weather;
    if (w == null) return 'sun';
    final c = w.weatherCode;
    if (c >= 95) return 'storm';
    if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return 'rain';
    if (c >= 71 && c <= 86) return 'cloud';
    if (w.windSpeed >= 28) return 'wind';
    if (c <= 1) return 'sun';
    return 'cloud';
  }

  String _liveHeadline() {
    final w = weather;
    if (w == null) return weatherLoading ? 'Reading the skies…' : 'Fair conditions';
    final c = w.weatherCode;
    if (c >= 95) return 'Storm rolling in';
    if (c >= 51 && c <= 57) return 'Light drizzle';
    if ((c >= 58 && c <= 67) || (c >= 80 && c <= 82)) return 'Rain shower';
    if ((c >= 71 && c <= 77) || c == 85 || c == 86) return 'Snowfall';
    if (c == 45 || c == 48) return 'Foggy conditions';
    if (w.windSpeed >= 28) return 'Wind picking up';
    if (c == 0) return w.isDay ? 'Sunny and bright' : 'Clear night';
    if (c == 1) return 'Mostly clear';
    if (c == 2) return 'Partly cloudy';
    return 'Overcast skies';
  }

  double _windIntensity() {
    final w = weather;
    if (w == null) return .15;
    return (w.windSpeed / 45).clamp(.05, 1.0).toDouble();
  }

  String _conditionSummary(String key) {
    switch (key) {
      case 'rain':
        return 'Rain over the farm. Irrigation can wait while the soil and tank fill up.';
      case 'storm':
        return 'Thunderstorms nearby. Keep animals sheltered and hold off on field work.';
      case 'wind':
        return 'Gusts are rising. Check tall crops and loose covers before the afternoon.';
      case 'cloud':
        return 'Cloud cover keeps evaporation low, so it is a gentle day for field work.';
      default:
        return 'Bright and dry. Water early or late in the day to cut evaporation.';
    }
  }

  Color _iconTint(int code, bool day) {
    if (code >= 95) return const Color(0xFF7A6FB5);
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return FarmPalette.sky;
    if (code >= 71 && code <= 86) return const Color(0xFF8FB7CC);
    if (code <= 1) return day ? FarmPalette.sun : const Color(0xFF8C93B8);
    return const Color(0xFF8A9AA6);
  }

  String _dayAdvice(DailyForecast day) {
    if (day.rainChance >= 60) return 'Rain likely. Hold off irrigation and check field drainage.';
    if (day.max >= 32) return 'Hot day. Water early in the morning and shade young crops.';
    if (day.min <= 3) return 'Frost risk overnight. Cover tender crops.';
    return 'Good field-work day. Keep soil moisture steady.';
  }


  Future<void> _deliverCommunityOrder(FarmOrder order) async {
    try {
      final completed = farm!.deliverOrder(order.id);
      await _save();
      _toast('Order delivered · +${completed.rewardCoins} coins · +${completed.rewardXp} XP');
    } catch (error) {
      _toast(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget _communityOrdersCard() {
    final activeOrders = farm!.orders;
    return _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFFFF1D7), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.local_shipping_rounded, color: Color(0xFFB47A24), size: 19)),
        const SizedBox(width: 9),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Community order board', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13)),
          SizedBox(height: 2),
          Text('Supply local shops and earn bonus rewards', style: TextStyle(color: muted, fontSize: 11)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEAF1E7), borderRadius: BorderRadius.circular(20)), child: Text('ROUND ${farm!.orderBoardCycle + 1}', style: const TextStyle(color: forest, fontSize: 10.5, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 12),
      ...activeOrders.map((order) {
        final stock = order.livestock ? farm!.livestockInventory : farm!.inventory;
        final available = stock[order.product] ?? 0;
        final ready = order.delivered || available + 1e-9 >= order.quantity;
        final unit = order.product == 'Eggs' ? 'eggs' : order.product.contains('Milk') ? 'L' : 'kg';
        final requiredLabel = '${order.quantity.toStringAsFixed(order.quantity < 1 ? 2 : 0)} $unit';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFF8F8F2), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFECEDE4))),
          child: Row(children: [
            Container(width: 34, height: 34, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: Icon(order.livestock ? Icons.pets_rounded : Icons.eco_rounded, color: forest, size: 18)),
            const SizedBox(width: 9),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(order.product, style: const TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text('$requiredLabel  ·  ${order.rewardCoins} coins  ·  ${order.rewardXp} XP', style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(order.delivered ? 'Delivered' : 'Stock: ${available.toStringAsFixed(1)} / $requiredLabel', style: TextStyle(color: order.delivered ? forest : muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ])),
            const SizedBox(width: 6),
            SizedBox(height: 32, child: ElevatedButton(
              onPressed: ready && !order.delivered ? () => _deliverCommunityOrder(order) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: forest,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFE3E9DF),
                disabledForegroundColor: forest,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
              child: Text(order.delivered ? 'Done' : 'Deliver', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
            )),
          ]),
        );
      }),
      const Text('Complete all three requests to unlock the next round of orders.', style: TextStyle(color: muted, fontSize: 10.5, height: 1.4)),
    ]));
  }

  FarmCrop? get _firstCropOrNull => farm!.crops.isEmpty ? null : farm!.crops.first;
  double _averageMoisture() => farm!.crops.isEmpty ? 0 : farm!.crops.map((e) => e.moisture).reduce((a,b) => a+b) / farm!.crops.length;
  String _farmTip() {
    if (weather != null && weather!.temperature > 30) return 'It is warm outside. Check field moisture and water crops early in the morning to reduce evaporation.';
    if (_averageMoisture() < 35) return 'Your fields are getting dry. Open Farm and water crops that need moisture.';
    if (weather != null && weather!.humidity > 80) return 'Humidity is high. Monitor leaves for signs of fungal disease and avoid overwatering.';
    return 'Keep soil moisture balanced and feed your animals regularly. Crop growth responds to temperature, humidity and moisture.';
  }

  Widget _weatherForecastPanel() {
    final w = weather;
    if (w == null || w.daily.isEmpty) {
      return _cardBox(
        child: weatherLoading
            ? Column(children: [
                for (var i = 0; i < 5; i++)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 9), child: Skeleton(height: 22, radius: 11)),
              ])
            : const Text('The farm forecast will appear when live weather loads.', style: TextStyle(color: muted, fontSize: 13)),
      );
    }
    final days = w.daily.take(7).toList();
    final weekMin = days.map((d) => d.min).reduce(math.min);
    final weekMax = days.map((d) => d.max).reduce(math.max);
    final dryFields = farm!.crops.where((crop) => crop.moisture < 42).length;
    final rainyDays = days.where((day) => day.rainChance >= 60).length;
    final recommendation = rainyDays >= 2
        ? 'Rain is likely on several days. Check drainage and pause watering where the soil is already moist.'
        : dryFields > 0
            ? '$dryFields field(s) are running dry. Plan measured early-morning watering and recheck moisture after each session.'
            : w.temperature >= 30
                ? 'Warm conditions may increase evaporation. Check the root zone early in the morning and use mulch where suitable.'
                : 'No major weather-driven action is flagged. Keep moisture steady and inspect crops regularly.';
    return FarmCard(
      padding: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Daily outlook', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 14))),
          Text(selectedCity, style: const TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        for (var i = 0; i < days.length; i++)
          RiseIn(
            index: i,
            dy: 10,
            child: ForecastRow(
              label: i == 0 ? 'Today' : DateFormat('EEEE').format(days[i].date),
              icon: _weatherIcon(days[i].weatherCode, true),
              iconColor: _iconTint(days[i].weatherCode, true),
              min: days[i].min,
              max: days[i].max,
              weekMin: weekMin,
              weekMax: weekMax,
              rain: days[i].rainChance,
              detail: _dayAdvice(days[i]),
              current: i == 0 ? w.temperature : null,
              last: i == days.length - 1,
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.agriculture_outlined, color: green, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Farm recommendation', style: TextStyle(color: forest, fontSize: 13, fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(recommendation, style: const TextStyle(color: ink, fontSize: 11.5, height: 1.4)),
            ])),
          ]),
        ),
        const SizedBox(height: 8),
        const Text('Tap a day for field tips. Forecast values are weather-provider estimates; advice also considers simulated soil moisture.', style: TextStyle(color: muted, fontSize: 11.5, height: 1.35)),
      ]),
    );
  }

  Widget _heroNotificationButton() => Stack(clipBehavior: Clip.none, children: [
        GlassIconButton(onTap: _showNotifications, child: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 21)),
        if (_farmAlerts().isNotEmpty)
          Positioned(
            right: 1,
            top: 1,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: const Color(0xFFD65F45), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
            ),
          ),
      ]);

  Widget _weatherHero(double inset) {
    final liveKey = _liveSceneKey();
    final previewing = scenePreview != null;
    final preset = _scenePresets[scenePreview ?? liveKey] ?? _scenePresets['sun']!;
    final code = previewing ? preset.code : (weather?.weatherCode ?? 0);
    final isDay = previewing ? true : (weather?.isDay ?? true);
    final wind = previewing ? preset.wind : _windIntensity();
    final headline = previewing ? preset.headline : _liveHeadline();
    final w = weather;
    final temp = w == null ? (weatherLoading ? '--' : '24') : '${w.temperature.round()}';
    final today = (w != null && w.daily.isNotEmpty) ? w.daily.first : null;
    final range = today == null ? '' : '  ·  H ${today.max.round()}°  L ${today.min.round()}°';
    final detail = w == null ? (weatherLoading ? 'Fetching live farm weather…' : 'Demo weather · tap refresh') : 'Feels like ${w.feelsLike.round()}°$range';
    const shadow = [Shadow(color: Color(0x660D2A18), blurRadius: 10, offset: Offset(0, 2))];
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(
        child: WeatherFarmAnimation(weatherCode: code, isDay: isDay, wind: wind, rainbow: previewing && preset.rainbow),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 210 + inset,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: .40), Colors.black.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 16,
        right: 16,
        top: 12 + inset,
        child: Row(children: [
          GlassPill(
            onTap: _chooseCity,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.location_on_rounded, color: Colors.white, size: 16),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(selectedCity, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18),
            ]),
          ),
          const Spacer(),
          GlassIconButton(
            onTap: weatherLoading ? null : _loadWeather,
            child: weatherLoading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.refresh_rounded, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 8),
          _heroNotificationButton(),
        ]),
      ),
      Positioned(
        left: 22,
        right: 22,
        top: 68 + inset,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .25), end: Offset.zero).animate(animation), child: child),
              ),
              child: Text(temp, key: ValueKey(temp), style: const TextStyle(color: Colors.white, fontSize: 68, fontWeight: FontWeight.w900, height: 1, letterSpacing: -2.5, shadows: shadow)),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 10, left: 3),
              child: Text('°C', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, shadows: shadow)),
            ),
          ]),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            child: Text(headline, key: ValueKey(headline), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15, shadows: shadow)),
          ),
          const SizedBox(height: 4),
          Text(detail, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700, shadows: shadow)),
        ]),
      ),
      Positioned(
        left: 16,
        bottom: 46,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomLeft,
            child: previewing
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassPill(
                      onTap: () => setState(() => scenePreview = null),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.visibility_rounded, size: 14, color: Colors.white),
                        SizedBox(width: 6),
                        Text('Previewing scene · tap for live', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                      ]),
                    ),
                  )
                : const SizedBox(width: 0, height: 0),
          ),
          ConditionSwitcher(
            options: _sceneOptions,
            selected: scenePreview ?? liveKey,
            onSelect: (key) => setState(() => scenePreview = key == liveKey ? null : key),
          ),
        ]),
      ),
    ]);
  }

  IconData _weatherIcon(int code, bool day) {
    if (!day && code == 0) return Icons.nightlight_round;
    if (code == 0) return Icons.wb_sunny_rounded;
    if (code <= 3 || code == 45 || code == 48) return Icons.cloud_rounded;
    if (code >= 71 && code <= 86) return Icons.ac_unit_rounded;
    if (code >= 95 || (code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return Icons.water_drop_rounded;
    return Icons.cloud_rounded;
  }

  Widget _stat(String value, String label, IconData icon) => _cardBox(padding: 12, child: Column(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: const Color(0xFFEAF1E7), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: green, size: 18)), const SizedBox(height: 7), Text(value, style: const TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.5)), Text(label, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w600))]));
  Widget _cardBox({required Widget child, double padding = 15}) => FarmCard(padding: padding, child: child);

  static const _zones = <String>['Overview','Farmhouse','Tomato Field','Vegetable Field','Corn Field','West Field','South Field','Orchard','Animal Area','Water Tank','Storage'];
  String? _fieldForZone(String zone) => const <String, String>{
    'Tomato Field': 'Greenhouse',
    'Vegetable Field': 'East Field',
    'Corn Field': 'North Field',
    'West Field': 'West Field',
    'South Field': 'South Field',
    'Orchard': 'Orchard',
  }[zone];

  void _selectZoneAndReveal(String zone) {
    if (!_zones.contains(zone) || !mounted) return;
    setState(() => selectedZone = zone);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final areaContext = _areaViewKey.currentContext;
      if (areaContext != null) {
        Scrollable.ensureVisible(areaContext, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic, alignment: .04);
      }
    });
  }

  Widget _farmPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('My Farm', '${farm!.farmName} · 12.5 ha'),
    const SizedBox(height: 14),
    SizedBox(height: 40, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _zones.length, separatorBuilder: (_,__)=>const SizedBox(width:7), itemBuilder:(context,i){
      final name=_zones[i]; final active=selectedZone==name;
      return Pressable(
        onTap: () => _selectZoneAndReveal(name),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: active ? forest : card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: active ? forest : const Color(0xFFE4E6DC)),
            boxShadow: active ? [BoxShadow(color: forest.withValues(alpha: .28), blurRadius: 12, offset: const Offset(0, 5))] : const [],
          ),
          child: Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: active ? Colors.white : forest)),
        ),
      );
    })),
    const SizedBox(height: 10),
    _farmMap(),
    if (selectedZone != 'Overview') _zoneScene(),
    const SizedBox(height: 9),
    Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: const Color(0xFFEAF1E5), borderRadius: BorderRadius.circular(13)), child: Row(children: [const Icon(Icons.touch_app_rounded, color: green, size: 18), const SizedBox(width: 8), Expanded(child: Text('Tap any area to explore · 6 farm zones · ${farm!.crops.length} active crops · ${farm!.animals.length} animals', style: const TextStyle(color: forest, fontSize: 11, fontWeight: FontWeight.w800)))])),
    const SizedBox(height: 12),
    RiseIn(key: ValueKey('zone-$selectedZone'), dy: 12, child: _zoneDetail()),
    const SizedBox(height: 12),
    _farmOverviewStrip(),
    const SizedBox(height: 15),
    _section('Explore your farm', trailing: TextButton(onPressed:()=>setState(()=>tab=3),child:const Text('All crops'))),
    const SizedBox(height: 8),
    Row(children:[
      Expanded(child:_exploreTile(Icons.eco,'My Crops','${farm!.crops.length} growing',()=>setState(()=>tab=3))),
      const SizedBox(width:8),
      Expanded(child:_exploreTile(Icons.pets,'Livestock','${farm!.animals.length} animals',()=>setState(()=>tab=2))),
    ]),
    const SizedBox(height:8),
    Row(children:[
      Expanded(child:_exploreTile(Icons.water_drop,'Watering','${farm!.waterLitres.round()} L left',_waterFirstCrop)),
      const SizedBox(width:8),
      Expanded(child:_exploreTile(Icons.wb_sunny,'Weather',weather==null?'Loading':'${weather!.temperature.round()}°C · ${weather!.humidity}%',()=>setState(()=>tab=0))),
    ]),
  ]));

  Widget _farmOverviewStrip() => Row(children: [
    Expanded(child: _farmMiniStat(Icons.crop_landscape, '12.5 ha', 'Total area')),
    const SizedBox(width: 7),
    Expanded(child: _farmMiniStat(Icons.grass, '${farm!.crops.length}', 'Active crops')),
    const SizedBox(width: 7),
    Expanded(child: _farmMiniStat(Icons.pets, '${farm!.animals.length}', 'Livestock')),
    const SizedBox(width: 7),
    Expanded(child: _farmMiniStat(Icons.water_drop, '${(farm!.waterLitres / 1000).toStringAsFixed(1)}k L', 'Water')),
  ]);

  Widget _farmMiniStat(IconData icon, String value, String label) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 5),
    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE8E9DF))),
    child: Column(children: [
      Icon(icon, color: green, size: 17),
      const SizedBox(height: 5),
      FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900))),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
    ]),
  );

  String _zoneAt(Offset position, Size size) {
    final x = position.dx / size.width, y = position.dy / size.height;
    if (x > .06 && x < .43 && y > .06 && y < .41) return 'Farmhouse';
    if (x > .57 && x < .94 && y > .05 && y < .38) return 'Water Tank';
    if (x > .04 && x < .46 && y > .56 && y < .93) return 'Tomato Field';
    if (x > .54 && x < .96 && y > .57 && y < .93) return 'Vegetable Field';
    if (x > .56 && x < .96 && y > .52 && y < .57) return 'Corn Field';
    if (x > .04 && x < .46 && y > .37 && y < .46) return 'Animal Area';
    if (x > .56 && x < .96 && y > .37 && y < .46) return 'Storage';
    return 'Overview';
  }

  String get _farmSceneSnapshot => jsonEncode({
    'crops': farm!.crops.map((crop) => crop.toJson()).toList(),
    'animals': farm!.animals.map((animal) => {...animal.toJson(), 'routineState': animal.routineState(farm!.farmHour.toDouble())}).toList(),
    'weather': {
      'weatherAvailable': weather != null,
      'weatherCode': weather?.weatherCode ?? 0,
      'isDay': weather?.isDay ?? true,
      'temperature': weather?.temperature ?? 20,
      'humidity': weather?.humidity ?? 0,
      'windSpeed': weather?.windSpeed ?? 0,
      'windDirection': weather?.windDirection ?? 0,
      'rainfallMm': weather?.rainfallMm ?? 0,
      'precipitationProbability': weather?.precipitationProbability ?? 0,
      'observedAtLabel': weather == null ? '' : DateFormat('HH:mm').format(weather!.observedAt),
      'location': weather == null ? '' : '${weather!.location}, ${weather!.country}',
      'timezone': weather?.timezone ?? 'Asia/Kolkata',
    },
  });

  void _openFullMap() {
    showDialog<void>(context: context, barrierColor: const Color(0x990D2418), builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Explore your farm', style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900)),
              SizedBox(height: 3),
              Text('Drag to orbit · Scroll to zoom · Tap a zone', style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ])),
            IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close, color: forest)),
          ]),
          const SizedBox(height: 8),
          Farm3DView(
            height: 520,
            selectedZone: selectedZone,
            feedPulse: _feedPulse,
            simulationJson: _farmSceneSnapshot,
            onZoneSelected: _selectZoneAndReveal,
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text('Selected zone: $selectedZone', style: const TextStyle(color: forest, fontSize: 13, fontWeight: FontWeight.w900))),
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Done')),
          ]),
        ]),
      ),
    ));
  }

  Widget _farmMap() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: const Color(0xFFDAE8C9),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFD7DDCC)),
      boxShadow: [BoxShadow(color: forest.withValues(alpha: .08), blurRadius: 12, offset: const Offset(0, 5))],
    ),
    child: Stack(children: [
      Farm3DView(
        height: 310,
        selectedZone: selectedZone,
        feedPulse: _feedPulse,
        simulationJson: _farmSceneSnapshot,
        onZoneSelected: _selectZoneAndReveal,
      ),
      Positioned(right: 9, top: 9, child: Material(
        color: Colors.white.withValues(alpha: .94),
        shape: const CircleBorder(),
        child: InkWell(onTap: _openFullMap, customBorder: const CircleBorder(), child: const SizedBox(width: 34, height: 34, child: Icon(Icons.fullscreen, color: forest, size: 18))),
      )),
    ]),
  );

  /// Feeds one animal straight away: no dialog, the amount tops them up as far as the store allows.
  Future<void> _feedSingleAnimal(FarmAnimal animal) async {
    if (animal.hunger >= 96) { _toast('${animal.name} is already full.'); return; }
    if (farm!.feedKg < .2) { _toast('The feed store is empty. Buy feed in the Market.'); return; }
    final kg = math.min(((100 - animal.hunger) / 2).clamp(.2, 3.0).toDouble(), farm!.feedKg);
    try {
      setState(() { farm!.feedAnimal(animal, kg); _feedPulse++; });
      FarmFx.play('feed');
      await _save();
      _toast('${animal.name} was fed · +3 XP');
    } catch (e) { _toast(e.toString()); }
  }

  /// Feeds every hungry animal at once and sends the herd to the trough.
  Future<void> _feedAllNow() async {
    final f = farm!;
    if (f.animals.isEmpty) { _toast('No animals yet. Raise one first.'); return; }
    final hungry = f.animals.where((a) => a.hunger < 96).toList();
    if (hungry.isEmpty) { _toast('Everyone is already full.'); return; }
    if (f.feedKg < .2) { _toast('The feed store is empty. Buy feed in the Market.'); return; }
    final need = <String, double>{};
    for (final type in hungry.map((a) => a.type).toSet()) {
      final lowest = hungry.where((a) => a.type == type).map((a) => a.hunger).reduce(math.min);
      need[type] = ((100 - lowest) / 2).clamp(.2, 6.0).toDouble();
    }
    final total = need.values.fold<double>(0, (a, b) => a + b);
    final scale = total > f.feedKg ? f.feedKg / total * .999 : 1.0;
    try {
      setState(() {
        for (final entry in need.entries) { f.feed(entry.key, entry.value * scale); }
        _feedPulse++;
      });
      FarmFx.play('feed');
      await _save();
      _toast(scale < 1 ? 'Fed with the last of the store. Buy more feed in the Market.' : 'All animals fed · +${need.length * 3} XP');
    } catch (e) { _toast(e.toString()); }
  }
  Future<void> _interactWithZone() async {
    final selectedField = _fieldForZone(selectedZone);
    if (selectedField != null) {
      final crops = farm!.crops.where((c) => c.field == selectedField).toList();
      if (crops.isEmpty) {
        if (farm!.crops.length >= farm!.cropFieldCapacity) {
          _toast('All ${farm!.cropFieldCapacity} crop plots are occupied. Upgrade Field Expansion to unlock more plots.');
          return;
        }
        final plant = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: Text(selectedZone), content: const Text('This bed is empty. Choose a crop to start a new growing cycle.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Plant crop'))],
        ));
        if (plant == true) await _addCrop(field: selectedField);
        return;
      }
      await showModalBottomSheet<void>(context: context, showDragHandle: true, backgroundColor: card, builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(selectedZone, style: const TextStyle(color: forest, fontSize: 17, fontWeight: FontWeight.w900)),
          const Text('Select a crop to inspect or manage its growing bed.', style: TextStyle(color: muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          ...crops.map((crop) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _cropArtwork(crop.name, size: 42),
            title: Text(crop.name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${crop.progress.round()}% grown · ${crop.moisture.round()}% soil moisture · ${crop.field}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(ctx);
              showModalBottomSheet<void>(context: context, showDragHandle: true, backgroundColor: card, builder: (sheetCtx) => SafeArea(child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [_cropArtwork(crop.name, size: 46), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(crop.name, style: const TextStyle(color: forest, fontSize: 16, fontWeight: FontWeight.w900)), Text('${crop.field} · ${_cropStage(crop)}', style: const TextStyle(color: muted, fontSize: 11.5))]))]),
                  const SizedBox(height: 12),
                  Text('Growth ${crop.progress.round()}% · Soil moisture ${crop.moisture.round()}%', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(onPressed: () { Navigator.pop(sheetCtx); _waterCrop(crop); }, icon: const Icon(Icons.water_drop), label: const Text('Water'))),
                    const SizedBox(width: 8),
                    Expanded(child: FilledButton.icon(onPressed: crop.progress >= 100 ? () { Navigator.pop(sheetCtx); _harvestCrop(crop); } : null, icon: const Icon(Icons.agriculture), label: const Text('Harvest'))),
                  ]),
                ]),
              )));
            },
          )),
          if (farm!.crops.length < farm!.cropFieldCapacity)
            TextButton.icon(onPressed: () { Navigator.pop(ctx); setState(() => tab = 3); }, icon: const Icon(Icons.eco), label: const Text('Manage other fields')),
        ]),
      )));
      return;
    }
    if (selectedZone == 'Animal Area') {
      final types = farm!.animals.map((a) => a.type).toSet().toList();
      await showModalBottomSheet<void>(context: context, showDragHandle: true, backgroundColor: card, builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Your livestock', style: TextStyle(color: forest, fontSize: 17, fontWeight: FontWeight.w900)),
          const Text('Choose a species to inspect its herd and feed the animals.', style: TextStyle(color: muted, fontSize: 12.5)),
          const SizedBox(height: 8),
          ...types.map((type) {
            final herd = farm!.animals.where((a) => a.type == type).toList();
            final hunger = herd.isEmpty ? 0 : herd.map((a) => a.hunger).reduce((a,b) => a+b) / herd.length;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 9, bottom: 3), child: Row(children: [
                CircleAvatar(radius: 15, backgroundColor: const Color(0xFFEAF1E5), child: Icon(type == 'Chicken' ? Icons.egg_alt : Icons.pets, color: green, size: 17)),
                const SizedBox(width: 8),
                Expanded(child: Text('${type} herd · ${herd.length}', style: const TextStyle(fontWeight: FontWeight.w900, color: forest, fontSize: 13))),
                Text('Avg. feeding ${hunger.round()}%', style: const TextStyle(color: muted, fontSize: 11)),
              ])),
              ...herd.map((animal) => ListTile(
                dense: true,
                contentPadding: const EdgeInsets.only(left: 8),
                title: Text(animal.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                subtitle: Text('Health ${animal.health.round()}% · Feeding ${animal.hunger.round()}%', style: const TextStyle(fontSize: 11)),
                trailing: FilledButton.tonal(onPressed: () => _feedSingleAnimal(animal), child: const Text('Feed')),
              )),
            ]);
          }),
          TextButton.icon(onPressed: () { Navigator.pop(ctx); _addAnimal(); }, icon: const Icon(Icons.add), label: const Text('Raise an animal')),
        ]),
      )));
      return;
    }
    if (selectedZone == 'Water Tank') {
      await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: ListTile(
        leading: const Icon(Icons.water_drop, color: green),
        title: const Text('Water reserve'),
        subtitle: Text('${farm!.waterLitres.round()} litres available'),
        trailing: FilledButton(onPressed: () { Navigator.pop(ctx); _refillWater(); }, child: const Text('Refill +1,000 L')),
      )));
      return;
    }
    if (selectedZone == 'Storage') {
      await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(child: ListTile(
        leading: const Icon(Icons.inventory_2, color: green),
        title: const Text('Farm supplies'),
        subtitle: Text('${farm!.feedKg.round()} kg feed available'),
        trailing: FilledButton(onPressed: () { Navigator.pop(ctx); _restockFeed(); }, child: const Text('Restock +50 kg')),
      )));
    }
  }

  Widget _zoneScene() {
    final zone = selectedZone;
    final fieldName = _fieldForZone(zone);
    final crop = fieldName == null ? null : farm!.crops.where((c) => c.field == fieldName).firstOrNull;
    final description = zone == 'Farmhouse' ? 'Home, garden and farm entrance'
      : zone == 'Animal Area' ? 'Pasture, shelter and feeding area'
      : zone == 'Water Tank' ? 'Water reserve and irrigation supply'
      : zone == 'Storage' ? 'Feed, tools and harvested supplies'
      : fieldName != null
        ? (crop == null ? (farm!.crops.length >= farm!.cropFieldCapacity ? 'All crop plots occupied · harvest or expand to plant' : 'Prepared soil · ready for planting') : crop.name + ' · ' + crop.progress.round().toString() + '% grown · ' + crop.moisture.round().toString() + '% soil moisture')
        : 'Explore the working areas of your farm';
    return Container(
      key: _areaViewKey,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE5E9DE))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(zone == 'Overview' ? 'Farm grounds' : zone, style: const TextStyle(color: forest, fontSize: 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(description, style: const TextStyle(color: muted, fontSize: 11)),
          ])),
          if (zone != 'Overview') Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEAF2E5), borderRadius: BorderRadius.circular(20)), child: const Text('AREA VIEW', style: TextStyle(color: green, fontSize: 10.5, fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: ZoneSceneView(
            onTap: zone == 'Animal Area' ? null : _interactWithZone,
            state: {
              'zone': zone,
              'crop': crop == null ? null : {'name': crop.name, 'field': crop.field, 'progress': crop.progress, 'moisture': crop.moisture},
              'canPlant': fieldName != null && crop == null && farm!.crops.length < farm!.cropFieldCapacity,
              'animals': farm!.animals.map((a) => {'type': a.type, 'name': a.name, 'health': a.health, 'hunger': a.hunger, 'hydration': a.hydration, 'energy': a.energy}).toList(),
              'code': weather?.weatherCode ?? 0,
              'day': weather?.isDay ?? true,
              'wind': _windIntensity(),
              'watering': wateringField != null && (crop?.field == wateringField || zone == 'Vegetable Field'),
              'water': (farm!.waterLitres / 10000).clamp(0.0, 1.0).toDouble(),
              'hour': farm!.farmHour,
              'feed': _feedPulse,
            },
          ),
        ),
        if (fieldName != null) ...[
          const SizedBox(height: 9),
          Row(children: [
            Expanded(child: Text(crop == null ? (farm!.crops.length >= farm!.cropFieldCapacity ? 'Plot limit reached · all ${farm!.cropFieldCapacity} beds are occupied' : 'Empty beds · plant a crop to begin') : crop.name + ' · ' + _cropStage(crop), style: const TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w800))),
            if (crop != null) Text(crop.progress.round().toString() + '%', style: const TextStyle(color: forest, fontSize: 12.5, fontWeight: FontWeight.w900)),
          ]),
          if (crop != null) ...[
            const SizedBox(height: 6),
            SegmentedBar(value: crop.progress / 100, color: green, height: 8),
          ],
        ],
      ]),
    );
  }

  Widget _zoneDetail(){
    final fieldName = _fieldForZone(selectedZone);
    final crop = fieldName == null ? null : farm!.crops.where((c) => c.field == fieldName).firstOrNull;
    String title=selectedZone,subtitle='Farm zone';
    IconData icon=Icons.landscape;
    if(selectedZone=='Overview'){title='Your whole farm';subtitle='12.5 hectares · 7 zones · ${farm!.crops.length} active crops';icon=Icons.map;}
    if(selectedZone=='Farmhouse'){subtitle='Farmhouse · Main residence';icon=Icons.home;}
    if(selectedZone=='Animal Area'){subtitle='${farm!.animals.length} animals · ${_avgHealth().round()}% average health';icon=Icons.pets;}
    if(selectedZone=='Water Tank'){subtitle='${farm!.waterLitres.round()} L stored · Water reserve';icon=Icons.water_drop;}
    if(selectedZone=='Storage'){subtitle='${farm!.feedKg.round()} kg feed · Farm supplies';icon=Icons.warehouse;}
    if(crop!=null){subtitle='${crop.name} · ${crop.progress.round()}% growth · ${crop.moisture.round()}% soil moisture';icon=Icons.grass;}
    return _cardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:const Color(0xFFEAF0E3),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:green)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:15)),Text(subtitle,style:const TextStyle(color:muted,fontSize: 11))])),if(crop!=null)Text('${crop.progress.round()}%',style:const TextStyle(color:forest,fontWeight:FontWeight.w900,fontSize:18))]),
      if(crop!=null)...[
        const SizedBox(height:11),
        SegmentedBar(value: crop.progress / 100, color: green, height: 9),
        const SizedBox(height:8),
        Row(children:[
          _miniValue('Soil moisture', '${crop.moisture.round()}%'),
          _miniValue('Growth cycle', '${crop.daysToGrow} days'),
          _miniValue('Est. remaining', '${((100-crop.progress).clamp(0,100)/100*crop.daysToGrow).ceil()} days'),
        ]),
      ],
      if(crop==null && fieldName != null)...[
        const SizedBox(height:10),
        Text(farm!.crops.length >= farm!.cropFieldCapacity
          ? 'All ${farm!.cropFieldCapacity} crop plots are occupied. Harvest a crop or upgrade Field Expansion to unlock more plots.'
          : 'This bed is empty and ready for planting.',
          style:const TextStyle(color:muted,fontSize: 11.5,height:1.4)),
        if (farm!.crops.length < farm!.cropFieldCapacity) ...[
          const SizedBox(height:8),
          SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>_addCrop(field:fieldName),icon:const Icon(Icons.add),label:const Text('Plant in this bed'),style:FilledButton.styleFrom(backgroundColor:forest))),
        ],
      ],
      if(selectedZone=='Animal Area')... [
        const SizedBox(height:10),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _feedAllNow,
          style: FilledButton.styleFrom(backgroundColor: forest, padding: const EdgeInsets.symmetric(vertical: 14)),
          icon: const Icon(Icons.restaurant_rounded, size: 18),
          label: Text('Feed animals · ${farm!.feedKg.toStringAsFixed(1)} kg in store'),
        )),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child:OutlinedButton(onPressed:()=>setState(()=>tab=2),child:const Text('Livestock'))),
          const SizedBox(width:8),
          Expanded(child:OutlinedButton(onPressed:_interactWithZone,child:const Text('Herd list'))),
          const SizedBox(width:8),
          IconButton.outlined(onPressed:_addAnimal,tooltip:'Raise animal',icon:const Icon(Icons.add)),
        ]),
      ],
      if(selectedZone=='Water Tank')... [
        const SizedBox(height:10),
        AnimatedBar(value: (farm!.waterLitres / 10000).clamp(0.0, 1.0).toDouble(), color: const Color(0xFF4B9AB5), height: 9, track: const Color(0xFFE5ECEB)),
        const SizedBox(height:8),
        Row(children:[
          Expanded(child:FilledButton.icon(onPressed:_waterFirstCrop,icon:const Icon(Icons.water_drop),label:const Text('Smart watering'),style:FilledButton.styleFrom(backgroundColor:forest))),
          const SizedBox(width:8),
          OutlinedButton(onPressed:_refillWater,child:const Text('Refill +1k L')),
        ]),
      ],
      if(crop!=null)...[const SizedBox(height:10),Row(children:[Expanded(child:OutlinedButton(onPressed:()=>_waterSpecific(crop),child:const Text('Water field'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:()=>_harvest(crop),style:FilledButton.styleFrom(backgroundColor:crop.progress>=100?forest:const Color(0xFF9BA79C)),child:Text(crop.progress>=100?'Harvest':'View crop')))])],
      if(selectedZone=='Storage')... [const SizedBox(height:10),FilledButton.tonal(onPressed:_restockFeed,child:const Text('Restock feed +50 kg'))],
      if(selectedZone=='Farmhouse'||selectedZone=='Overview')... [const SizedBox(height:10),TextButton.icon(onPressed:()=>setState(()=>tab=3),icon:const Icon(Icons.explore),label:const Text('Explore farm operations'))],
    ]));
  }

  Widget _miniValue(String label, String value) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: FarmPalette.mint.withValues(alpha: .65), borderRadius: BorderRadius.circular(13)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14)),
          ]),
        ),
      );
  Widget _exploreTile(IconData icon, String title, String subtitle, VoidCallback action) => Pressable(
        onTap: action,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9E8DD)),
            boxShadow: [BoxShadow(color: const Color(0xFF294D35).withValues(alpha: .05), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: green, size: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 13.5, fontWeight: FontWeight.w900)),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ])),
            const Icon(Icons.chevron_right_rounded, color: muted, size: 20),
          ]),
        ),
      );

  int _cropStageIndex(FarmCrop crop) {
    final p = crop.progress.clamp(0.0, 100.0);
    if (p >= 100) return 5;
    if (p >= 90) return 4;
    if (p >= 70) return 3;
    if (p >= 45) return 2;
    if (p >= 20) return 1;
    return 0;
  }

  String _cropStage(FarmCrop crop) {
    const names = ['Establishment', 'Vegetative growth', 'Flowering & development', 'Fruit / grain filling', 'Maturity', 'Harvest ready'];
    return names[_cropStageIndex(crop)];
  }

  Widget _cropProgressBar(FarmCrop crop, {double height = 8}) => SegmentedBar(
        key: ValueKey('crop-progress-${crop.field}-${crop.name}'),
        value: (crop.progress / 100).clamp(0.0, 1.0).toDouble(),
        color: crop.progress >= 100 ? const Color(0xFF5B9B4C) : green,
        height: height + 1,
      );

  String _cropCareTip(FarmCrop crop) {
    final name = crop.name.toLowerCase();
    if (name.contains('tomato')) return 'Keep moisture steady during flowering and fruit set. Avoid wetting foliage late in the day and support heavy stems as fruit develops.';
    if (name.contains('corn') || name.contains('maize')) return 'Prioritise even soil moisture during rapid stem growth and tasselling. Keep weeds down while plants establish.';
    if (name.contains('wheat')) return 'Maintain even moisture during stem extension and grain filling. Watch for leaf spots when foliage stays wet.';
    if (name.contains('lettuce') || name.contains('spinach') || name.contains('cabbage')) return 'Keep the root zone consistently moist, but not waterlogged. Good airflow helps reduce leaf disease in humid weather.';
    if (name.contains('radish')) return 'Keep soil loose and evenly moist so roots stay crisp and develop quickly. Harvest promptly once roots reach size.';
    if (name.contains('cucumber')) return 'Provide steady moisture and room for vines to spread. Pick fruits regularly to encourage continued production.';
    if (name.contains('bean') || name.contains('pea')) return 'Avoid waterlogging and support climbing varieties where needed. Pick pods while young and tender.';
    if (name.contains('spring onion')) return 'Maintain light, even moisture and harvest stems as soon as they reach the desired thickness.';
    if (name.contains('carrot')) return 'Use gentle, even watering to support straight root development. Avoid repeated wet-dry swings and compacted soil.';
    if (name.contains('potato')) return 'Keep moisture consistent during tuber formation. Avoid prolonged waterlogging, which can increase tuber rot risk.';
    return 'Check soil moisture before watering, keep weeds under control and inspect new leaves regularly for pests or disease symptoms.';
  }

  void _showCropDetails(FarmCrop crop) {
    final estimate = _harvestEstimate(crop);
    final stages = <(String, double)>[
      ('Establishment', 0),
      ('Vegetative growth', 20),
      ('Flowering & development', 45),
      ('Fruit / grain filling', 70),
      ('Maturity', 90),
      ('Harvest ready', 100),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: .78,
        minChildSize: .55,
        maxChildSize: .94,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(color: paper, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: const Color(0xFFD4D9CE), borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 16),
              Row(children: [
                _cropArtwork(crop.name, size: 58),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(crop.name, style: const TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w900)),
                  Text('${crop.field} · ${_cropStage(crop)}', style: const TextStyle(color: muted, fontSize: 12.5)),
                ])),
                Text('${crop.progress.round()}%', style: const TextStyle(color: forest, fontSize: 19, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 14),
              _cropProgressBar(crop, height: 10),
              const SizedBox(height: 16),
              _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Growth journey', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 14)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: Text('Stage ${_cropStageIndex(crop) + 1} of 6 · ${_cropStage(crop)}', style: const TextStyle(color: forest, fontSize: 11.5, fontWeight: FontWeight.w800))),
                  Text('${(100 - crop.progress.clamp(0.0, 100.0)).round()}% remaining', style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 10),
                ...stages.asMap().entries.map((entry) {
                  final stage = entry.value;
                  final current = entry.key == _cropStageIndex(crop);
                  final complete = entry.key < _cropStageIndex(crop) || crop.progress >= 100;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Icon(complete ? Icons.check_circle : current ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: complete || current ? green : muted, size: 17),
                      const SizedBox(width: 9),
                      Expanded(child: Text(stage.$1, style: TextStyle(color: complete || current ? forest : muted, fontSize: 11.5, fontWeight: current ? FontWeight.w900 : FontWeight.w600))),
                      Text(current && !complete ? 'In progress' : complete ? 'Complete' : '${stage.$2.round()}%', style: TextStyle(color: current ? green : muted, fontSize: 11, fontWeight: current ? FontWeight.w800 : FontWeight.w500)),
                    ]),
                  );
                }),
              ])),
              const SizedBox(height: 12),
              _section('Current growing conditions'),
              const SizedBox(height: 7),
              _growthImpact(crop),
              const SizedBox(height: 12),
              _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [Icon(Icons.spa_outlined, color: green, size: 18), SizedBox(width: 7), Text('Care guidance', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 13))]),
                const SizedBox(height: 7),
                Text(_cropCareTip(crop), style: const TextStyle(color: muted, fontSize: 11.5, height: 1.5)),
                const SizedBox(height: 8),
                Text('Soil moisture: ${crop.moisture.round()}%  ·  Growing cycle: ${crop.daysToGrow} farm days', style: const TextStyle(color: forest, fontSize: 11, fontWeight: FontWeight.w800)),
              ])),
              const SizedBox(height: 12),
              _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Harvest outlook', style: TextStyle(color: forest, fontWeight: FontWeight.w900, fontSize: 13)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Baseline', style: TextStyle(color: muted, fontSize: 11)), Text(crop.progress >= 100 ? 'Ready now' : DateFormat('d MMM · h:mm a').format(estimate.baselineDate), style: const TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w900))])),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Weather-adjusted', style: TextStyle(color: muted, fontSize: 11)), Text(crop.progress >= 100 ? 'Ready now' : DateFormat('d MMM · h:mm a').format(estimate.adjustedDate), style: const TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w900))])),
                ]),
                const SizedBox(height: 6),
                const Text('Estimate uses the next 7 days of forecast conditions and the farm simulation clock.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
              ])),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () { Navigator.pop(sheetContext); _waterSpecific(crop); }, icon: const Icon(Icons.water_drop_outlined), label: const Text('Water field'))),
                const SizedBox(width: 9),
                Expanded(child: FilledButton.icon(onPressed: crop.progress >= 100 ? () { Navigator.pop(sheetContext); _harvest(crop); } : null, icon: const Icon(Icons.agriculture), label: const Text('Harvest'))),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _harvestCrop(FarmCrop crop) async {
    if (farm == null || crop.progress < 100 || !farm!.crops.contains(crop)) return;
    try {
      final reward = farm!.harvest(crop);
      await _save();
      if (!mounted) return;
      _toast('Harvested ' + reward.quantityKg.toStringAsFixed(1) + ' kg of ' + reward.crop + ' · +' + reward.xp.toString() + ' XP · total ' + farm!.experience.toString() + ' XP');
    } catch (error) {
      _toast(error.toString().replaceFirst('Exception: ', ''));
    }
  }
  Widget _cropTile(FarmCrop crop, {bool compact = false}) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: () => _showCropDetails(crop),
      borderRadius: BorderRadius.circular(17),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: crop.progress >= 100 ? const Color(0xFFB7D5AD) : const Color(0xFFECE8DE)),
          boxShadow: [BoxShadow(color: forest.withValues(alpha: crop.progress >= 100 ? .07 : .025), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _cropArtwork(crop.name, size: 64),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(crop.name, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13)),
              Text('${crop.field} · ${crop.daysToGrow} day growing cycle', style: const TextStyle(color: muted, fontSize: 11)),
            ])),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
              child: Text(crop.progress >= 100 ? 'READY' : '${crop.progress.round()}%', key: ValueKey(crop.progress >= 100 ? 'ready' : crop.progress.round()), style: TextStyle(color: crop.progress >= 100 ? green : forest, fontWeight: FontWeight.w900, fontSize: 12.5)),
            ),
          ]),
          const SizedBox(height: 12),
          _cropProgressBar(crop, height: 8),
          const SizedBox(height: 8),
          _growthImpact(crop),
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.water_drop_outlined, color: crop.moisture < 25 ? const Color(0xFFBE654B) : crop.moisture < 40 ? const Color(0xFFD09A42) : const Color(0xFF6DAAB4), size: 13),
            const SizedBox(width: 4),
            Text('Soil moisture ${crop.moisture.round()}%', style: TextStyle(color: crop.moisture < 25 ? const Color(0xFFBE654B) : crop.moisture < 40 ? const Color(0xFFD09A42) : muted, fontSize: 11, fontWeight: FontWeight.w800)),
            const Spacer(),
            Text(crop.moisture < 25 ? 'Needs water' : crop.moisture < 40 ? 'Moisture low' : crop.moisture > 95 ? 'Very wet' : 'Moisture stable', style: TextStyle(color: crop.moisture < 25 ? const Color(0xFFBE654B) : crop.moisture < 40 || crop.moisture > 95 ? const Color(0xFFD09A42) : green, fontSize: 11, fontWeight: FontWeight.w800)),
            if (crop.progress >= 100) ...[const SizedBox(width: 8), const Icon(Icons.check_circle, color: green, size: 13), const SizedBox(width: 3), const Text('Ready', style: TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.w800))],
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: crop.progress >= 100 ? () => _harvestAction(crop) : null,
              icon: const Icon(Icons.agriculture, size: 16),
              label: Text(crop.progress >= 100 ? 'Harvest crop' : 'Harvest · ${crop.progress.round()}%'),
              style: FilledButton.styleFrom(
                backgroundColor: forest,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFE2E5DF),
                disabledForegroundColor: const Color(0xFF858B82),
                minimumSize: const Size(0, 40),
              ),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: crop.moisture >= 95 || farm!.waterLitres < 100 ? null : () => _waterCrop(crop),
              icon: const Icon(Icons.water, size: 14),
              label: const Text('Water field', style: TextStyle(fontSize: 11)),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF397F9A),
                disabledForegroundColor: const Color(0xFF858B82),
                minimumSize: const Size(0, 40),
              ),
            )),
          ]),
        ]),
      ),
    ),
  );

  Widget _livestockPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('Livestock', 'Daily care, feeding and animal wellbeing', action: _iconButton(Icons.add, _addAnimal)),
    const SizedBox(height: 14),
    Row(children: [
      Expanded(child: _livestockGauge('Health', _avgHealth(), green, 'Average condition')),
      const SizedBox(width: 8),
      Expanded(child: _livestockGauge('Fed', farm!.animals.isEmpty ? 0 : farm!.animals.map((a) => a.hunger).reduce((a,b) => a+b) / farm!.animals.length, const Color(0xFFD59A45), 'Hunger reserve')),
      const SizedBox(width: 8),
      Expanded(child: _livestockGauge('Hydration', farm!.animals.isEmpty ? 0 : farm!.animals.map((a) => a.hydration).reduce((a,b) => a+b) / farm!.animals.length, const Color(0xFF5A9AB2), 'Drinking water level')),
    ]),
    const SizedBox(height: 14),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text("Today's feeding rhythm", style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14))), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFF1EADB), borderRadius: BorderRadius.circular(10)), child: const Text('CARE PLAN', style: TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w900)))]),
      const SizedBox(height: 13),
      FeedTimeline(steps: [
        FeedStep('06:00', 'Hay & silage', farm!.farmHour >= 6),
        FeedStep('12:00', 'Grain mix', farm!.farmHour >= 12),
        FeedStep('18:00', 'Evening feed', farm!.farmHour >= 18),
      ]),
      const SizedBox(height: 8),
      Text('Farm day ${farm!.farmDay} · ${farm!.farmHour.toString().padLeft(2, '0')}:00 simulated time', style: const TextStyle(color: forest, fontSize: 11, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Automatic feed and fresh-water rounds run at 06:00, 12:00 and 18:00 farm time.', style: TextStyle(color: muted, fontSize: 11)),
      SwitchListTile.adaptive(contentPadding: EdgeInsets.zero, dense: true, value: farm!.autoCareEnabled, activeColor: green, title: const Text('Automatic daily care', style: TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w800)), subtitle: const Text('Uses stored feed and water at scheduled rounds', style: TextStyle(color: muted, fontSize: 11)), onChanged: (value) { setState(() => farm!.autoCareEnabled = value); _save(); }),
    ])),
    const SizedBox(height: 14),
    _section('Livestock products', trailing: const Text('AUTO-PRODUCED', style: TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w900))),
    const SizedBox(height: 5),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _livestockEarningsSummary(),
      const SizedBox(height: 9),
      const Text('Production continues with farm time. One real minute advances one farm hour; progress and estimated time update automatically.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
      const SizedBox(height: 7),
      ...['Eggs', 'Cow Milk', 'Goat Milk', 'Wool'].map(_livestockProductTile),
    ])),
    const SizedBox(height: 16),
    _section('Animal categories', trailing: TextButton.icon(onPressed: _addAnimal, icon: const Icon(Icons.add, size: 15), label: const Text('Raise animal'))),
    const SizedBox(height: 8),
    SizedBox(height: 122, child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        _animalCategory('All', '🐾', farm!.animals.length),
        _animalCategory('Cow', '🐄', farm!.animals.where((a) => a.type == 'Cow').length),
        _animalCategory('Chicken', '🐓', farm!.animals.where((a) => a.type == 'Chicken').length),
        _animalCategory('Sheep', '🐑', farm!.animals.where((a) => a.type == 'Sheep').length),
        _animalCategory('Goat', '🐐', farm!.animals.where((a) => a.type == 'Goat').length),
      ],
    )),
    const SizedBox(height: 14),
    _section(livestockFilter == 'All' ? 'Your animals' : 'Your ${livestockFilter.toLowerCase()}s'),
    const SizedBox(height: 8),
    if (farm!.animals.isEmpty)
      EmptyState(emoji: '🐄', title: 'No animals yet', message: 'Raise your first animal and keep it fed and watered to earn XP.', actionLabel: 'Raise an animal', onAction: _addAnimal)
    else if (farm!.animals.where((a) => livestockFilter == 'All' || a.type == livestockFilter).isEmpty)
      _cardBox(child: Column(children: [
        const Text('🌱', style: TextStyle(fontSize: 30)),
        const SizedBox(height: 5),
        Text('No ${livestockFilter.toLowerCase()}s yet', style: const TextStyle(color: forest, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text('Add an animal to grow your farm.', style: TextStyle(color: muted, fontSize: 11.5)),
        const SizedBox(height: 8),
        FilledButton.tonal(onPressed: _addAnimal, child: const Text('Raise animal')),
      ]))
    else
      ...farm!.animals.where((a) => livestockFilter == 'All' || a.type == livestockFilter).toList().asMap().entries.map((e) => RiseIn(key: ValueKey('animal-$livestockFilter-${e.key}'), index: e.key, dy: 14, child: _animalTile(e.value))),
    const SizedBox(height: 8),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.inventory_2_outlined, color: green, size: 18), SizedBox(width: 7), Text('Feed storage', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14))]),
      const SizedBox(height: 5),
      Text('${farm!.feedKg.toStringAsFixed(1)} kg available for ${farm!.animals.length} animals', style: const TextStyle(color: muted, fontSize: 11.5)),
      const SizedBox(height: 10),
      Wrap(spacing: 7, runSpacing: 7, children: ['Cow','Chicken','Sheep','Goat'].map((type) => FilledButton.tonal(onPressed: () => _feedAnimals(type), child: Text('Feed ${type}s'))).toList()),
      const SizedBox(height: 8),
      const Row(children: [Icon(Icons.water_drop_outlined, color: Color(0xFF4F8DA0), size: 17), SizedBox(width: 6), Text('Drinking water', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13))]),
      const SizedBox(height: 5),
      Text('${farm!.waterLitres.round()} L in the shared water reserve', style: const TextStyle(color: muted, fontSize: 11.5)),
      Wrap(spacing: 7, runSpacing: 7, children: ['Cow','Chicken','Sheep','Goat'].map((type) => OutlinedButton.icon(onPressed: () => _waterAnimals(type), icon: const Icon(Icons.water_drop, size: 14), label: Text('Water ${type}s'))).toList()),
      const SizedBox(height: 6),
      Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _restockFeed, icon: const Icon(Icons.add, size: 15), label: const Text('Restock +50 kg'))),
    ])),
  ]));

  Widget _livestockGauge(String label, double value, Color color, String subtitle) =>
      RingGauge(value: value, color: color, label: label, subtitle: subtitle);

  Widget _animalCategory(String type, String emoji, int count) {
    final active = livestockFilter == type;
    return Pressable(
      onTap: () => setState(() => livestockFilter = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: 80,
        margin: const EdgeInsets.only(right: 9, top: 3, bottom: 6),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE4EFDF) : card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? green : const Color(0xFFE8E9DF), width: active ? 2 : 1),
          boxShadow: [BoxShadow(color: (active ? green : const Color(0xFF294D35)).withValues(alpha: active ? .22 : .05), blurRadius: active ? 14 : 10, offset: const Offset(0, 5))],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AnimatedScale(scale: active ? 1.12 : 1, duration: const Duration(milliseconds: 280), curve: Curves.easeOutBack, child: Text(emoji, style: const TextStyle(fontSize: 28))),
          const SizedBox(height: 4),
          CountText(value: count, style: const TextStyle(color: forest, fontSize: 16, fontWeight: FontWeight.w900)),
          Text(type, style: TextStyle(color: active ? forest : muted, fontSize: 11.5, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }

  String _animalEmoji(String type) {
    switch (type) {
      case 'Cow': return '🐄';
      case 'Chicken': return '🐔';
      case 'Sheep': return '🐑';
      case 'Goat': return '🐐';
      default: return '🐾';
    }
  }

  double _avgHealth() => farm!.animals.isEmpty ? 100 : farm!.animals.map((a)=>a.health).reduce((a,b)=>a+b)/farm!.animals.length;

  Widget _animalTile(FarmAnimal animal) {
    final low = animal.health < 55;
    final hour = farm!.farmHour;
    final status = animal.energy < 18
        ? 'Needs rest'
        : hour >= 20 || hour < 6
            ? 'Night rest'
            : animal.health >= 80 && animal.hunger >= 50 && animal.hydration >= 50
                ? 'Doing well'
                : 'Needs care';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: animal.health < 45 ? const Color(0xFFE9C8B8) : const Color(0xFFECE8DE)),
        boxShadow: [BoxShadow(color: const Color(0xFF294D35).withValues(alpha: .06), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(children: [
        Row(children: [
          AnimatedBuilder(
            animation: ambient,
            builder: (_, child) => Transform.translate(offset: Offset(0, math.sin(ambient.value * math.pi * 2 + animal.name.hashCode % 9) * 2.2), child: child),
            child: Container(
              width: 62,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFF0F4E8), Color(0xFFE2EEDC)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(_animalEmoji(animal.type), style: const TextStyle(fontSize: 34)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(animal.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16))),
              const SizedBox(width: 6),
              StatPill(label: '${animal.health.round()}%', color: low ? const Color(0xFFB45D45) : green, icon: Icons.favorite_rounded),
            ]),
            const SizedBox(height: 2),
            Text('${animal.breed} · ${animal.type}', style: const TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 7),
            Wrap(spacing: 6, runSpacing: 6, children: [
              StatPill(label: animal.routineState(hour.toDouble()), color: const Color(0xFF6B7FA8)),
              StatPill(
                label: status,
                color: animal.energy < 18 ? const Color(0xFFB45D45) : green,
                icon: animal.energy < 18 ? Icons.hotel_rounded : Icons.check_circle_rounded,
              ),
            ]),
          ])),
        ]),
        const SizedBox(height: 14),
        CareBar(label: 'Feed', value: animal.hunger, color: const Color(0xFFD6A34F)),
        const SizedBox(height: 8),
        CareBar(label: 'Water', value: animal.hydration, color: const Color(0xFF5A9AB2)),
        const SizedBox(height: 8),
        CareBar(label: 'Energy', value: animal.energy, color: const Color(0xFF8B9C79)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => _feedSingleAnimal(animal), icon: const Icon(Icons.restaurant, size: 16), label: const Text('Feed'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _waterSingleAnimal(animal),
            icon: const Icon(Icons.water_drop, size: 16),
            label: const Text('Water'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF397F9A)),
          )),
        ]),
      ]),
    );
  }

  Widget _cropSummaryValue(String label, String value, IconData icon) => Expanded(child: Row(children: [
    Icon(icon, color: green, size: 17),
    const SizedBox(width: 6),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(color: forest, fontSize: 15, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700)),
    ])),
  ]));

  Widget _cropsPage() => _scroll(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _heading('Crops & Harvest','Growth is simulated from live weather and soil moisture',action:_iconButton(Icons.add,_addCrop)),
    const SizedBox(height:14),
    _cardBox(child:Row(children:[const Icon(Icons.timelapse,color:green,size:30),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Growing season',style:TextStyle(color:ink,fontWeight:FontWeight.w900)),Text('Farm time: ${farm!.gameHours.floor()} hours · 1 real minute = 1 farm hour',style:const TextStyle(color:muted,fontSize: 11))]))])),
    const SizedBox(height:10),
    _cardBox(child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Farm economy', style: TextStyle(color: ink, fontWeight: FontWeight.w900)),
        Text('Level ${farm!.level} · ${farm!.experience % 250}/250 XP to next level', style: const TextStyle(color: muted, fontSize: 11)),
      ])),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${farm!.coins} coins', style: const TextStyle(color: forest, fontSize: 17, fontWeight: FontWeight.w900)),
        const Text('Wallet', style: TextStyle(color: muted, fontSize: 11)),
      ]),
    ])),
    const SizedBox(height:12),_section('Produce inventory'),
    const SizedBox(height:8),
    if (farm!.inventory.isEmpty)
      _cardBox(child: const Text('Your harvested produce will appear here. Sell it at the market to earn coins.', style: TextStyle(color: muted, fontSize: 11.5)))
    else
      ...farm!.inventory.entries.map((entry) => _cardBox(child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry.key, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13)),
          Text('${entry.value.toStringAsFixed(1)} kg in storage', style: const TextStyle(color: muted, fontSize: 11.5)),
        ])),
        FilledButton.tonal(onPressed: () => _sellProduce(entry.key, entry.value), child: const Text('Sell all')),
      ]))),
    const SizedBox(height:14),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Field overview', style: TextStyle(color: forest, fontSize: 13, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      Row(children: [
        _cropSummaryValue('Total plots', '${farm!.crops.length}', Icons.grass),
        _cropSummaryValue('Growing', '${farm!.crops.where((c) => c.progress < 100).length}', Icons.trending_up),
        _cropSummaryValue('Ready', '${farm!.crops.where((c) => c.progress >= 100).length}', Icons.agriculture),
      ]),
      const SizedBox(height: 10),
      _cropProgressBar(
        farm!.crops.isEmpty
          ? FarmCrop(name: 'Empty', field: 'Empty', progress: 0, moisture: 0, daysToGrow: 1)
          : FarmCrop(
              name: 'Overall',
              field: 'All fields',
              progress: farm!.crops.map((c) => c.progress).reduce((a, b) => a + b) / farm!.crops.length,
              moisture: 0,
              daysToGrow: 1,
            ),
        height: 7,
      ),
      const SizedBox(height: 4),
      Text(
        farm!.crops.isEmpty
          ? 'Plant your first crop to start the growing season.'
          : '${(farm!.crops.map((c) => c.progress).reduce((a, b) => a + b) / farm!.crops.length).round()}% average crop growth',
        style: const TextStyle(color: muted, fontSize: 11),
      ),
    ])),
    const SizedBox(height:14),_section('Weather-adjusted harvest forecast'),
    const SizedBox(height:8),
    if (farm!.crops.isEmpty) _cardBox(child: const Text('Plant a crop to see its harvest forecast.', style: TextStyle(color: muted, fontSize: 12.5))) else ...farm!.crops.map(_harvestForecastTile),
    const SizedBox(height:8),_section('Your fields'),
    const SizedBox(height:8),
    Wrap(spacing: 8, runSpacing: 8, children: ['All', 'Growing', 'Ready'].map((filter) => SoftChip(label: filter, active: cropFilter == filter, onTap: () => setState(() => cropFilter = filter))).toList()),
    const SizedBox(height:8),
    if (farm!.crops.where((c) => cropFilter == 'All' || (cropFilter == 'Ready' ? c.progress >= 100 : c.progress < 100)).isEmpty)
      farm!.crops.isEmpty
          ? EmptyState(emoji: '🌱', title: 'No crops planted yet', message: 'Plant seeds in an empty field and watch them grow. Water them to keep them thriving.', actionLabel: 'Plant a crop', onAction: () => _addCrop())
          : _cardBox(child: Text(cropFilter == 'Ready' ? 'No crops are ready to harvest yet.' : 'No crops are currently growing.', style: const TextStyle(color: muted, fontSize: 11.5)))
    else
      ...farm!.crops.where((c) => cropFilter == 'All' || (cropFilter == 'Ready' ? c.progress >= 100 : c.progress < 100)).toList().asMap().entries.map((e) => RiseIn(key: ValueKey('crop-$cropFilter-${e.key}'), index: e.key, dy: 14, child: _cropTile(e.value))),
    const SizedBox(height:12),_section('Activity log'),
    const SizedBox(height:8),...farm!.activity.take(15).map(_activityTile),
  ]));

  Future<void> _buySeed(String crop) async { try { farm!.buySeedPack(crop); await _save(); _toast('Bought 5 $crop seeds'); } catch(e) { _toast(e.toString()); } }
  Future<void> _buyMarketAnimal(String type) async { try { farm!.buyAnimal(type); await _save(); _toast('$type purchased and added to livestock'); } catch(e) { _toast(e.toString()); } }
  Future<void> _sellLivestockProduct(String product, double quantity) async { try { final earned = farm!.sellLivestockProduct(product, quantity); await _save(); if (mounted) setState(() {}); _toast('Sold ${quantity.toStringAsFixed(2)} $product · +$earned coins · +5 XP'); } catch(e) { _toast(e.toString()); } }
  Future<void> _buyMarketFeed() async { try { farm!.buyFeed(); await _save(); _toast('Bought 50 kg of animal feed'); } catch(e) { _toast(e.toString()); } }
  Future<void> _buyMarketWater() async { try { farm!.buyWater(); await _save(); _toast('Water reserve topped up'); } catch(e) { _toast(e.toString()); } }
  Future<void> _buyFarmUpgrade(String upgrade) async { try { farm!.buyUpgrade(upgrade); await _save(); _toast('$upgrade upgraded successfully'); } catch(e) { _toast(e.toString()); } }

  Widget _marketItem({required IconData icon, required String title, required String subtitle, required String price, required VoidCallback onBuy, Widget? thumbnail, bool enabled = true}) => RiseIn(
    index: _stagger++,
    dy: 14,
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9E8DD)),
        boxShadow: [BoxShadow(color: const Color(0xFF294D35).withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 58, height: 58, child: thumbnail ?? Container(color: const Color(0xFFEAF1E7), child: Icon(icon, color: green, size: 26)))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 11.5, height: 1.3)),
        ])),
        const SizedBox(width: 8),
        BuyButton(label: price, enabled: enabled, onTap: onBuy),
      ]),
    ),
  );

  Widget _marketPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('Farm Market', 'Spend your harvest earnings to grow the farm', action: _iconButton(Icons.storefront, () => setState(() => tab = 4))),
    const SizedBox(height: 12),
    Container(padding: const EdgeInsets.all(18),decoration: BoxDecoration(gradient: const LinearGradient(colors: [forest, green], begin: Alignment.topLeft, end: Alignment.bottomRight),borderRadius: BorderRadius.circular(24),boxShadow: [BoxShadow(color: forest.withValues(alpha: .28), blurRadius: 22, offset: const Offset(0, 10))]),child: Row(children: [
      const Icon(Icons.account_balance_wallet_outlined,color: Colors.white,size: 28),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
        const Text('Available balance',style: TextStyle(color: Colors.white70,fontSize: 11.5)),
        CountText(value: farm!.coins, suffix: ' coins', style: const TextStyle(color: Colors.white,fontSize: 28,fontWeight: FontWeight.w900,letterSpacing: -.6)),
      ])),
      Text('LEVEL ${farm!.level}',style: const TextStyle(color: Colors.white,fontWeight: FontWeight.w900,fontSize: 12.5)),
    ])),
    const SizedBox(height: 16),
    _section('Seeds & crops'),
    const SizedBox(height: 7),
    ...FarmSimulation.seedPrices.entries.map((entry) => _marketItem(icon: Icons.grass,title: entry.key,subtitle: '5 seeds · In stock: ${farm!.seeds[entry.key] ?? 0}',price: '${entry.value} coins',onBuy: () => _buySeed(entry.key),thumbnail: _cropArtwork(entry.key, size: 54),enabled: farm!.coins >= entry.value)),
    const SizedBox(height: 10),
    _section('Livestock'),
    const SizedBox(height: 7),
    ...FarmSimulation.animalPrices.entries.map((entry) => _marketItem(icon: Icons.pets,title: entry.key,subtitle: 'Add one animal to your herd',price: '${entry.value} coins',onBuy: () => _buyMarketAnimal(entry.key),thumbnail: _animalArtwork(entry.key),enabled: farm!.coins >= entry.value)),
    const SizedBox(height: 10),
    _section('Farm supplies'),
    const SizedBox(height: 7),
    _marketItem(icon: Icons.restaurant,title: 'Animal feed · 50 kg',subtitle: 'Restock feed for scheduled and manual feeding',price: '70 coins',onBuy: _buyMarketFeed,thumbnail: const Center(child: Text('🌾', style: TextStyle(fontSize: 29))),enabled: farm!.coins >= 70),
    _marketItem(icon: Icons.water_drop,title: 'Water · 1,000 L',subtitle: 'Refill your water reserve (10,000 L tank limit)',price: '35 coins',onBuy: _buyMarketWater,thumbnail: const Center(child: Icon(Icons.water_drop, color: Color(0xFF398FC5), size: 29)),enabled: farm!.coins >= 35 && farm!.waterLitres < 10000),
    const SizedBox(height: 10),
    _section('Farm upgrades', trailing: const Text('Max level 3',style: TextStyle(color: muted,fontSize: 11))),
    const SizedBox(height: 7),
    _marketItem(icon: Icons.water,title: 'Irrigation system · Lv ${farm!.irrigationLevel}/3',subtitle: 'Each level makes watering more effective',price: farm!.irrigationLevel >= 3 ? 'MAX' : '${farm!.upgradeCost('Irrigation')} coins',onBuy: () => _buyFarmUpgrade('Irrigation'),thumbnail: const Center(child: Icon(Icons.water, color: Color(0xFF398FC5), size: 29)),enabled: farm!.irrigationLevel < 3 && farm!.coins >= farm!.upgradeCost('Irrigation')),
    _marketItem(icon: Icons.warehouse,title: 'Greenhouse · Lv ${farm!.greenhouseLevel}/3',subtitle: 'Each level increases crop growth speed by 8%',price: farm!.greenhouseLevel >= 3 ? 'MAX' : '${farm!.upgradeCost('Greenhouse')} coins',onBuy: () => _buyFarmUpgrade('Greenhouse'),thumbnail: const Center(child: Icon(Icons.warehouse_outlined, color: green, size: 29)),enabled: farm!.greenhouseLevel < 3 && farm!.coins >= farm!.upgradeCost('Greenhouse')),
    _marketItem(icon: Icons.home_work_outlined,title: 'Barn · Lv ${farm!.barnLevel}/3',subtitle: 'Each level slows animal hunger loss by 6%',price: farm!.barnLevel >= 3 ? 'MAX' : '${farm!.upgradeCost('Barn')} coins',onBuy: () => _buyFarmUpgrade('Barn'),thumbnail: const Center(child: Icon(Icons.home_work_outlined, color: green, size: 29)),enabled: farm!.barnLevel < 3 && farm!.coins >= farm!.upgradeCost('Barn')),
    const SizedBox(height: 10),
    Container(padding: const EdgeInsets.all(12),decoration: BoxDecoration(color: const Color(0xFFEAF1E7),borderRadius: BorderRadius.circular(14)),child: const Text('Market purchases are saved with your farm. Seeds are consumed when planting; equipment upgrades permanently improve your farm simulation. Crop, livestock and equipment use the same illustrated thumbnail style throughout the app.',style: TextStyle(color: forest,fontSize: 11.5,fontWeight: FontWeight.w600))),
  ]));

  Widget _activityTile(String entry) {
    final parts=entry.split('|'); final msg=parts.length>1?parts.sublist(1).join('|'):entry;
    String time='Just now'; if(parts.length>1){try{time=DateFormat('d MMM · h:mm a').format(DateTime.parse(parts[0]).toUtc().add(const Duration(hours:5,minutes:30)));}catch(_){}}
    return Container(margin:const EdgeInsets.only(bottom:7),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:card,borderRadius:BorderRadius.circular(13)),child:Row(children:[const Icon(Icons.check_circle_outline,color:green,size:17),const SizedBox(width:8),Expanded(child:Text(msg,style:const TextStyle(color:ink,fontSize: 11.5))),Text(time,style:const TextStyle(color:muted,fontSize: 10.5))]));
  }

  Widget _profileStat(String label, int value, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(color: FarmPalette.mint, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Icon(icon, color: green, size: 19),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: CountText(value: value, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900))),
          Text(label, style: const TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _profilePage() => _scroll(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _heading('Farm Manager','${farm!.farmName} · $selectedCity, $selectedCountry'),
    const SizedBox(height:15),
    _cardBox(child: Column(children: [
      Container(
        width: 78,
        height: 78,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(colors: [Color(0xFFE3EDDF), Color(0xFFCFE2C8)]),
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: [BoxShadow(color: forest.withValues(alpha: .18), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: const Icon(Icons.agriculture, color: forest, size: 36),
      ),
      const SizedBox(height: 10),
      Text(farm!.farmName, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -.4)),
      const SizedBox(height: 2),
      const Text('Simulation mode · IST (UTC+05:30)', style: TextStyle(color: muted, fontSize: 13, fontWeight: FontWeight.w600)),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _profileStat('Level', farm!.level, Icons.stars_rounded)),
        const SizedBox(width: 8),
        Expanded(child: _profileStat('Coins', farm!.coins, Icons.monetization_on_rounded)),
        const SizedBox(width: 8),
        Expanded(child: _profileStat('Farm day', farm!.farmDay, Icons.wb_sunny_rounded)),
      ]),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: _renameFarm, icon: const Icon(Icons.edit_outlined), label: const Text('Rename farm')),
    ])),

    const SizedBox(height:15),_section('Simulation settings'),
    const SizedBox(height:15),_section('Sound & feel'),
    const SizedBox(height:8),
    _cardBox(child: Column(children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: FarmFx.sound,
        onChanged: (value) { setState(() {}); FarmFx.setSound(value).then((_) { if (value) FarmFx.play('tap'); }); },
        secondary: const CircleAvatar(backgroundColor: Color(0xFFE5F0E4), child: Icon(Icons.volume_up_rounded, color: forest)),
        title: const Text('Sound effects', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: const Text('Water, feed, harvest and coin sounds', style: TextStyle(fontSize: 11.5, color: muted)),
      ),
      const Divider(height: 1),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: FarmFx.haptics,
        onChanged: (value) { setState(() {}); FarmFx.setHaptics(value).then((_) { if (value) FarmFx.play('tap'); }); },
        secondary: const CircleAvatar(backgroundColor: Color(0xFFE5F0E4), child: Icon(Icons.vibration_rounded, color: forest)),
        title: const Text('Haptic feedback', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: const Text('Short vibrations on supported phones', style: TextStyle(fontSize: 11.5, color: muted)),
      ),
      const Divider(height: 1),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: Color(0xFFE5F0E4), child: Icon(Icons.school_rounded, color: forest)),
        title: const Text('Show farm guide', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: const Text('Replay the quick tour', style: TextStyle(fontSize: 11.5, color: muted)),
        trailing: const Icon(Icons.chevron_right, color: muted),
        onTap: _showGuide,
      ),
    ])),
    const SizedBox(height:15),_section('Settings & Data'),
    Padding(
      padding: const EdgeInsets.only(top: 5, bottom: 9, left: 2),
      child: Row(children: [
        const Icon(Icons.save_outlined, size: 14, color: muted),
        const SizedBox(width: 6),
        Expanded(child: Text(
          lastSavedAt == null
              ? 'Last saved: Not saved yet'
              : 'Last saved: ' + DateFormat('d MMM yyyy · h:mm a').format(lastSavedAt!.toLocal()),
          style: const TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w600),
        )),
      ]),
    ),
    _cardBox(child: Column(children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: Color(0xFFE5F0E4), child: Icon(Icons.download_rounded, color: forest)),
        title: const Text('Export Farm Backup', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: Text(
          lastBackupAt == null
              ? 'Save all farm progress to a JSON file'
              : 'Last exported: ' + DateFormat('d MMM yyyy · h:mm a').format(lastBackupAt!.toLocal()),
          style: const TextStyle(fontSize: 11.5, color: muted),
        ),
        trailing: const Icon(Icons.chevron_right, color: muted),
        onTap: _exportFarmBackup,
      ),
      const Divider(height: 1),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(backgroundColor: Color(0xFFE5F0E4), child: Icon(Icons.upload_file_rounded, color: forest)),
        title: const Text('Import Farm Backup', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        subtitle: const Text('Restore a farm from a JSON backup', style: TextStyle(fontSize: 11.5)),
        trailing: const Icon(Icons.chevron_right, color: muted),
        onTap: _importFarmBackup,
      ),
    ])),

    ListTile(leading:const Icon(Icons.schedule,color:green),title:const Text('Farm clock',style:TextStyle(fontSize: 13,fontWeight:FontWeight.w800)),subtitle:Text(DateFormat('h:mm:ss a').format(_istNow())+' IST',style:const TextStyle(fontSize: 11.5)),trailing:const Icon(Icons.check_circle,color:green)),
    ListTile(leading:const Icon(Icons.cloud,color:green),title:const Text('Weather source',style:TextStyle(fontSize: 13,fontWeight:FontWeight.w800)),subtitle:Text(weatherMessage,style:const TextStyle(fontSize: 11.5)),trailing:IconButton(onPressed:_chooseCity,icon:const Icon(Icons.edit_location_alt,color:green))),
    ListTile(leading:const Icon(Icons.restart_alt,color:green),title:const Text('Start a new farm',style:TextStyle(fontSize: 13,fontWeight:FontWeight.w800)),subtitle:const Text('Reset crops, livestock and resources',style:TextStyle(fontSize: 11.5)),onTap:_resetFarm),
    const SizedBox(height:15),_section('Achievements & bonus coins'),
    const SizedBox(height:8),
    _cardBox(child: Column(children: FarmSimulation.achievementCatalog.map((achievement) {
      final claimed = farm!.isAchievementUnlocked(achievement.id);
      return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
        Container(width: 34, height: 34, decoration: BoxDecoration(color: claimed ? const Color(0xFFE5F1E3) : const Color(0xFFF0F0E9), borderRadius: BorderRadius.circular(11)), child: Icon(claimed ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: claimed ? forest : muted, size: 18)),
        const SizedBox(width:9),
        Expanded(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(achievement.title,style:const TextStyle(color:ink,fontSize: 11.5,fontWeight:FontWeight.w900)),Text(achievement.description,style:const TextStyle(color:muted,fontSize: 10.5))])),
        Text(claimed ? 'CLAIMED' : '+${achievement.coins}',style:TextStyle(color:claimed?green:const Color(0xFFB47A24),fontSize: 11,fontWeight:FontWeight.w900)),
      ]));
    }).toList())),
    const SizedBox(height:10),const Text('Your progress is saved automatically on this device. The farm continues to advance while the app is open.',style:TextStyle(color:muted,fontSize: 11.5,height:1.5)),
  ]));

  Widget _navigation() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
        child: FarmNavBar(
          index: tab,
          onTap: (i) {
            FarmFx.play('tab');
            setState(() => tab = i);
          },
          items: const [
            NavItem(Icons.home_rounded, 'Home'),
            NavItem(Icons.grid_view_rounded, 'Farm'),
            NavItem(Icons.pets_rounded, 'Animals'),
            NavItem(Icons.agriculture_rounded, 'Crops'),
            NavItem(Icons.storefront_rounded, 'Market'),
            NavItem(Icons.insights_rounded, 'Stats'),
            NavItem(Icons.person_outline_rounded, 'Profile'),
          ],
        ),
      );

  Future<void> _waterCrop(FarmCrop crop) async {
    double litres=350;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:Text('Water ${crop.field}'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Soil moisture: ${crop.moisture.round()}%'),const SizedBox(height:12),Text('${litres.round()} litres'),Slider(value:litres,min:100,max:1200,divisions:22,label:'${litres.round()} L',onChanged:(v)=>setDialog(()=>litres=v)),Text('Tank remaining: ${farm!.waterLitres.round()} L')]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Start watering'))])));
    if(ok==true){try{farm!.water(crop,litres);FarmFx.play('water');if(mounted)setState(()=>wateringField=crop.field);await _save();_toast('Watering completed · +5 XP');await Future.delayed(const Duration(seconds:3));if(mounted)setState(()=>wateringField=null);}catch(e){_toast(e.toString());}}
  }
  void _waterFirstCrop() { if(farm!.crops.isEmpty){_toast('Plant a crop first');return;} _waterSpecific(farm!.crops.first); }
  Future<void> _waterSpecific(FarmCrop crop)=>_waterCrop(crop);

  Future<void> _waterSingleAnimal(FarmAnimal animal) async {
    if (animal.hydration >= 96) { _toast('${animal.name} has plenty of water.'); return; }
    final factor = animal.type == 'Chicken' ? 400.0 : animal.type == 'Cow' ? 22.0 : 70.0;
    final litres = math.min(((100 - animal.hydration) / factor).clamp(.05, 6.0).toDouble(), farm!.waterLitres);
    if (litres < .05) { _toast('The water tank is empty. Buy water in the Market.'); return; }
    try {
      setState(() => farm!.waterAnimal(animal, litres));
      FarmFx.play('water');
      await _save();
      _toast('${animal.name} watered · +3 XP');
    } catch (e) { _toast(e.toString()); }
  }
  Future<void> _waterAnimals(String type) async {
    final count = farm!.animals.where((a) => a.type == type).length;
    if (count == 0) { _toast('No $type animals on your farm yet.'); return; }
    final litres = type == 'Cow' ? 3.0 : type == 'Chicken' ? .25 : 1.0;
    try { farm!.waterHerd(type, litres); FarmFx.play('water'); await _save(); _toast('$count $type animals watered · +3 XP'); } catch (e) { _toast(e.toString()); }
  }

  Future<void> _feedAnimals(String type) async {
    final herd = farm!.animals.where((a) => a.type == type).toList();
    if (herd.isEmpty) { _toast('No ${type.toLowerCase()}s on your farm yet. Raise one first.'); return; }
    if (herd.every((a) => a.hunger >= 96)) { _toast('The ${type.toLowerCase()} herd is already full.'); return; }
    if (farm!.feedKg < .2) { _toast('The feed store is empty. Buy feed in the Market.'); return; }
    final lowest = herd.map((a) => a.hunger).reduce(math.min);
    final kg = math.min(((100 - lowest) / 2).clamp(.2, 20.0).toDouble(), farm!.feedKg);
    try {
      setState(() { farm!.feed(type, kg); _feedPulse++; });
      FarmFx.play('feed');
      await _save();
      _toast('$type herd fed · +3 XP');
    } catch (e) { _toast(e.toString()); }
  }
  Future<void> _refillWater() async { setState(() => tab = 4); _toast('Buy water from the Farm Market using your coins.'); }
  Future<void> _restockFeed() async { setState(() => tab = 4); _toast('Buy animal feed from the Farm Market using your coins.'); }

  Future<void> _addAnimal() async {
    String type='Cow';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Raise an animal'),content:DropdownButtonFormField<String>(value:type,items:['Cow','Chicken','Sheep','Goat'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setDialog(()=>type=v??'Cow')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Add to farm'))])));
    if(ok==true){try{farm!.buyAnimal(type);await _save();_toast('New $type purchased for your farm');}catch(e){_toast(e.toString());}}
  }

  Future<void> _addCrop({String? field}) async {
    if (farm!.crops.length >= farm!.cropFieldCapacity) {
      _toast('All ${farm!.cropFieldCapacity} crop plots are occupied. Upgrade Field Expansion to unlock more plots.');
      return;
    }
    if (field != null && farm!.crops.any((crop) => crop.field == field)) {
      _toast('$field already has a growing crop. Harvest it before replanting.');
      return;
    }
    final allCrops = FarmSimulation.seedPrices.keys.toList();
    final inStock = allCrops.where((crop) => (farm!.seeds[crop] ?? 0) > 0).toList();
    String name = inStock.isNotEmpty ? inStock.first : allCrops.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: Text(field == null ? 'Plant a crop' : 'Replant $field'),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(ctx).size.height * .52,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (field != null) const Text(
                'Choose a seed for this cleared plot. The new crop will start at 0% growth.',
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              const Text('All crops', style: TextStyle(color: forest, fontSize: 13, fontWeight: FontWeight.w900)),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: allCrops.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final crop = allCrops[index];
                    final stock = farm!.seeds[crop] ?? 0;
                    final selected = name == crop;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                      leading: _cropArtwork(crop, size: 38),
                      title: Text(crop, style: TextStyle(
                        color: stock > 0 ? forest : muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      )),
                      subtitle: Text(
                        '${FarmSimulation.cropGrowDays[crop] ?? 14} farm days · ${stock > 0 ? '$stock seeds in storage' : 'No seeds in storage'}',
                        style: const TextStyle(color: muted, fontSize: 11.5),
                      ),
                      trailing: stock > 0
                        ? Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? green : muted, size: 19)
                        : const Icon(Icons.lock_outline, color: muted, size: 17),
                      onTap: stock > 0 ? () => setDialog(() => name = crop) : null,
                    );
                  },
                ),
              ),
              if (inStock.isEmpty) const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('No seeds available. Buy a seed pack in the Market to plant a crop.', style: TextStyle(color: muted, fontSize: 12.5)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: (farm!.seeds[name] ?? 0) > 0 ? () => Navigator.pop(ctx, true) : null,
            child: const Text('Plant crop'),
          ),
        ],
      )),
    );
    if (ok == true) {
      try {
        farm!.addCrop(name, field: field);
        await _save();
        _toast('$name planted · +10 XP');
      } catch (e) {
        _toast(e.toString());
      }
    }
  }

  Future<void> _harvestAction(FarmCrop crop) async {
    if (crop.progress < 100) {
      _toast('${crop.name} is still growing · ${(100 - crop.progress).ceil()}% remaining before harvest.');
      return;
    }
    await _harvest(crop);
  }

  Future<void> _harvest(FarmCrop crop) async {
    try {
      final reward = farm!.harvest(crop);
      await _save();
      if (!mounted) return;
      FarmFx.play('harvest');
      RewardBurst.show(context, label: '+${reward.quantityKg.toStringAsFixed(1)} kg · +${reward.xp} XP', pieces: 80);
      _toast('${reward.crop} harvested · added to your produce inventory');
      setState(() {});
    } catch (e) { _toast(e.toString()); }
  }

  Future<void> _sellProduce(String crop, double quantity) async {
    try {
      final earned = farm!.sellProduce(crop, quantity);
      await _save();
      _toast('Sold ${quantity.toStringAsFixed(1)} kg of $crop · +$earned coins · +5 XP');
    } catch (e) { _toast(e.toString()); }
  }
  Future<void> _resetFarm() async {final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Start a new farm?'),content:const Text('This permanently resets your local simulation progress.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep farm')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Reset farm'))]));if(ok==true){await store.reset();final fresh=FarmSimulation()..lastTick=DateTime.now().toUtc();setState((){farm=fresh;_lastCoins=-1;history=FarmHistory();});await FarmHistory.clear();await store.save(fresh);setState(()=>tab=0);}}
  Future<void> _save() async {
    final rewards = farm!.collectAchievementRewards();
    _checkRewards();
    if (mounted) setState(() {});
    // Persist in the background so market actions never wait for storage I/O.
    unawaited(store.save(farm!).then((_) async {
      final savedAt = await store.lastSavedAt();
      if (mounted) setState(() => lastSavedAt = savedAt);
    }).catchError((_) {}));
    if (rewards.isNotEmpty) {
      _toast('Achievement unlocked: ${rewards.map((a) => a.title).join(', ')} · +${rewards.fold<int>(0, (sum, a) => sum + a.coins)} coins');
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    final lower = text.toLowerCase();
    if (lower.startsWith('not enough') || lower.contains('is empty')) FarmFx.play('error');
    quickNoticeTimer?.cancel();
    setState(() => quickNotice = text);
    quickNoticeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => quickNotice = null);
    });
  }

  Widget _quickNoticeBar() => AnimatedSize(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
    child: quickNotice == null ? const SizedBox.shrink() : Container(
      key: const ValueKey('farm-quick-notice'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: forest,
        borderRadius: BorderRadius.circular(13),
        boxShadow: [BoxShadow(color: forest.withValues(alpha: .16), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: Row(children: [
        const Icon(Icons.bolt_rounded, color: Color(0xFFFFD783), size: 17),
        const SizedBox(width: 8),
        Expanded(child: Text(quickNotice!, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800))),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(9)),
          child: Text('${farm?.coins ?? 0} coins', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 5),
        InkWell(onTap: () { quickNoticeTimer?.cancel(); setState(() => quickNotice = null); },
          child: const Icon(Icons.close, color: Colors.white70, size: 16)),
      ]),
    ),
  );
}


class _HomeFarmScenePainter extends CustomPainter {
  _HomeFarmScenePainter({required this.phase, required this.weatherCode, required this.isDay});
  final double phase;
  final int weatherCode;
  final bool isDay;

  bool get _snow => weatherCode >= 71 && weatherCode <= 86;
  bool get _rain => (weatherCode >= 51 && weatherCode <= 67) || (weatherCode >= 80 && weatherCode <= 82) || weatherCode >= 95;
  bool get _cloudy => (weatherCode >= 1 && weatherCode <= 3) || weatherCode == 45 || weatherCode == 48;
  bool get _storm => weatherCode >= 95;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 360, sy = size.height / 224;
    canvas.save();
    canvas.scale(sx, sy);

    final top = !isDay
        ? const Color(0xFF182B48)
        : _storm ? const Color(0xFF526779)
        : _snow ? const Color(0xFF9DBBCB)
        : _rain ? const Color(0xFF7899AA)
        : _cloudy ? const Color(0xFF9CB8C2)
        : const Color(0xFF83C8DF);
    final bottom = !isDay
        ? const Color(0xFF536B78)
        : _storm ? const Color(0xFF718B8D)
        : _snow ? const Color(0xFFDCE8E7)
        : _rain ? const Color(0xFFA9C4C3)
        : _cloudy ? const Color(0xFFC5D8D2)
        : const Color(0xFFD6E8C1);
    final sky = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]).createShader(const Rect.fromLTWH(0, 0, 360, 224));
    canvas.drawRect(const Rect.fromLTWH(0, 0, 360, 224), sky);

    // Atmospheric sun or moon glow.
    if (!_rain && !_snow && !_storm) {
      final sunCenter = Offset(293, 48);
      final pulse = math.sin(phase * math.pi * 2) * 2.0;
      final glow = Paint()
        ..shader = RadialGradient(colors: [
          (isDay ? const Color(0xFFFFF5C2) : const Color(0xFFB9D7F5)).withValues(alpha: .52),
          (isDay ? const Color(0xFFFFE6A0) : const Color(0xFFB9D7F5)).withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: sunCenter, radius: 43 + pulse));
      canvas.drawCircle(sunCenter, 43 + pulse, glow);
      canvas.drawCircle(sunCenter, 19 + pulse * .25, Paint()..color = isDay ? const Color(0xFFFFE9A8) : const Color(0xFFE7F0FF));
      if (isDay && !_cloudy) {
        final rays = Paint()..color = const Color(0x66FFF0B6)..strokeWidth = 2.2..strokeCap = StrokeCap.round;
        for (int i = 0; i < 12; i++) {
          final a = i * math.pi / 6 + phase * .16;
          canvas.drawLine(
            sunCenter + Offset(math.cos(a) * 26, math.sin(a) * 26),
            sunCenter + Offset(math.cos(a) * 34, math.sin(a) * 34),
            rays,
          );
        }
      }
    } else if (!isDay) {
      canvas.drawCircle(const Offset(292, 48), 17, Paint()..color = const Color(0xFFE6EFF8));
      canvas.drawCircle(const Offset(300, 41), 16, Paint()..color = top);
    }

    // Layered drifting clouds, denser during overcast and precipitation.
    final cloudCount = _storm || _rain || _snow ? 4 : _cloudy ? 5 : 2;
    for (int i = 0; i < cloudCount; i++) {
      final baseX = (i * 112.0 + 28 + phase * (_storm ? 38 : 24) * (i.isEven ? 1 : -1)) % 430 - 35;
      final y = 35.0 + (i % 3) * 20.0;
      final opacity = _cloudy || _rain || _snow || _storm ? .78 : .34;
      final cloudPaint = Paint()..color = (_storm ? const Color(0xFF52616D) : const Color(0xFFF4F7F3)).withValues(alpha: opacity);
      canvas.drawOval(Rect.fromLTWH(baseX - 4, y + 8, 74, 22), cloudPaint);
      canvas.drawCircle(Offset(baseX + 13, y + 8), 15, cloudPaint);
      canvas.drawCircle(Offset(baseX + 32, y), 21, cloudPaint);
      canvas.drawCircle(Offset(baseX + 52, y + 9), 14, cloudPaint);
      if (_storm) {
        canvas.drawOval(Rect.fromLTWH(baseX + 4, y + 22, 55, 14), Paint()..color = const Color(0xFF405260).withValues(alpha: .55));
      }
    }

    // Distant mountain silhouettes and rolling green fields.
    final far = Path()
      ..moveTo(0, 125)..quadraticBezierTo(65, 75, 125, 119)
      ..quadraticBezierTo(190, 58, 255, 117)
      ..quadraticBezierTo(310, 78, 360, 112)
      ..lineTo(360, 224)..lineTo(0, 224)..close();
    canvas.drawPath(far, Paint()..color = _snow ? const Color(0xFF8BAA9C) : const Color(0xFF719C79));
    // Snow caps on the far ridges.
    if (_snow) {
      final cap = Paint()..color = const Color(0xFFEAF2EF).withValues(alpha: .9);
      final ridge = Path()..moveTo(75, 98)..lineTo(91, 86)..lineTo(106, 100)..lineTo(98, 96)..lineTo(91, 100)..close();
      canvas.drawPath(ridge, cap);
      final ridge2 = Path()..moveTo(198, 88)..lineTo(218, 69)..lineTo(238, 91)..lineTo(225, 84)..lineTo(217, 90)..close();
      canvas.drawPath(ridge2, cap);
    }
    final near = Path()
      ..moveTo(0, 151)..quadraticBezierTo(100, 111, 180, 151)
      ..quadraticBezierTo(270, 107, 360, 146)
      ..lineTo(360, 224)..lineTo(0, 224)..close();
    canvas.drawPath(near, Paint()..color = _snow ? const Color(0xFFB9D0C1) : const Color(0xFF477A50));

    // Atmospheric depth: moving cloud shadows, distant birds and textured hills.
    _paintCloudShadows(canvas);
    _paintBirds(canvas);
    _paintHillsideDetails(canvas);

    // Red farm barn, based on the reference scene, with warm windows after sunset.
    canvas.drawOval(const Rect.fromLTWH(213, 148, 89, 13), Paint()..color = const Color(0xFF294B36).withValues(alpha: .2));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(222, 111, 66, 46), const Radius.circular(3)), Paint()..color = const Color(0xFFB94F43));
    final barnRoof = Path()..moveTo(215, 116)..lineTo(255, 86)..lineTo(295, 116)..close();
    canvas.drawPath(barnRoof, Paint()..color = const Color(0xFF713D37));
    canvas.drawLine(const Offset(222, 119), const Offset(288, 119), Paint()..color = const Color(0xFFE18A70)..strokeWidth = 2);
    canvas.drawRect(const Rect.fromLTWH(245, 129, 22, 28), Paint()..color = const Color(0xFFF0DDB9));
    canvas.drawRect(const Rect.fromLTWH(248, 132, 16, 25), Paint()..color = const Color(0xFF71483A));
    final barnDoor = Paint()..color = const Color(0xFFF4E5C9)..strokeWidth = 2;
    canvas.drawLine(const Offset(248, 133), const Offset(264, 156), barnDoor);
    canvas.drawLine(const Offset(264, 133), const Offset(248, 156), barnDoor);
    canvas.drawRect(const Rect.fromLTWH(229, 124, 9, 10), Paint()..color = !isDay ? const Color(0xFFFFD98A) : const Color(0xFF9CC9D0));
    canvas.drawRect(const Rect.fromLTWH(273, 124, 9, 10), Paint()..color = !isDay ? const Color(0xFFFFD98A) : const Color(0xFF9CC9D0));
    // A small feed silo and wind turbines establish a working farm horizon.
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(298, 119, 18, 37), const Radius.circular(7)), Paint()..color = const Color(0xFFB7C7B7));
    canvas.drawArc(const Rect.fromLTWH(298, 111, 18, 17), math.pi, math.pi, false, Paint()..color = const Color(0xFF829B8B)..style = PaintingStyle.stroke..strokeWidth = 3);
    for (final turbine in [const Offset(112, 112), const Offset(164, 103)]) {
      canvas.drawLine(Offset(turbine.dx, turbine.dy), Offset(turbine.dx, 151), Paint()..color = const Color(0xFFE7E9DB)..strokeWidth = 2);
      final angle = phase * math.pi * 2 * (turbine.dx < 130 ? 1.0 : -.72);
      for (int blade = 0; blade < 3; blade++) {
        final a = angle + blade * math.pi * 2 / 3;
        canvas.drawLine(turbine, turbine + Offset(math.cos(a) * 12, math.sin(a) * 12), Paint()..color = const Color(0xFFF1F1E4)..strokeWidth = 2.2..strokeCap = StrokeCap.round);
      }
      canvas.drawCircle(turbine, 2.4, Paint()..color = const Color(0xFF60796B));
    }

    // Orchard trees sway with stronger gust response during storms.
    for (final p in [const Offset(194, 135), const Offset(310, 139), const Offset(337, 125), const Offset(178, 146)]) {
      canvas.drawRect(Rect.fromLTWH(p.dx - 2, p.dy, 4, 13), Paint()..color = const Color(0xFF75533B));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(math.sin(phase * math.pi * 2 + p.dx) * (_rain || _storm ? .09 : .035));
      canvas.drawCircle(Offset.zero, 10, Paint()..color = const Color(0xFF315F3C));
      canvas.drawCircle(const Offset(-3, -3), 6, Paint()..color = const Color(0xFF79A95C));
      canvas.drawCircle(const Offset(4, 1), 5, Paint()..color = const Color(0xFF548B4C));
      canvas.restore();
    }

    // A reflective pond with animated ripples on the left side of the farm.
    canvas.drawOval(const Rect.fromLTWH(20, 163, 73, 28), Paint()..color = const Color(0xFF315F50));
    canvas.drawOval(const Rect.fromLTWH(23, 160, 68, 25), Paint()..color = const Color(0xFF4D9DB7));
    canvas.drawOval(const Rect.fromLTWH(29, 164, 55, 16), Paint()..color = const Color(0xFF70C5D2));
    for (int i = 0; i < 3; i++) {
      final ripple = (math.sin(phase * math.pi * 2 + i * 1.8) + 1) * 2;
      canvas.drawOval(Rect.fromCenter(center: Offset(52 + i * 7.0, 171), width: 15 + ripple, height: 2.2 + ripple * .15),
        Paint()..color = const Color(0xFFD9F4EA).withValues(alpha: .42));
    }

    // Small animated cattle in the pasture, with distinct patches and gentle grazing.
    for (int i = 0; i < 3; i++) {
      final x = 105 + i * 29.0 + math.sin(phase * math.pi * 2 + i) * 1.8;
      final y = 160 + (i.isEven ? 0 : 9) + math.sin(phase * math.pi * 2 + i * 1.4) * 1.2;
      canvas.drawOval(Rect.fromLTWH(x - 9, y - 4, 20, 11), Paint()..color = const Color(0xFFF1EBDD));
      canvas.drawOval(Rect.fromLTWH(x - 5, y - 3, 6, 5), Paint()..color = const Color(0xFF514B43));
      canvas.drawOval(Rect.fromLTWH(x + 4, y, 5, 4), Paint()..color = const Color(0xFF514B43));
      canvas.drawCircle(Offset(x + 10, y - 4), 4.2, Paint()..color = const Color(0xFFF1EBDD));
      canvas.drawCircle(Offset(x + 12, y - 3), 1, Paint()..color = const Color(0xFF354038));
      for (int leg = 0; leg < 4; leg++) {
        final lx = x - 6 + leg * 4.5;
        final step = math.sin(phase * math.pi * 4 + i + leg) * 1.2;
        canvas.drawLine(Offset(lx, y + 5), Offset(lx + step, y + 10), Paint()..color = const Color(0xFF594B3E)..strokeWidth = 1.4);
      }
    }

    // Perspective vegetable beds: rich tilled soil, furrows and individual seedlings.
    final field = Path()
      ..moveTo(111, 157)..lineTo(360, 145)..lineTo(360, 224)..lineTo(95, 224)..close();
    canvas.drawPath(field, Paint()..color = const Color(0xFF765039));
    final fieldEdge = Paint()..color = const Color(0xFFB18A5C)..strokeWidth = 2;
    canvas.drawLine(const Offset(111, 157), const Offset(360, 145), fieldEdge);
    for (int row = 0; row < 7; row++) {
      final t = row / 6;
      final y = 164 + t * 57;
      final left = 116 - t * 20;
      final right = 360.0;
      final furrow = Paint()..color = const Color(0xFF543B2D).withValues(alpha: .72)..strokeWidth = 1.5;
      canvas.drawLine(Offset(left, y), Offset(right, 150 + t * 74), furrow);
      canvas.drawLine(Offset(left, y + 3), Offset(right, 153 + t * 74), Paint()..color = const Color(0xFFB18455).withValues(alpha: .5)..strokeWidth = 1);
      for (int plant = 0; plant < 9; plant++) {
        final u = plant / 8;
        final x = left + (right - left) * u;
        final py = y + (150 + t * 74 - y) * u - 1;
        final sway = math.sin(phase * math.pi * 2 + row * .7 + plant * .9) * (_storm || _rain ? 2.3 : 1.1);
        final height = 3.5 + t * 4.2;
        final stem = Paint()..color = const Color(0xFF477A3F)..strokeWidth = 1.25..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(x, py), Offset(x + sway * .25, py - height), stem);
        canvas.drawOval(Rect.fromCenter(center: Offset(x - 2.2 + sway, py - height * .62), width: 5.8 + t * 1.5, height: 3.2 + t),
          Paint()..color = row.isEven ? const Color(0xFF83B94F) : const Color(0xFFB1C95D));
        canvas.drawOval(Rect.fromCenter(center: Offset(x + 2.1 + sway, py - height * .78), width: 5.5 + t * 1.5, height: 3 + t),
          Paint()..color = const Color(0xFF5D9B48));
        if ((row + plant) % 7 == 0) {
          canvas.drawCircle(Offset(x, py - height - 1.5), 1.3, Paint()..color = const Color(0xFFE7C65C));
        }
      }
    }
    // A blue irrigation line and a fine sprinkler spray across the planted beds.
    canvas.drawLine(const Offset(157, 170), const Offset(355, 162), Paint()..color = const Color(0xFF4A91B2)..strokeWidth = 2.2);
    canvas.drawLine(const Offset(157, 168), const Offset(355, 160), Paint()..color = const Color(0xFFB5D9DF)..strokeWidth = .7);
    canvas.drawRect(const Rect.fromLTWH(153, 163, 5, 10), Paint()..color = const Color(0xFF4384A3));
    if (_rain) {
      for (int i = 0; i < 5; i++) {
        final x = 178 + i * 31.0;
        canvas.drawLine(Offset(x, 164), Offset(x - 4, 174), Paint()..color = const Color(0xFFAEDCE8).withValues(alpha: .7)..strokeWidth = 1);
      }
    }

    // Foreground vegetation responds to wind with independent, natural sway.
    _paintForegroundGrass(canvas);
    if (!_rain && !_snow && !_storm) _paintWindParticles(canvas);

    // Rain streaks or soft drifting snow particles.
    if (_rain || _snow) {
      for (int i = 0; i < 74; i++) {
        final x = (i * 47.0 + phase * (_snow ? 18 : 110) + math.sin(i * 2.1) * 9) % 380 - 10;
        final y = (i * 31.0 + phase * (_snow ? 46 : 245)) % 235 - 8;
        if (_snow) {
          final radius = 1.2 + (i % 4) * .55;
          final flake = Paint()..color = Colors.white.withValues(alpha: .45 + (i % 3) * .15);
          canvas.drawCircle(Offset(x + math.sin(phase * 6 + i) * 5, y), radius, flake);
        } else {
          final drop = Paint()..color = const Color(0xBFEAF7FF).withValues(alpha: _storm ? .75 : .62)..strokeWidth = i % 4 == 0 ? 1.8 : 1.1..strokeCap = StrokeCap.round;
          canvas.drawLine(Offset(x, y), Offset(x - 4, y + 12 + (i % 3) * 3), drop);
        }
      }
    }

    _paintWeatherSurface(canvas);

    // A soft mist veil adds depth to rainy and snowy conditions.
    if (_rain || _snow || _cloudy) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 145, 360, 79),
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .02), Colors.white.withValues(alpha: _snow ? .22 : .08)]).createShader(const Rect.fromLTWH(0, 145, 360, 79)),
      );
    }
    canvas.restore();
  }

  void _paintCloudShadows(Canvas canvas) {
    final shadow = Paint()
      ..color = const Color(0xFF355B43).withValues(alpha: _storm ? .16 : .075)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    for (int i = 0; i < 3; i++) {
      final x = ((i * 148.0 + phase * 54) % 470) - 65;
      final y = 151.0 + i * 13;
      canvas.drawOval(Rect.fromLTWH(x, y, 92, 15), shadow);
    }
  }

  void _paintBirds(Canvas canvas) {
    if (!isDay || _rain || _snow || _storm) return;
    for (int i = 0; i < 3; i++) {
      final x = ((phase * 82 + i * 43 + 12) % 420) - 30;
      final y = 76.0 + math.sin(phase * math.pi * 4 + i) * 4 + i * 7;
      final flap = math.sin(phase * math.pi * 10 + i * 1.7) * 3.2;
      final p = Paint()..color = const Color(0xFF40545A).withValues(alpha: .62);
      canvas.drawLine(Offset(x - 5, y + flap), Offset(x, y), p..strokeWidth = 1.2..strokeCap = StrokeCap.round);
      canvas.drawLine(Offset(x, y), Offset(x + 5, y + flap), p..strokeWidth = 1.2..strokeCap = StrokeCap.round);
    }
  }

  void _paintHillsideDetails(Canvas canvas) {
    final distantTree = Paint()..color = const Color(0xFF416E50).withValues(alpha: .55);
    for (int i = 0; i < 22; i++) {
      final x = i * 18.0 - 5;
      final y = 137.0 + math.sin(i * .75) * 5;
      canvas.drawCircle(Offset(x, y), 3.5 + (i % 3), distantTree);
    }
    final contour = Paint()
      ..color = const Color(0xFFDAE4B7).withValues(alpha: .20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (int i = 0; i < 4; i++) {
      final path = Path()
        ..moveTo(-8, 159 + i * 8.0)
        ..quadraticBezierTo(100, 143 + i * 7.0, 184, 161 + i * 5.0)
        ..quadraticBezierTo(270, 143 + i * 8.0, 368, 158 + i * 7.0);
      canvas.drawPath(path, contour);
    }
  }

  void _paintForegroundGrass(Canvas canvas) {
    final stem = Paint()..strokeWidth = 1.25..strokeCap = StrokeCap.round;
    for (int i = 0; i < 58; i++) {
      final x = i * 6.5 - 8;
      final baseY = 219.0 - (i % 5) * 2.0;
      final height = 5.0 + (i % 4) * 2.0;
      final sway = math.sin(phase * math.pi * 2 + i * .63) * (_storm || _rain ? 4.2 : 2.0);
      stem.color = (i.isEven ? const Color(0xFF315D38) : const Color(0xFF9AB866)).withValues(alpha: .78);
      canvas.drawLine(Offset(x, baseY), Offset(x + sway, baseY - height), stem);
    }
  }

  void _paintWindParticles(Canvas canvas) {
    final dust = Paint()..strokeWidth = 1.4..strokeCap = StrokeCap.round;
    for (int i = 0; i < 15; i++) {
      final x = (i * 31.0 + phase * 95) % 390 - 12;
      final y = 157.0 + (i * 17.0) % 56 + math.sin(phase * 6 + i) * 3;
      dust.color = const Color(0xFFFFF4C7).withValues(alpha: .28 + (i % 3) * .08);
      canvas.drawLine(Offset(x, y), Offset(x + 3, y - 1), dust);
    }
  }

  void _paintWeatherSurface(Canvas canvas) {
    if (_rain || _storm) {
      final puddle = Paint()..color = const Color(0xFFB9DCE0).withValues(alpha: .23);
      for (int i = 0; i < 5; i++) {
        final x = 26.0 + i * 73;
        final y = 207.0 + (i % 2) * 7;
        final pulse = (math.sin(phase * math.pi * 2 + i) + 1) * 2.0;
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 15 + pulse * 2, height: 2.5 + pulse * .25), puddle);
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 23 + pulse * 3, height: 5 + pulse), Paint()
          ..color = const Color(0xFFDBF3F4).withValues(alpha: .16)
          ..style = PaintingStyle.stroke..strokeWidth = .7);
      }
    } else if (_snow) {
      final drift = Paint()..color = const Color(0xFFEAF4F2).withValues(alpha: .65);
      final path = Path()
        ..moveTo(0, 213)..quadraticBezierTo(90, 204, 174, 214)
        ..quadraticBezierTo(270, 203, 360, 212)..lineTo(360, 224)..lineTo(0, 224)..close();
      canvas.drawPath(path, drift);
    } else if (isDay) {
      final light = Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFF4CE).withValues(alpha: .12), Colors.transparent])
            .createShader(Rect.fromCircle(center: const Offset(92, 170), radius: 90));
      canvas.drawCircle(const Offset(92, 170), 90, light);
    }
  }

  @override
  bool shouldRepaint(covariant _HomeFarmScenePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.weatherCode != weatherCode || oldDelegate.isDay != isDay;
}

class _FarmMapPainter extends CustomPainter {
  _FarmMapPainter({required this.selected,required this.phase});
  final String selected;
  final double phase;
  final _road=Paint()..color=const Color(0xFFB9A985);
  final _edge=Paint()..color=const Color(0xFF526F48);
  final _soil=Paint()..color=const Color(0xFF806449);
  final _leaf=Paint()..color=const Color(0xFF4C8A4E);
  final _lightLeaf=Paint()..color=const Color(0xFF79A95C);
  final _water=Paint()..color=const Color(0xFF69B7C7);
  final _white=Paint()..color=const Color(0xFFF4F0DF);
  final _roof=Paint()..color=const Color(0xFFB85F48);
  final _shadow=Paint()..color=const Color(0x330D2A18);
  @override
  void paint(Canvas canvas,Size size){
    final sx=size.width/360, sy=size.height/330;
    canvas.save();canvas.scale(sx,sy);
    final bg=Paint()..shader=const LinearGradient(colors:[Color(0xFF9EBB79),Color(0xFF83A967),Color(0xFF72985D)],begin:Alignment.topLeft,end:Alignment.bottomRight).createShader(const Rect.fromLTWH(0,0,360,330));
    canvas.drawRect(const Rect.fromLTWH(0,0,360,330),bg);
    // Perimeter paths and farm lanes.
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(5,5,350,320),const Radius.circular(17)),Paint()..color=const Color(0xFF688D55)..style=PaintingStyle.stroke..strokeWidth=3);
    canvas.drawRect(const Rect.fromLTWH(0,151,360,23),_road);
    canvas.drawRect(const Rect.fromLTWH(165,0,23,330),_road);
    canvas.drawRect(const Rect.fromLTWH(0,151,360,3),Paint()..color=const Color(0xFFD8C9A7));
    // Farmhouse compound.
    _plot(canvas,const Rect.fromLTWH(24,22,126,111),'Farmhouse');
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(46,43,80,65),const Radius.circular(5)),_white);
    canvas.drawRect(const Rect.fromLTWH(52,47,68,55),Paint()..color=const Color(0xFFE5D8B8));
    final roof=Path()..moveTo(47,62)..lineTo(86,31)..lineTo(125,62)..lineTo(125,67)..lineTo(47,67)..close();canvas.drawPath(roof,_roof);
    // Recessed windows, roof highlight and a cast shadow give the farmhouse depth.
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(49,47,74,57),const Radius.circular(2)),Paint()..color=const Color(0x22704D35));
    canvas.drawRect(const Rect.fromLTWH(57,73,14,13),Paint()..color=const Color(0xFF8FC4C9));
    canvas.drawRect(const Rect.fromLTWH(103,73,13,13),Paint()..color=const Color(0xFF8FC4C9));
    canvas.drawLine(const Offset(48,61),const Offset(86,31),Paint()..color=const Color(0xFFD98B6A)..strokeWidth=2);
    canvas.drawRect(const Rect.fromLTWH(48,66,78,3),Paint()..color=const Color(0xFF8F483B));
    canvas.drawRect(const Rect.fromLTWH(80,78,13,24),Paint()..color=const Color(0xFF79533B));
    _tree(canvas,32,37);_tree(canvas,139,42);_tree(canvas,35,117);_tree(canvas,139,119);
    // Water reservoir.
    _plot(canvas,const Rect.fromLTWH(207,20,128,105),'Water Tank');
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(221,35,99,37),const Radius.circular(13)),_water);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(221,80,99,28),const Radius.circular(10)),Paint()..color=const Color(0xFF4E9EAE));
    for(int i=0;i<5;i++){final ripple=math.sin(phase*math.pi*2+i*.8)*3.8;canvas.drawLine(Offset(230+i*18,42+ripple),Offset(230+i*18,64-ripple),Paint()..color=const Color(0x668DE0E8)..strokeWidth=2);}
    for(int i=0;i<3;i++){final x=232+(phase*55+i*39)%78;canvas.drawLine(Offset(x,53),Offset(x+12,53),Paint()..color=const Color(0x66E4FAF5)..strokeWidth=2);}
    // Crop beds with furrows and individual plants.
    _plot(canvas,const Rect.fromLTWH(18,188,145,112),'Tomato Field');
    _cropRows(canvas,const Rect.fromLTWH(27,198,127,92),rows:7,plants:12,kind:0);
    _plot(canvas,const Rect.fromLTWH(198,188,145,112),'Vegetable Field');
    _cropRows(canvas,const Rect.fromLTWH(207,198,127,92),rows:7,plants:12,kind:1);
    // Animal paddock and barn.
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18,138,132,10),const Radius.circular(4)),Paint()..color=const Color(0xFFDAE3BD));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(207,138,130,10),const Radius.circular(4)),Paint()..color=const Color(0xFFDAE3BD));
    // Corn rows near top-right margin.
    _plot(canvas,const Rect.fromLTWH(207,176,136,12),'Corn Field');
    for(int i=0;i<7;i++){final x=214.0+i*18;canvas.drawLine(Offset(x,177),Offset(x,187),Paint()..color=const Color(0xFF5C8C3E)..strokeWidth=3);canvas.drawOval(Rect.fromCenter(center:Offset(x-3,180),width:7,height:3),_lightLeaf);canvas.drawOval(Rect.fromCenter(center:Offset(x+3,184),width:7,height:3),_leaf);}
    // Barn/paddock on left-bottom edge.
    _plot(canvas,const Rect.fromLTWH(18,126,145,20),'Animal Area');
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(27,127,55,17),const Radius.circular(3)),Paint()..color=const Color(0xFFB75C45));
    // Moving livestock: clear, readable silhouettes that walk around the paddock.
    final cowX=88+(phase*46)%48;
    _drawCow(canvas, cowX, 136, math.sin(phase*math.pi*8)*1.4);
    final secondX=143-((phase*38)%43);
    _drawCow(canvas, secondX, 136, math.sin(phase*math.pi*8+1.4)*1.4, scale:.72);
    final chickenX=92+((phase*62+22)%48);
    _drawChicken(canvas,chickenX,141,math.sin(phase*math.pi*10)*1.1);
    // Storage shed and silo.
    _plot(canvas,const Rect.fromLTWH(207,126,136,20),'Storage');
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(218,125,42,20),const Radius.circular(3)),Paint()..color=const Color(0xFFD7C69F));
    canvas.drawCircle(const Offset(293,135),9,Paint()..color=const Color(0xFFDFD5B9));
    // Decorative orchard trees.
    for(int i=0;i<4;i++){_tree(canvas,202+i*39,126,r:7);}
    // Highlight selected map parcel.
    final rects={'Farmhouse':const Rect.fromLTWH(24,22,126,111),'Water Tank':const Rect.fromLTWH(207,20,128,105),'Tomato Field':const Rect.fromLTWH(18,188,145,112),'Vegetable Field':const Rect.fromLTWH(198,188,145,112),'Corn Field':const Rect.fromLTWH(207,176,136,12),'Animal Area':const Rect.fromLTWH(18,126,145,20),'Storage':const Rect.fromLTWH(207,126,136,20)};
    if(rects.containsKey(selected)){final r=rects[selected]!;canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(3),const Radius.circular(9)),Paint()..color=Colors.white..style=PaintingStyle.stroke..strokeWidth=3);}
    canvas.restore();
  }
  void _drawCow(Canvas c,double x,double y,double step,{double scale=1}) {
    final bob=math.cos(step*2.2)*.65;
    c.drawOval(Rect.fromCenter(center:Offset(x,y+7*scale),width:22*scale,height:5*scale),Paint()..color=const Color(0x440D2A18));
    c.save(); c.translate(x,y-bob); c.scale(scale);
    final body=Paint()..color=const Color(0xFFF4EBDD);
    c.drawOval(const Rect.fromLTWH(-10,-5,20,11),body);
    c.drawOval(const Rect.fromLTWH(-5,-5,6,5),Paint()..color=const Color(0xFF5B5148));
    c.drawOval(const Rect.fromLTWH(2,-1,5,4),Paint()..color=const Color(0xFF5B5148));
    c.drawCircle(Offset(9,-1+math.sin(step)*.45),4.2,Paint()..color=const Color(0xFFE9D9C7));
    c.drawCircle(Offset(11,-2+math.sin(step)*.45),.7,Paint()..color=ink);
    c.drawCircle(const Offset(7,-5),1.8,Paint()..color=const Color(0xFFE9D9C7));
    final tail=Paint()..color=const Color(0xFF5D5146)..strokeWidth=1.25..strokeCap=StrokeCap.round;
    final tailX=-12+math.sin(step*1.7)*2;
    c.drawLine(const Offset(-9,-1),Offset(tailX,-5+math.cos(step*1.7)*2),tail);
    c.drawCircle(Offset(tailX,-5+math.cos(step*1.7)*2),1.2,Paint()..color=const Color(0xFF5D5146));
    final legs=Paint()..color=const Color(0xFF5D5146)..strokeWidth=1.5..strokeCap=StrokeCap.round;
    for(int i=0;i<4;i++){
      final lx=-6+i*4.0;
      final gait=math.sin(step*2.4+(i.isEven?0:math.pi));
      c.drawLine(Offset(lx,4),Offset(lx+gait*1.5,8+math.max(0,-gait)*.8),legs);
    }
    c.restore();
  }
  void _drawChicken(Canvas c,double x,double y,double step){
    final peck=(math.sin(step*1.4)+1)*.5;
    c.drawOval(Rect.fromCenter(center:Offset(x,y+4),width:10,height:3),Paint()..color=const Color(0x330D2A18));
    c.save();c.translate(x,y+math.sin(step*2)*.6);
    c.drawOval(Rect.fromCenter(center:Offset.zero,width:8,height:6),Paint()..color=const Color(0xFFFFF5D9));
    c.drawCircle(Offset(4, -2+peck*1.4),2.5,Paint()..color=const Color(0xFFFFF5D9));
    c.drawCircle(Offset(6,-2+peck*1.4),.7,Paint()..color=ink);
    c.drawCircle(Offset(4,-5+peck*1.4),1.3,Paint()..color=const Color(0xFFC95B45));
    c.drawLine(Offset(6,-1+peck*1.4),Offset(8,-.5+peck*1.4),Paint()..color=const Color(0xFFCE8C37)..strokeWidth=1.2);
    final leg=Paint()..color=const Color(0xFFB87938)..strokeWidth=1;
    c.drawLine(Offset(-1,2),Offset(-1+math.sin(step*3),5),leg);
    c.drawLine(Offset(2,2),Offset(2-math.sin(step*3),5),leg);
    c.restore();
  }
  void _plot(Canvas c,Rect r,String zone){c.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(0,3)),const Radius.circular(8)),_shadow);c.drawRRect(RRect.fromRectAndRadius(r,const Radius.circular(8)),_edge);c.drawRRect(RRect.fromRectAndRadius(r.deflate(3),const Radius.circular(6)),_soil);}
  void _cropRows(Canvas c,Rect r,{required int rows,required int plants,required int kind}){
    final furrow=Paint()..color=const Color(0xFFB99A70)..strokeWidth=1.5;
    final stem=Paint()..color=const Color(0xFF416F3B)..strokeWidth=1.3..strokeCap=StrokeCap.round;
    final fruit=Paint()..color=const Color(0xFFD95F48);
    // Subtle alternating soil highlights create a raised-bed, isometric feel.
    for(int band=0;band<rows;band++){
      final yy=r.top+7+band*(r.height-14)/(rows-1);
      c.drawLine(Offset(r.left+3,yy+4),Offset(r.right-3,yy+4),Paint()
        ..color=const Color(0x33704E31)..strokeWidth=3..strokeCap=StrokeCap.round);
    }
    for(int row=0;row<rows;row++){
      final y=r.top+7+row*(r.height-14)/(rows-1);
      c.drawLine(Offset(r.left+2,y+3),Offset(r.right-2,y+3),furrow);
      for(int col=0;col<plants;col++){
        final x=r.left+7+col*(r.width-14)/(plants-1);
        final sway=math.sin(phase*math.pi*2+row*.8+col*.22)*2.7;
        final center=Offset(x+sway,y);
        c.drawLine(Offset(x+sway,y+3),Offset(x+sway,y-2),stem);
        if(kind==0){
          c.drawOval(Rect.fromCenter(center:Offset(x-2+sway,y-1),width:5,height:3),_leaf);
          c.drawOval(Rect.fromCenter(center:Offset(x+2+sway,y-2),width:5,height:3),_lightLeaf);
          c.drawCircle(Offset(x+1+sway,y+1),1.8,fruit);
        } else {
          c.drawOval(Rect.fromCenter(center:Offset(x-2,y-1),width:6,height:3.5),_lightLeaf);
          c.drawOval(Rect.fromCenter(center:Offset(x+2,y-2),width:6,height:3.5),_leaf);
          c.drawOval(Rect.fromCenter(center:Offset(x+sway,y-4),width:3,height:5),_lightLeaf);
        }
      }
    }
    c.drawRRect(RRect.fromRectAndRadius(r.deflate(1),const Radius.circular(4)),Paint()..color=const Color(0x55E7D8B7)..style=PaintingStyle.stroke..strokeWidth=1);
  }
  void _tree(Canvas c,double x,double y,{double r=8}){
    final sway=math.sin(phase*math.pi*2+x*.07)*.055;
    c.drawOval(Rect.fromCenter(center:Offset(x+2,y+r*.72),width:r*2.1,height:r*.62),_shadow);
    c.drawRect(Rect.fromLTWH(x-1.6,y,3.2,r*1.45),Paint()..color=const Color(0xFF76533A));
    c.save();
    c.translate(x,y);
    c.rotate(sway);
    c.drawCircle(Offset.zero,r,_edge);
    c.drawCircle(Offset(-r*.34,-r*.23),r*.72,_lightLeaf);
    c.drawCircle(Offset(r*.34,-r*.18),r*.64,Paint()..color=const Color(0xFF5F984F));
    c.drawCircle(Offset(r*.05,r*.28),r*.58,Paint()..color=const Color(0xFF3F7846));
    for(int i=0;i<5;i++){
      final lx=math.sin(i*2.4)*r*.55;
      final ly=math.cos(i*1.8)*r*.45;
      c.drawCircle(Offset(lx,ly),r*.11,Paint()..color=const Color(0xFFB2C96B).withValues(alpha:.8));
    }
    c.restore();
  }
  @override
  bool shouldRepaint(covariant _FarmMapPainter old)=>old.selected!=selected||old.phase!=phase;
}

class _PlanTask {
  const _PlanTask(this.id, this.icon, this.color, this.title, this.subtitle, this.action, this.onTap);

  final String id;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String? action;
  final VoidCallback? onTap;
}
