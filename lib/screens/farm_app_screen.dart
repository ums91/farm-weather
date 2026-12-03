import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/farm_weather.dart';
import '../services/weather_service.dart';
import '../widgets/forecast_card.dart';

const _forest = Color(0xFF174D35);
const _green = Color(0xFF267247);
const _ink = Color(0xFF26382E);
const _muted = Color(0xFF879087);
const _paper = Color(0xFFF5F1E8);
const _card = Color(0xFFFFFEFA);

class FarmAppScreen extends StatefulWidget {
  const FarmAppScreen({super.key});
  @override
  State<FarmAppScreen> createState() => _FarmAppScreenState();
}

class _FarmAppScreenState extends State<FarmAppScreen> {
  int _tab = 0;
  int _zone = 0;
  final _weatherService = WeatherService();
  FarmWeather? _weather;
  bool _weatherLoading = true;
  String? _weatherError;

  static const _zones = [
    ('Farmhouse', Icons.home_work_rounded, 'Main house, equipment shed and farm entrance', 'Good'),
    ('Corn Field', Icons.grass_rounded, 'North field · Crop: Corn · Growth stage: Vegetative', 'Good'),
    ('Animal Area', Icons.pets_rounded, '18 cows, 20 chickens, 6 sheep and 4 goats', 'Healthy'),
    ('Water Tank', Icons.water_drop_rounded, '8,200 L stored · 82% capacity', 'Normal'),
  ];

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    setState(() { _weatherLoading = true; _weatherError = null; });
    try {
      final places = await _weatherService.searchLocations('Srinagar');
      if (places.isEmpty) throw Exception('No weather location found');
      final place = places.firstWhere((p) => p.name.toLowerCase() == 'srinagar', orElse: () => places.first);
      final result = await _weatherService.fetchWeather(place);
      if (!mounted) return;
      setState(() { _weather = result; _weatherLoading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _weatherLoading = false; _weatherError = 'Weather is temporarily unavailable'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_homePage(), _farmPage(), _analyticsPage(), _harvestPage(), _profilePage()];
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(child: Column(children: [
        Expanded(child: IndexedStack(index: _tab, children: pages)),
        _bottomNavigation(),
      ])),
    );
  }

