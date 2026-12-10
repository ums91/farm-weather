import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/farm_weather.dart';
import '../services/weather_service.dart';
import '../widgets/farm_landscape.dart';
import '../widgets/forecast_card.dart';
import '../widgets/metric_card.dart';

const ink = Color(0xFF26382E);
const muted = Color(0xFF7C887E);
const green = Color(0xFF315B43);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _service = WeatherService();
  final _search = TextEditingController();
  FarmWeather? _weather;
  LocationResult? _currentLocation;
  bool _loading = false;
  String? _error;
  bool _showSearch = false;
  final _scrollController = ScrollController();
  final _overviewKey = GlobalKey();
  final _forecastKey = GlobalKey();
  final _insightsKey = GlobalKey();
  String _activeSection = 'Overview';

  void _navigateTo(String section, GlobalKey key) {
    setState(() => _activeSection = section);
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut, alignment: 0.04);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadDefaultWeather();
  }

  Future<void> _loadDefaultWeather() async {
    setState(() { _loading = true; _error = null; });
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString('farm_weather_location_name');
      final savedCountry = prefs.getString('farm_weather_location_country') ?? '';
      final savedAdmin1 = prefs.getString('farm_weather_location_admin1') ?? '';
      final savedLatitude = prefs.getDouble('farm_weather_location_latitude');
      final savedLongitude = prefs.getDouble('farm_weather_location_longitude');

      LocationResult location;
      if (savedName != null && savedLatitude != null && savedLongitude != null) {
        location = LocationResult(name: savedName, country: savedCountry,
          admin1: savedAdmin1, latitude: savedLatitude, longitude: savedLongitude);
      } else {
        final locations = await _service.searchLocations('Srinagar');
        if (locations.isEmpty) throw Exception('Could not find Srinagar. Please choose a location.');
        location = locations.firstWhere((item) => item.name.toLowerCase() == 'srinagar',
          orElse: () => locations.first);
      }
      final result = await _service.fetchWeather(location);
      if (!mounted) return;
      setState(() { _currentLocation = location; _weather = result; _loading = false; });
      await _saveLocation(location);
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  Future<void> _saveLocation(LocationResult location) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('farm_weather_location_name', location.name);
    await prefs.setString('farm_weather_location_country', location.country);
    await prefs.setString('farm_weather_location_admin1', location.admin1);
    await prefs.setDouble('farm_weather_location_latitude', location.latitude);
    await prefs.setDouble('farm_weather_location_longitude', location.longitude);
  }

  @override
  void dispose() {
    _search.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _searchLocation() async {
    final query = _search.text.trim();
    if (query.isEmpty) return;
    setState(() { _loading = true; _error = null; });
    try {
      final locations = await _service.searchLocations(query);
      if (locations.isEmpty) throw Exception('No matching places found. Try a nearby town or city.');
      final location = locations.first;
      final result = await _service.fetchWeather(location);
      if (!mounted) return;
      setState(() { _currentLocation = location; _weather = result; _loading = false; _showSearch = false; });
      await _saveLocation(location);
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 1000;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(children: [
              _header(compact),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(compact ? 16 : 34, 22, compact ? 16 : 34, 36),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!compact) KeyedSubtree(key: _overviewKey, child: _intro(compact)),
                    if (_showSearch) _searchBox(),
                    if (_error != null) _errorBox(),
                    if (_loading) const LinearProgressIndicator(minHeight: 2, color: green),
                    const SizedBox(height: 20),
                    if (_weather == null) _emptyState(compact) else _dashboard(compact),
                    const SizedBox(height: 28),
                    _footer(),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _header(bool compact) => Container(
    padding: EdgeInsets.symmetric(horizontal: compact ? 17 : 34, vertical: 16),
    decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE8EDE4)))),
    child: Row(children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(13)),
        child: const Icon(Icons.eco_rounded, color: Colors.white, size: 23)),
      const SizedBox(width: 11),
      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('FarmWeather', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -.4)),
        Text('FIELD CONDITIONS', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
      ]),
      const Spacer(),
      if (!compact) Row(children: [
        _NavLabel(label: 'Overview', active: _activeSection == 'Overview', onTap: () => _navigateTo('Overview', _overviewKey)),
        const SizedBox(width: 12),
        _NavLabel(label: 'Forecast', active: _activeSection == 'Forecast', onTap: () => _navigateTo('Forecast', _forecastKey)),
        const SizedBox(width: 12),
        _NavLabel(label: 'Farm insights', active: _activeSection == 'Farm insights', onTap: () => _navigateTo('Farm insights', _insightsKey)),
      ]) else PopupMenuButton<String>(
        tooltip: 'Navigate',
        icon: const Icon(Icons.menu_rounded, color: green),
        onSelected: (value) {
          if (value == 'Overview') _navigateTo(value, _overviewKey);
          if (value == 'Forecast') _navigateTo(value, _forecastKey);
          if (value == 'Farm insights') _navigateTo(value, _insightsKey);
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'Overview', child: Text('Overview')),
          PopupMenuItem(value: 'Forecast', child: Text('Forecast')),
          PopupMenuItem(value: 'Farm insights', child: Text('Farm insights')),
        ],
      ),
      const SizedBox(width: 18),
      OutlinedButton.icon(
        onPressed: () => setState(() => _showSearch = !_showSearch),
        icon: const Icon(Icons.add_location_alt_outlined, size: 16),
        label: Text(compact ? 'Farm' : 'Choose farm'),
        style: OutlinedButton.styleFrom(foregroundColor: green, side: const BorderSide(color: Color(0xFFD6E0D4))),
      ),
    ]),
  );

  Widget _intro(bool compact) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(DateFormat('EEEE, d MMMM yyyy').format(DateTime.now()).toUpperCase(),
        style: const TextStyle(color: muted, fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      Text(_weather == null ? 'Your farm, at a glance' : _weather!.location,
        style: TextStyle(color: ink, fontSize: compact ? 25 : 31, fontWeight: FontWeight.w900, letterSpacing: -1)),
      const SizedBox(height: 4),
      Text(_weather == null ? 'Local weather, made useful for the field.' : '${_weather!.country}  ·  Live local conditions',
        style: const TextStyle(color: muted, fontSize: 13)),
    ])),
    if (!compact && _weather != null) _livePill(),
  ]);

  Widget _livePill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: const Color(0xFFEAF4EA), borderRadius: BorderRadius.circular(30)),
    child: const Row(children: [
      Icon(Icons.circle, size: 7, color: Color(0xFF4D9A60)),
      SizedBox(width: 7),
      Text('LIVE WEATHER', style: TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
    ]),
  );

  Widget _searchBox() => Container(
    margin: const EdgeInsets.only(top: 18),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE4EADF))),
    child: LayoutBuilder(builder: (context, constraints) {
      final narrow = constraints.maxWidth < 520;
      final field = TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _searchLocation(),
        decoration: const InputDecoration(
          hintText: 'Search a farm location, town or city',
          border: InputBorder.none, isDense: true,
        ),
      );
      final action = FilledButton.icon(onPressed: _loading ? null : _searchLocation,
        icon: const Icon(Icons.search, size: 17),
        style: FilledButton.styleFrom(backgroundColor: green), label: const Text('Find weather'));
      if (narrow) return Column(children: [field, SizedBox(width: double.infinity, child: action)]);
      return Row(children: [const Icon(Icons.search, color: muted), const SizedBox(width: 8), Expanded(child: field), const SizedBox(width: 8), action]);
    }),
  );

  Widget _errorBox() => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFFFFF1EC), borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      const Icon(Icons.info_outline, color: Color(0xFFB65B42), size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(_error!, style: const TextStyle(color: Color(0xFF8E4938), fontSize: 12))),
      TextButton(onPressed: _loading ? null : (_weather == null ? _loadDefaultWeather : _searchLocation), child: const Text('Retry')),
    ]),
  );

  Widget _emptyState(bool compact) => Column(children: [
    FarmLandscape(isDay: true, weatherCode: 1),
    const SizedBox(height: 18),
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE8EDE4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Start with your farm location', style: TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 7),
        const Text('Search for a town or city to load live conditions and a 7-day forecast. The landscape above is an illustrative preview.',
          style: TextStyle(color: muted, fontSize: 13, height: 1.5)),
        const SizedBox(height: 15),
        FilledButton.icon(
          onPressed: () => setState(() => _showSearch = true),
          icon: const Icon(Icons.location_searching, size: 17),
          label: const Text('Choose farm location'),
          style: FilledButton.styleFrom(backgroundColor: green, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
        ),
      ]),
    ),
  ]);

  Widget _dashboard(bool compact) {
    final w = _weather!;
    final metrics = [
      MetricCard(title: 'TEMPERATURE', value: '${w.temperature.round()}°C', subtitle: 'Feels like ${w.feelsLike.round()}°', icon: Icons.wb_sunny_outlined, tint: const Color(0xFFD5A33F)),
      MetricCard(title: 'HUMIDITY', value: '${w.humidity}%', subtitle: 'Relative humidity', icon: Icons.water_drop_outlined, tint: const Color(0xFF4F91B0)),
      MetricCard(title: 'WIND', value: '${w.windSpeed.round()} km/h', subtitle: _direction(w.windDirection), icon: Icons.air_rounded, tint: const Color(0xFF6E8E78)),
      MetricCard(title: 'RAIN CHANCE', value: '${w.daily.isEmpty ? 0 : w.daily.first.rainChance}%', subtitle: 'Today forecast', icon: Icons.cloud_outlined, tint: const Color(0xFF729EB2)),
    ];
    if (compact) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _mobileWeatherHero(w),
        const SizedBox(height: 18),
        Container(
          key: const ValueKey('today-conditions'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFEFA),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFEDEDE4)),
            boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 20, offset: Offset(0, 7))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text("Today's conditions", style: TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.4))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFEAF3E9), borderRadius: BorderRadius.circular(20)), child: const Row(children: [Icon(Icons.circle, color: Color(0xFF5B9B69), size: 6), SizedBox(width: 5), Text('Live', style: TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.w800))])),
            ]),
            const SizedBox(height: 5),
            Text("${DateFormat('EEE, d MMM').format(DateTime.now())} · ${w.condition} and local field conditions.", style: const TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 17),
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 11, mainAxisSpacing: 11,
              childAspectRatio: 1.28,
              children: metrics,
            ),
          ]),
        ),
        const SizedBox(height: 24),
        _forecastSection(w, compact),
        const SizedBox(height: 18),
        KeyedSubtree(key: _insightsKey, child: _fieldNote(w)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 5, child: _currentWeather(w)),
        const SizedBox(width: 16),
        Expanded(flex: 7, child: FarmLandscape(isDay: w.isDay, weatherCode: w.weatherCode, height: 285)),
      ]),
      const SizedBox(height: 16),
      GridView.count(
        crossAxisCount: 4, shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.55,
        children: metrics,
      ),
      const SizedBox(height: 25),
      _forecastSection(w, compact),
      const SizedBox(height: 18),
      KeyedSubtree(key: _insightsKey, child: _fieldNote(w)),
    ]);
  }

  Widget _mobileWeatherHero(FarmWeather w) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: SizedBox(
      height: 365,
      child: Stack(fit: StackFit.expand, children: [
        FarmLandscape(isDay: w.isDay, weatherCode: w.weatherCode, height: 365, borderRadius: 0, showTag: false),
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.center,
          colors: [Colors.white.withValues(alpha: .34), Colors.transparent],
        ))),
        Positioned(left: 15, right: 15, top: 15, child: Row(children: [
          _heroAction(Icons.arrow_back_rounded, 'Overview', () => _navigateTo('Overview', _overviewKey)),
          const Spacer(),
          InkWell(
            onTap: () => setState(() => _showSearch = !_showSearch),
            borderRadius: BorderRadius.circular(30),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 190),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .94), borderRadius: BorderRadius.circular(30)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.location_on, color: green, size: 15),
                const SizedBox(width: 5),
                Flexible(child: Text('${w.location} Farm', overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
          const Spacer(),
          _heroAction(Icons.refresh_rounded, 'Refresh weather', _refreshWeather),
        ])),
        Positioned(left: 22, top: 83, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${w.temperature.round()}°', style: const TextStyle(color: Color(0xFF17362D), fontSize: 62, height: 1, fontWeight: FontWeight.w900, letterSpacing: -4, shadows: [Shadow(color: Colors.white70, blurRadius: 10)])),
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('°C', style: const TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w700))),
          ]),
          Text(w.condition, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800, shadows: [Shadow(color: Colors.white70, blurRadius: 8)])),
        ])),
        Positioned(left: 16, right: 16, bottom: 16, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .88), borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _sceneWeatherIcon(Icons.wb_sunny_outlined, 'Sunny'),
            _sceneWeatherIcon(Icons.cloud_outlined, 'Clouds'),
            _sceneWeatherIcon(Icons.air_rounded, 'Breeze'),
            _sceneWeatherIcon(Icons.water_drop_outlined, 'Rain'),
          ]),
        )),
      ]),
    ),
  );

  Widget _heroAction(IconData icon, String tooltip, VoidCallback action) => Material(
    color: Colors.white.withValues(alpha: .94), shape: const CircleBorder(),
    child: IconButton(onPressed: action, tooltip: tooltip, icon: Icon(icon, color: ink, size: 19), visualDensity: VisualDensity.compact),
  );

  Widget _sceneWeatherIcon(IconData icon, String label) => Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, color: green, size: 18), const SizedBox(height: 3),
    Text(label, style: const TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w600)),
  ]);

  Future<void> _refreshWeather() async {
    if (_weather == null || _loading) return;
    setState(() { _loading = true; _error = null; });
    try {
      final location = _currentLocation;
      if (location == null) throw Exception('Farm location is unavailable. Please choose it again.');
      final result = await _service.fetchWeather(location);
      if (!mounted) return;
      setState(() { _weather = result; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  Widget _forecastSection(FarmWeather w, bool compact) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      KeyedSubtree(key: _forecastKey, child: Row(children: [
        const Expanded(child: Text('7-day outlook', style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w900))),
        const Text('Temperature · Rain chance', style: TextStyle(color: muted, fontSize: 11)),
      ])),
      const SizedBox(height: 13),
      SizedBox(height: 160, child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: w.daily.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (_, i) => ForecastCard(forecast: w.daily[i], isToday: i == 0),
      )),
    ],
  );

  Widget _currentWeather(FarmWeather w) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: const Color(0xFF244C3A),
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(colors: [Color(0xFF244C3A), Color(0xFF3E6A4D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('CURRENT CONDITIONS', style: TextStyle(color: Color(0xFFC4D6C4), fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
      const SizedBox(height: 17),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${w.temperature.round()}°', style: const TextStyle(color: Colors.white, fontSize: 62, height: 1, fontWeight: FontWeight.w300, letterSpacing: -3)),
        const SizedBox(width: 10),
        Padding(padding: const EdgeInsets.only(top: 7), child: Icon(weatherIcon(w.weatherCode), color: const Color(0xFFF5D58C), size: 32)),
      ]),
      const SizedBox(height: 8),
      Text(w.condition, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text('Feels like ${w.feelsLike.round()}°C', style: const TextStyle(color: Color(0xFFD0DED1), fontSize: 12)),
      const SizedBox(height: 12),
      const Divider(color: Color(0x557FA18A)),
      Row(children: [
        const Icon(Icons.update, color: Color(0xFFC4D6C4), size: 14),
        const SizedBox(width: 6),
        const Text('Updated just now', style: TextStyle(color: Color(0xFFD0DED1), fontSize: 10)),
        const Spacer(),
        IconButton(
          tooltip: 'Refresh weather',
          onPressed: () async {
            await _refreshWeather();
          },
          icon: const Icon(Icons.refresh, color: Colors.white, size: 19),
          visualDensity: VisualDensity.compact,
        ),
      ]),
    ]),
  );

  Widget _fieldNote(FarmWeather w) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: const Color(0xFFEAF0E6), borderRadius: BorderRadius.circular(18)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.spa_outlined, color: green, size: 22),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Field note', style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 4),
        Text(_fieldRecommendation(w),
          style: const TextStyle(color: Color(0xFF617164), fontSize: 12, height: 1.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _insightChip(Icons.water_drop_outlined, '${w.humidity}% humidity'),
          _insightChip(Icons.air_rounded, '${w.windSpeed.round()} km/h wind'),
          _insightChip(Icons.thermostat_outlined, '${w.temperature.round()}°C now'),
        ]),
      ])),
    ]),
  );

  String _fieldRecommendation(FarmWeather w) {
    if (w.rainfallMm >= 0.2) return 'Rain is currently being recorded (${w.rainfallMm.toStringAsFixed(1)} mm). Check field drainage and avoid unnecessary irrigation until conditions are reassessed.';
    if (w.precipitationProbability >= 60) return 'There is a ${w.precipitationProbability}% chance of rain today. Check field drainage and adjust irrigation plans accordingly.';
    if (w.windSpeed >= 25) return 'Winds are elevated at ${w.windSpeed.round()} km/h. Consider postponing spraying and other wind-sensitive field work.';
    if (w.temperature >= 32) return 'High temperatures can increase crop water demand. Monitor soil moisture and plan field work during cooler hours.';
    if (w.temperature <= 2) return 'Near-freezing conditions are reported. Check frost-sensitive crops and exposed irrigation lines.';
    return 'Conditions are ${w.condition.toLowerCase()} with ${w.humidity}% relative humidity. Use local soil moisture and crop stage to guide irrigation and field work.';
  }

  Widget _insightChip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .75), borderRadius: BorderRadius.circular(30)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: green), const SizedBox(width: 6), Text(label, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w600))]),
  );

  Widget _footer() => const Center(child: Text('Weather data provided by Open-Meteo · FarmWeather',
    style: TextStyle(color: Color(0xFF9AA39A), fontSize: 10)));

  String _direction(int degrees) {
    const directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return 'From ${directions[((degrees + 22.5) ~/ 45) % 8]}';
  }
}

class _NavLabel extends StatelessWidget {
  const _NavLabel({required this.label, required this.onTap, this.active = false});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: active ? green : muted,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(label, style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w600, fontSize: 12)),
  );
}