  Widget _pageScroll(Widget child) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(18, 15, 18, 22),
    child: child,
  );

  Widget _topBar(String title, {String? subtitle, Widget? trailing}) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: _ink, fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: -.8)),
      if (subtitle != null) ...[
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11)),
      ],
    ])),
    trailing ?? _circleButton(Icons.notifications_none_rounded, () => _showMessage('No new notifications')),
  ]);

  Widget _circleButton(IconData icon, VoidCallback onTap) => Material(
    color: _card, shape: const CircleBorder(),
    child: InkWell(onTap: onTap, customBorder: const CircleBorder(),
      child: SizedBox(width: 39, height: 39, child: Icon(icon, color: _forest, size: 19))),
  );

  Widget _homePage() => _pageScroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _topBar('Good morning ☀️', subtitle: 'Thursday, 3 December · Green Valley Farm',
      trailing: _circleButton(Icons.notifications_none_rounded, () => _showMessage('You are all caught up'))),
    const SizedBox(height: 17),
    _weatherHero(),
    const SizedBox(height: 17),
    Row(children: [
      const Expanded(child: Text("Today's conditions", style: TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w900))),
      TextButton(onPressed: _loadWeather, child: const Text('Refresh', style: TextStyle(color: _green, fontSize: 11))),
    ]),
    GridView.count(
      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.65,
      children: [
        _metric('Temperature', _weather == null ? '--' : '${_weather!.temperature.round()}°', Icons.thermostat_rounded, const Color(0xFFE7B65E), 'Feels like ${_weather?.feelsLike.round() ?? '--'}°'),
        _metric('Humidity', _weather == null ? '--' : '${_weather!.humidity}%', Icons.water_drop_outlined, const Color(0xFF7FAFC4), 'Relative humidity'),
        _metric('Wind', _weather == null ? '--' : '${_weather!.windSpeed.round()} km/h', Icons.air_rounded, const Color(0xFF86A88A), 'Current wind'),
        _metric('Rain chance', _weather == null ? '--' : '${_weather!.daily.first.rainChance}%', Icons.cloud_outlined, const Color(0xFF9AB7C7), 'Today'),
      ],
    ),
    const SizedBox(height: 19),
    _sectionTitle('7-day forecast', 'See details', () => _showMessage('Your 7-day forecast is shown on this screen')),
    const SizedBox(height: 10),
    if (_weather != null)
      SizedBox(height: 145, child: ListView.separated(
        scrollDirection: Axis.horizontal, itemCount: _weather!.daily.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ForecastCard(forecast: _weather!.daily[i], isToday: i == 0),
      ))
    else _softNotice(_weatherLoading ? 'Loading local forecast…' : (_weatherError ?? 'Forecast unavailable')),
    const SizedBox(height: 18),
    _sectionTitle('Farm at a glance', 'Open farm', () => setState(() => _tab = 1)),
    const SizedBox(height: 10),
    Row(children: [
      Expanded(child: _summaryTile('4', 'Farm zones', Icons.map_outlined)),
      const SizedBox(width: 9),
      Expanded(child: _summaryTile('48', 'Animals', Icons.pets_outlined)),
      const SizedBox(width: 9),
      Expanded(child: _summaryTile('82%', 'Water level', Icons.water_drop_outlined)),
    ]),
    const SizedBox(height: 18),
    _recommendationCard(),
  ]));

  Widget _weatherHero() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(height: 224, child: Stack(fit: StackFit.expand, children: [
      const CustomPaint(painter: _WeatherLandscapePainter()),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Colors.black.withValues(alpha: .03), Colors.black.withValues(alpha: .32)],
      ))),
      Positioned(left: 16, top: 15, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .93), borderRadius: BorderRadius.circular(20)),
        child: const Row(children: [Icon(Icons.location_on, color: _green, size: 14), SizedBox(width: 4),
          Text('Green Valley Farm', style: TextStyle(color: _ink, fontSize: 10, fontWeight: FontWeight.w800))]),
      )),
      Positioned(right: 15, top: 15, child: _circleButton(Icons.refresh_rounded, _loadWeather)),
      Positioned(left: 19, bottom: 19, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_weather == null ? (_weatherLoading ? '…°' : '--°') : '${_weather!.temperature.round()}°C',
          style: const TextStyle(color: Colors.white, fontSize: 46, height: 1, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black26, blurRadius: 8)])),
        const SizedBox(height: 4),
        Text(_weather?.condition ?? (_weatherError ?? 'Checking local weather'),
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black45, blurRadius: 5)])),
        const SizedBox(height: 3),
        const Text('Field conditions · Srinagar', style: TextStyle(color: Colors.white70, fontSize: 10)),
      ])),
      Positioned(right: 17, bottom: 21, child: const Icon(Icons.wb_sunny_rounded, color: Color(0xFFFFE39B), size: 43)),
    ])),
  );

  Widget _metric(String title, String value, IconData icon, Color tint, String note) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Row(children: [
      Container(width: 35, height: 35, decoration: BoxDecoration(color: tint.withValues(alpha: .22), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: _forest, size: 18)),
      const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(title, style: const TextStyle(color: _muted, fontSize: 9, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w900)),
        Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 8)),
      ])),
    ]),
  );

  Widget _sectionTitle(String title, String action, VoidCallback onTap) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900))),
    TextButton(onPressed: onTap, child: Text(action, style: const TextStyle(color: _green, fontSize: 10, fontWeight: FontWeight.w800))),
  ]);

  Widget _summaryTile(String value, String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Column(children: [
      Icon(icon, color: _green, size: 18), const SizedBox(height: 6),
      Text(value, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 17)),
      Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
    ]),
  );

  Widget _recommendationCard() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: const Color(0xFFE8F0E5), borderRadius: BorderRadius.circular(18)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.spa_rounded, color: _green, size: 22), const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Farm recommendation', style: TextStyle(color: _forest, fontSize: 12, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(_weather == null ? 'Keep an eye on local conditions before planning irrigation.' : _farmAdvice(),
          style: const TextStyle(color: Color(0xFF58715E), fontSize: 10, height: 1.45)),
      ])),
    ]),
  );

  String _farmAdvice() {
    final w = _weather!;
    if (w.daily.first.rainChance >= 60) return 'Rain is likely today. Check drainage and consider postponing scheduled irrigation.';
    if (w.windSpeed >= 25) return 'Wind is elevated. Avoid spraying and other wind-sensitive field work.';
    if (w.temperature >= 30) return 'Warm conditions may increase crop water demand. Check soil moisture during the day.';
    return 'Conditions look manageable. Check soil moisture and crop stage before your next irrigation cycle.';
  }

  Widget _farmPage() => _pageScroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _topBar('My Farm', subtitle: 'Green Valley Farm · 12.5 ha',
      trailing: _circleButton(Icons.tune_rounded, () => _showMessage('Farm settings'))),
    const SizedBox(height: 14),
    Wrap(spacing: 7, runSpacing: 7, children: [
      _zoneChip('Farmhouse', 0, Icons.home_work_outlined),
      _zoneChip('Corn Field', 1, Icons.grass_rounded),
      _zoneChip('Animal Area', 2, Icons.pets_rounded),
      _zoneChip('Water Tank', 3, Icons.water_drop_outlined),
    ]),
    const SizedBox(height: 12),
    _farmMap(),
    const SizedBox(height: 13),
    _zoneDetails(),
    const SizedBox(height: 17),
    _sectionTitle('Explore', 'View all', () => _showMessage('All farm zones are listed above')),
    const SizedBox(height: 9),
    GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 2.5,
      children: [
        _exploreButton('My Crops', '4 growing', Icons.eco_outlined, () => setState(() => _zone = 1)),
        _exploreButton('Livestock', '48 animals', Icons.pets_outlined, () => setState(() { _zone = 2; _tab = 2; })),
        _exploreButton('Watering', 'Next 7:00 AM', Icons.water_drop_outlined, () => setState(() => _zone = 3)),
        _exploreButton('Weather', _weather == null ? 'Local forecast' : '${_weather!.condition} · ${_weather!.temperature.round()}°C', Icons.wb_sunny_outlined, () => setState(() => _tab = 0)),
      ],
    ),
  ]));

  Widget _zoneChip(String label, int index, IconData icon) => ChoiceChip(
    selected: _zone == index, showCheckmark: false, onSelected: (_) => setState(() => _zone = index),
    avatar: Icon(icon, size: 14, color: _zone == index ? Colors.white : _green),
    label: Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _zone == index ? Colors.white : _ink)),
    selectedColor: _forest, backgroundColor: _card, side: BorderSide(color: _zone == index ? _forest : const Color(0xFFE7E2D7)),
    shape: const StadiumBorder(),
  );

  Widget _farmMap() => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: SizedBox(height: 310, child: Stack(fit: StackFit.expand, children: [
      const CustomPaint(painter: _FarmMapPainter()),
      Positioned(left: 10, top: 10, child: _mapLabel('GREEN VALLEY FARM')),
      Positioned(right: 10, top: 10, child: _circleButton(Icons.fullscreen_rounded, () => _showMessage('Map view selected'))),
      _mapZone(0, const Alignment(-.55, -.52), const Alignment(-.02, -.06), Icons.home_work_rounded),
      _mapZone(1, const Alignment(.48, -.55), const Alignment(.98, -.08), Icons.grass_rounded),
      _mapZone(2, const Alignment(-.55, .53), const Alignment(-.02, .98), Icons.pets_rounded),
      _mapZone(3, const Alignment(.48, .53), const Alignment(.98, .98), Icons.water_drop_rounded),
    ])),
  );

  Widget _mapZone(int index, Alignment begin, Alignment end, IconData icon) => Align(
    alignment: begin,
    child: FractionallySizedBox(widthFactor: .46, heightFactor: .44,
      child: GestureDetector(onTap: () => setState(() => _zone = index),
        child: AnimatedContainer(duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: _zone == index ? const Color(0x33518A58) : Colors.transparent,
            border: Border.all(color: _zone == index ? _forest : Colors.white.withValues(alpha: .8), width: _zone == index ? 2.5 : 1.2),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Center(child: Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .88), shape: BoxShape.circle),
            child: Icon(icon, color: _green, size: 19),
          )),
        ),
      ),
    ),
  );

  Widget _mapLabel(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(20)),
    child: Text(text, style: const TextStyle(color: _forest, fontSize: 8, letterSpacing: 1, fontWeight: FontWeight.w900)),
  );

  Widget _zoneDetails() {
    final z = _zones[_zone];
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFECE8DE))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFE7F0E4), borderRadius: BorderRadius.circular(12)), child: Icon(z.$2, color: _green)),
          const SizedBox(width: 10),
          Expanded(child: Text(z.$1, style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900))),
          _statusPill(z.$4),
        ]),
        const SizedBox(height: 10),
        Text(z.$3, style: const TextStyle(color: _muted, fontSize: 10)),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: () => _showMessage('Opening ${z.$1} details'),
          style: FilledButton.styleFrom(backgroundColor: _forest, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 12)),
          child: const Text('Open details  →', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        )),
      ]),
    );
  }

  Widget _analyticsPage() => _pageScroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _topBar('Livestock', subtitle: 'Health, feeding and production'),
    const SizedBox(height: 15),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFECE8DE))),
      child: Row(children: [
        _ringStat('96%', 'Health', const Color(0xFF4D9B70)),
        _ringStat('82%', 'Feed', const Color(0xFFD7A34D)),
        _ringStat('91%', 'Production', const Color(0xFF4B91B4)),
      ]),
    ),
    const SizedBox(height: 15),
    _sectionTitle("Today's feeding", 'View schedule', () => _showMessage('Feeding schedule')),
    const SizedBox(height: 9),
    _feedingSchedule(),
    const SizedBox(height: 17),
    const Text('Categories', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900)),
    const SizedBox(height: 9),
    GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 2.15,
      children: [
        _animalTile('🐄', '18', 'Cows'), _animalTile('🐓', '20', 'Chickens'),
        _animalTile('🐑', '6', 'Sheep'), _animalTile('🐐', '4', 'Goats'),
      ]),
    const SizedBox(height: 17),
    _sectionTitle('Your animals', 'All animals', () => _showMessage('Animal directory')),
    const SizedBox(height: 8),
    _animalRow('Bella', 'Holstein Friesian', 'Cow', '96%'),
    _animalRow('Cotton', 'Merino', 'Sheep', '95%'),
    _animalRow('Biscuit', 'Dorset', 'Sheep', '89%'),
  ]));

  Widget _ringStat(String value, String label, Color color) => Expanded(child: Column(children: [
    SizedBox(width: 62, height: 62, child: Stack(fit: StackFit.expand, children: [
      CircularProgressIndicator(value: double.parse(value.replaceAll('%','')) / 100, strokeWidth: 6, backgroundColor: const Color(0xFFECEDE6), valueColor: AlwaysStoppedAnimation(color)),
      Center(child: Text(value, style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w900))),
    ])),
    const SizedBox(height: 7), Text(label, style: const TextStyle(color: _muted, fontSize: 10, fontWeight: FontWeight.w700)),
  ]));

  Widget _feedingSchedule() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Row(children: [
      _feedTime('06:00', 'Hay & silage', true),
      _feedTime('12:00', 'Grain mix', true),
      _feedTime('18:00', 'Evening feed', false),
    ]),
  );

  Widget _feedTime(String time, String label, bool done) => Expanded(child: Column(children: [
    Icon(done ? Icons.check_circle : Icons.schedule, color: done ? _green : const Color(0xFFD7A34D), size: 19),
    const SizedBox(height: 6), Text(time, style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w900)),
    Text(label, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 8)),
    Text(done ? 'Done' : 'Upcoming', style: TextStyle(color: done ? _green : const Color(0xFFB18438), fontSize: 8, fontWeight: FontWeight.w800)),
  ]));

  Widget _animalTile(String emoji, String count, String label) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Row(children: [
      Text(emoji, style: const TextStyle(fontSize: 22)), const SizedBox(width: 9),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(count, style: const TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: _muted, fontSize: 9)),
      ]),
    ]),
  );

  Widget _animalRow(String name, String breed, String type, String health) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Row(children: [
      Container(width: 39, height: 39, decoration: BoxDecoration(color: const Color(0xFFE9F0E4), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.pets_rounded, color: _green)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 12)),
        Text('$breed · $type', style: const TextStyle(color: _muted, fontSize: 9)),
      ])),
      _statusPill(health),
      const Icon(Icons.chevron_right, color: _muted, size: 18),
    ]),
  );

  Widget _harvestPage() => _pageScroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _topBar('Harvest', subtitle: 'Crop progress and field operations'),
    const SizedBox(height: 15),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _forest, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('THIS SEASON', style: TextStyle(color: Color(0xFFBBD2BF), fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
          SizedBox(height: 7), Text('4 active crops', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
          SizedBox(height: 4), Text('Your fields are growing well', style: TextStyle(color: Colors.white70, fontSize: 10)),
        ])),
        const Icon(Icons.agriculture_rounded, color: Color(0xFFE7D6A7), size: 46),
      ]),
    ),
    const SizedBox(height: 17),
    _sectionTitle('Crop progress', 'Add crop', () => _showMessage('Add a crop')),
    const SizedBox(height: 9),
    _cropCard('Corn', 'North field · 3.2 ha', 0.65, '65%', 'Good'),
    _cropCard('Wheat', 'East field · 2.8 ha', 0.82, '82%', 'Healthy'),
    _cropCard('Tomatoes', 'Greenhouse · 0.6 ha', 0.48, '48%', 'Growing'),
    _cropCard('Potatoes', 'South field · 1.9 ha', 0.34, '34%', 'Growing'),
    const SizedBox(height: 16),
    _sectionTitle('Upcoming activities', 'Calendar', () => _showMessage('Harvest calendar')),
    const SizedBox(height: 9),
    _activity('Tomorrow · 7:00 AM', 'Irrigate north field', Icons.water_drop_outlined),
    _activity('Friday · 9:30 AM', 'Check corn growth', Icons.grass_rounded),
    _activity('Saturday · 8:00 AM', 'Greenhouse inspection', Icons.eco_outlined),
  ]));

  Widget _cropCard(String crop, String location, double progress, String percent, String status) => Container(
    margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 37, height: 37, decoration: BoxDecoration(color: const Color(0xFFEAF0E3), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.grass_rounded, color: _green)),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(crop, style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w900)),
          Text(location, style: const TextStyle(color: _muted, fontSize: 9)),
        ])),
        _statusPill(status),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: const Color(0xFFE9EAE3), valueColor: const AlwaysStoppedAnimation(_green)))),
        const SizedBox(width: 10), Text(percent, style: const TextStyle(color: _ink, fontSize: 10, fontWeight: FontWeight.w900)),
      ]),
    ]),
  );

  Widget _activity(String date, String title, IconData icon) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFECE8DE))),
    child: Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFEAF0E3), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: _green, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w800)),
        Text(date, style: const TextStyle(color: _muted, fontSize: 9)),
      ])),
      const Icon(Icons.chevron_right, color: _muted, size: 18),
    ]),
  );

  Widget _profilePage() => _pageScroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _topBar('Profile', subtitle: 'Your farm account and preferences'),
    const SizedBox(height: 17),
    Container(
      width: double.infinity, padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFECE8DE))),
      child: Column(children: [
        Container(width: 68, height: 68, decoration: const BoxDecoration(color: Color(0xFFE3EDDF), shape: BoxShape.circle), child: const Icon(Icons.person_rounded, color: _forest, size: 35)),
        const SizedBox(height: 10),
        const Text('Farm Manager', style: TextStyle(color: _ink, fontSize: 17, fontWeight: FontWeight.w900)),
        const Text('Green Valley Farm', style: TextStyle(color: _muted, fontSize: 10)),
        const SizedBox(height: 12),
        _statusPill('Farm owner'),
      ]),
    ),
    const SizedBox(height: 17),
    const Text('Farm settings', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900)),
    const SizedBox(height: 8),
    _settingRow(Icons.location_on_outlined, 'Farm location', 'Srinagar, Jammu & Kashmir', () => _showMessage('Farm location settings')),
    _settingRow(Icons.notifications_outlined, 'Notifications', 'Weather and farm reminders', () => _showMessage('Notification preferences')),
    _settingRow(Icons.thermostat_outlined, 'Units', 'Celsius · Metric', () => _showMessage('Units: Celsius and metric')),
    _settingRow(Icons.help_outline_rounded, 'Help & support', 'Guides and contact', () => _showMessage('Help and support')),
    _settingRow(Icons.info_outline_rounded, 'About FarmWeather', 'Version 1.0.0', () => _showMessage('FarmWeather')),
  ]));

  Widget _settingRow(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
    onTap: onTap, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFEAF0E3), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: _green, size: 18)),
    title: Text(title, style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w800)),
    subtitle: Text(subtitle, style: const TextStyle(color: _muted, fontSize: 9)),
    trailing: const Icon(Icons.chevron_right, color: _muted, size: 18),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    tileColor: _card,
  );

  Widget _exploreButton(String title, String note, IconData icon, VoidCallback action) => Material(
    color: _card, borderRadius: BorderRadius.circular(14),
    child: InkWell(onTap: action, borderRadius: BorderRadius.circular(14),
      child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
        Icon(icon, color: _green, size: 18), const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(title, style: const TextStyle(color: _ink, fontSize: 10, fontWeight: FontWeight.w900)),
          Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 8)),
        ])),
      ])),
    ),
  );

  Widget _statusPill(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: const Color(0xFFE7F1E5), borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: const TextStyle(color: _green, fontSize: 8, fontWeight: FontWeight.w900)),
  );

  Widget _softNotice(String text) => Container(
    width: double.infinity, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
    child: Text(text, style: const TextStyle(color: _muted, fontSize: 10)),
  );

  Widget _bottomNavigation() {
    const items = [
      (Icons.home_rounded, 'Home'),
      (Icons.grid_view_rounded, 'Farm'),
      (Icons.analytics_outlined, 'Analytics'),
      (Icons.agriculture_outlined, 'Harvest'),
      (Icons.person_outline_rounded, 'Profile'),
    ];
    return Container(
      decoration: const BoxDecoration(color: _card, border: Border(top: BorderSide(color: Color(0xFFE9E4D9)))),
      padding: const EdgeInsets.fromLTRB(7, 7, 7, 5),
      child: Row(children: List.generate(items.length, (i) {
        final item = items[i];
        final active = _tab == i;
        return Expanded(child: InkWell(
          onTap: () => setState(() => _tab = i),
          borderRadius: BorderRadius.circular(13),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(item.$1, color: active ? _forest : const Color(0xFF9AA198), size: 21),
            const SizedBox(height: 3),
            Text(item.$2, style: TextStyle(color: active ? _forest : const Color(0xFF9AA198), fontSize: 9, fontWeight: active ? FontWeight.w900 : FontWeight.w600)),
          ])),
        ));
      })),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message), behavior: SnackBarBehavior.floating,
      backgroundColor: _forest, duration: const Duration(seconds: 2),
    ));
  }
}

class _WeatherLandscapePainter extends CustomPainter {
  const _WeatherLandscapePainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(
      colors: [Color(0xFFB9D6D1), Color(0xFFE4DAB5)], begin: Alignment.topCenter, end: Alignment.bottomCenter,
    ).createShader(Offset.zero & s));
    canvas.drawCircle(Offset(w * .78, h * .2), 22, Paint()..color = const Color(0xFFFFE4A1));
    final hill = Paint()..color = const Color(0xFF8BAF78);
    final p = Path()..moveTo(0,h*.56)..quadraticBezierTo(w*.23,h*.36,w*.48,h*.57)..quadraticBezierTo(w*.78,h*.35,w,h*.55)..lineTo(w,h)..lineTo(0,h)..close();
    canvas.drawPath(p,hill);
    canvas.drawRect(Rect.fromLTWH(0,h*.72,w,h*.28),Paint()..color=const Color(0xFF638F56));
    final rows = Paint()..color=const Color(0xFFB7A16F)..strokeWidth=2;
    for(var i=0;i<10;i++){final x=w*(.42+i*.07);canvas.drawLine(Offset(x,h*.72),Offset(x-22,h),rows);}
    final barn=Rect.fromLTWH(w*.25,h*.43,w*.17,h*.27);
    canvas.drawRect(barn,Paint()..color=const Color(0xFFA95743));
    final roof=Path()..moveTo(barn.left-5,barn.top+2)..lineTo(barn.center.dx,barn.top-18)..lineTo(barn.right+5,barn.top+2)..close();
    canvas.drawPath(roof,Paint()..color=const Color(0xFF68453A));
    canvas.drawRect(Rect.fromLTWH(barn.left+barn.width*.34,barn.top+barn.height*.5,barn.width*.32,barn.height*.5),Paint()..color=const Color(0xFF6D493A));
    for(final x in [.12,.88]){
      final p=Offset(w*x,h*.62);
      canvas.drawRect(Rect.fromCenter(center:p.translate(0,13),width:6,height:26),Paint()..color=const Color(0xFF76573C));
      canvas.drawCircle(p,18,Paint()..color=const Color(0xFF3D784A));
      canvas.drawCircle(p.translate(-10,5),12,Paint()..color=const Color(0xFF4D8A52));
      canvas.drawCircle(p.translate(10,5),12,Paint()..color=const Color(0xFF4D8A52));
    }
  }
  @override
  bool shouldRepaint(covariant _WeatherLandscapePainter oldDelegate) => false;
}

class _FarmMapPainter extends CustomPainter {
  const _FarmMapPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w=s.width,h=s.height;
    canvas.drawRect(Offset.zero & s,Paint()..color=const Color(0xFF78966B));
    final road=Paint()..color=const Color(0xFFB6A88B);
    canvas.drawRect(Rect.fromLTWH(w*.47,0,w*.07,h),road);
    canvas.drawRect(Rect.fromLTWH(0,h*.46,w,h*.08),road);
    canvas.drawRect(Rect.fromLTWH(w*.06,h*.06,w*.36,h*.34),Paint()..color=const Color(0xFF8AB36F));
    canvas.drawRect(Rect.fromLTWH(w*.57,h*.06,w*.36,h*.34),Paint()..color=const Color(0xFF8FAF65));
    canvas.drawRect(Rect.fromLTWH(w*.06,h*.59,w*.36,h*.34),Paint()..color=const Color(0xFF8AB36F));
    canvas.drawRect(Rect.fromLTWH(w*.57,h*.59,w*.36,h*.34),Paint()..color=const Color(0xFF91B67B));
    final crop=Paint()..color=const Color(0xFF3E7948)..strokeWidth=2;
    for(var r=0;r<5;r++){for(var c=0;c<7;c++){
      canvas.drawCircle(Offset(w*(.09+c*.047),h*(.1+r*.055)),2.5,crop);
      canvas.drawCircle(Offset(w*(.60+c*.045),h*(.1+r*.055)),2.5,crop);
      canvas.drawCircle(Offset(w*(.09+c*.047),h*(.63+r*.055)),2.5,crop);
    }}
    final barn=Rect.fromLTWH(w*.17,h*.16,w*.13,h*.14);
    canvas.drawRect(barn,Paint()..color=const Color(0xFFA6503E));
    final roof=Path()..moveTo(barn.left-4,barn.top+2)..lineTo(barn.center.dx,barn.top-12)..lineTo(barn.right+4,barn.top+2)..close();
    canvas.drawPath(roof,Paint()..color=const Color(0xFF654238));
    canvas.drawCircle(Offset(w*.72,h*.75),w*.055,Paint()..color=const Color(0xFF4D9CC1));
    canvas.drawCircle(Offset(w*.83,h*.75),w*.055,Paint()..color=const Color(0xFF4D9CC1));
    for(var i=0;i<7;i++){
      final p=Offset(w*(.13+(i%4)*.07),h*(.69+(i~/4)*.1));
      canvas.drawCircle(p,4,Paint()..color=const Color(0xFFF0E7D1));
      canvas.drawCircle(p.translate(-3,-1),2,Paint()..color=const Color(0xFF4A5146));
    }
  }
  @override
  bool shouldRepaint(covariant _FarmMapPainter oldDelegate)=>false;
}
