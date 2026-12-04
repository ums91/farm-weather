import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/farm_weather.dart';
import '../services/weather_service.dart';
import '../services/air_quality_service.dart';
import '../services/farm_simulation.dart';

const forest = Color(0xFF174D35), green = Color(0xFF267247), ink = Color(0xFF26382E), muted = Color(0xFF879087), paper = Color(0xFFF5F1E8), card = Color(0xFFFFFEFA);

DateTime _istNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String _greeting() { final h = _istNow().hour; return h < 12 ? 'Good morning ☀️' : h < 17 ? 'Good afternoon 🌤️' : h < 20 ? 'Good evening 🌇' : 'Good night 🌙'; }
String _istDate() => DateFormat('EEEE, d MMMM yyyy').format(_istNow());

class FarmAppScreen extends StatefulWidget {
  const FarmAppScreen({super.key});
  @override
  State<FarmAppScreen> createState() => _FarmAppScreenState();
}

class _FarmAppScreenState extends State<FarmAppScreen> with SingleTickerProviderStateMixin {
  int tab = 0;
  String selectedZone = 'Tomato Field';
  final store = FarmSimulationStore();
  final weatherService = WeatherService();
  final airQualityService = AirQualityService();
  FarmSimulation? farm;
  AirQualityReading? airQuality;
  bool airQualityLoading = true;
  String airQualityMessage = 'Checking Srinagar monitoring stations…';
  Timer? airQualityTicker;
  FarmWeather? weather;
  bool loading = true, weatherLoading = true;
  Timer? ticker;
  late final AnimationController ambient;
  String weatherMessage = 'Fetching live farm weather…';

  @override
  void initState() {
    super.initState();
    ambient = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
    _initialize();
    _loadWeather();
    _loadAirQuality();
    airQualityTicker = Timer.periodic(const Duration(minutes: 15), (_) => _loadAirQuality());
    ticker = Timer.periodic(const Duration(seconds: 15), (_) => _advance());
  }

  Future<void> _initialize() async {
    final saved = await store.load();
    saved.lastTick ??= DateTime.now().toUtc();
    if (!mounted) return;
    setState(() { farm = saved; loading = false; });
    await store.save(saved);
  }

  Future<void> _loadWeather() async {
    setState(() => weatherLoading = true);
    try {
      final places = await weatherService.searchLocations('Srinagar');
      final place = places.firstWhere((p) => p.name.toLowerCase() == 'srinagar', orElse: () => places.first);
      final result = await weatherService.fetchWeather(place);
      if (!mounted) return;
      setState(() { weather = result; weatherLoading = false; weatherMessage = 'Live weather · Srinagar'; });
    } catch (_) {
      if (!mounted) return;
      setState(() { weatherLoading = false; weatherMessage = 'Live weather unavailable · simulation uses mild default conditions'; });
    }
  }

  Future<void> _loadAirQuality() async {
    try {
      final result = await airQualityService.fetchForCity('Srinagar');
      if (!mounted) return;
      setState(() {
        airQuality = result;
        airQualityLoading = false;
        airQualityMessage = result == null
            ? 'No matching Srinagar station in the latest snapshot'
            : 'India monitoring network · refreshed hourly';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        airQualityLoading = false;
        airQualityMessage = airQuality == null
            ? 'Air-quality data is temporarily unavailable'
            : 'Showing the last successful reading';
      });
    }
  }

  Color _airQualityColor(String category) {
    final band = category.toLowerCase().replaceAll('_', ' ').replaceAll('-', ' ');
    if (band.contains('good')) return const Color(0xFF27834A);
    if (band.contains('satisfactory')) return const Color(0xFF76A83B);
    if (band.contains('moderate')) return const Color(0xFFE0A32D);
    if (band.contains('poor')) return const Color(0xFFE07832);
    if (band.contains('severe')) return const Color(0xFF9D3E46);
    if (band.contains('very')) return const Color(0xFFCB5545);
    return muted;
  }

  String _airQualityLabel(String category) {
    final value = category.replaceAll('_', ' ').replaceAll('-', ' ').trim();
    if (value.isEmpty || value == 'unknown') return 'Unclassified';
    return value.split(' ').map((part) => part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}').join(' ');
  }

  void _advance() {
    if (farm == null || !mounted) return;
    farm!.advance(temperature: weather?.temperature ?? 24, humidity: weather?.humidity ?? 55, raining: (weather?.daily.first.rainChance ?? 0) > 65);
    setState(() {});
    store.save(farm!);
  }

  @override
  void dispose() { ticker?.cancel(); airQualityTicker?.cancel(); ambient.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (loading || farm == null) return const Scaffold(backgroundColor: paper, body: Center(child: CircularProgressIndicator(color: forest)));
    final pages = [_home(), _farmPage(), _livestockPage(), _cropsPage(), _profilePage()];
    return Scaffold(backgroundColor: paper, body: SafeArea(child: Column(children: [
      Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 450), switchInCurve: Curves.easeOutCubic, switchOutCurve: Curves.easeInCubic, transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: const Offset(.035, 0), end: Offset.zero).animate(animation), child: child)), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]))),
      _navigation(),
    ])));
  }

  Widget _scroll(Widget child) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 15, 18, 24), child: child);
  Widget _heading(String title, String subtitle, {Widget? action}) => Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: ink, fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: -.7)),
      const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: muted, fontSize: 11)),
    ])),
    action ?? _iconButton(Icons.notifications_none, () => _toast('You are all caught up')),
  ]);
  Widget _iconButton(IconData icon, VoidCallback action) => Material(color: card, shape: const CircleBorder(), child: InkWell(onTap: action, customBorder: const CircleBorder(), child: SizedBox(width: 40, height: 40, child: Icon(icon, color: forest, size: 19))));
  Widget _section(String title, {Widget? trailing}) => Row(children: [Expanded(child: Text(title, style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900))), if (trailing != null) trailing]);

  Widget _home() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading(_greeting(), '${_istDate()} · Green Valley Farm'),
    const SizedBox(height: 10),
    _airQualityCard(),
    const SizedBox(height: 12),
    _weatherHero(),
    const SizedBox(height: 15),
    _section("Today's conditions", trailing: TextButton(onPressed: _loadWeather, child: const Text('Refresh'))),
    GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 1.8, children: [
      _metric('Temperature', weather == null ? '--' : '${weather!.temperature.round()}°C', Icons.thermostat, 'Live outside temperature'),
      _metric('Humidity', weather == null ? '--' : '${weather!.humidity}%', Icons.water_drop_outlined, 'Relative humidity'),
      _metric('Soil moisture', '${_averageMoisture().round()}%', Icons.grass, 'Across active fields'),
      _metric('Water reserve', '${(farm!.waterLitres / 100).round() / 10}k L', Icons.water, 'Available in tank'),
    ]),
    const SizedBox(height: 17),
    _section('Your farm at a glance'),
    const SizedBox(height: 9),
    Row(children: [
      Expanded(child: _stat('${farm!.crops.length}', 'Growing crops', Icons.eco)),
      const SizedBox(width: 8), Expanded(child: _stat('${farm!.animals.length}', 'Animals', Icons.pets)),
      const SizedBox(width: 8), Expanded(child: _stat('${farm!.gameHours.floor()}', 'Farm hours', Icons.schedule)),
    ]),
    const SizedBox(height: 17),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.auto_awesome, color: green), SizedBox(width: 8), Text('Farm tip', style: TextStyle(color: forest, fontWeight: FontWeight.w900))]),
      const SizedBox(height: 7),
      Text(_farmTip(), style: const TextStyle(color: muted, fontSize: 11, height: 1.5)),
    ])),
    const SizedBox(height: 17),
    _section('Recent farm activity'),
    const SizedBox(height: 8),
    ...farm!.activity.take(3).map(_activityTile),
  ]));

  FarmCrop? get _firstCropOrNull => farm!.crops.isEmpty ? null : farm!.crops.first;
  double _averageMoisture() => farm!.crops.isEmpty ? 0 : farm!.crops.map((e) => e.moisture).reduce((a,b) => a+b) / farm!.crops.length;
  String _farmTip() {
    if (weather != null && weather!.temperature > 30) return 'It is warm outside. Check field moisture and water crops early in the morning to reduce evaporation.';
    if (_averageMoisture() < 35) return 'Your fields are getting dry. Open Farm and water crops that need moisture.';
    if (weather != null && weather!.humidity > 80) return 'Humidity is high. Monitor leaves for signs of fungal disease and avoid overwatering.';
    return 'Keep soil moisture balanced and feed your animals regularly. Crop growth responds to temperature, humidity and moisture.';
  }

  Widget _weatherHero() => ClipRRect(borderRadius: BorderRadius.circular(22), child: Container(
    height: 190, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF9BC7C0), Color(0xFF557F5C)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
    child: Stack(children: [
      Positioned.fill(child: AnimatedBuilder(animation: ambient, builder: (_,__) => CustomPaint(painter: _HomeFarmScenePainter(phase: ambient.value)))), 
      Positioned(right: 23, top: 20, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .82), borderRadius: BorderRadius.circular(18)), child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.wb_sunny_rounded, size: 15, color: Color(0xFFE4A83A)), SizedBox(width: 4), Text('FARM DAY', style: TextStyle(color: forest, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .6))]))),
      Positioned(left: 16, top: 15, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .88), borderRadius: BorderRadius.circular(20)), child: const Text('📍 Green Valley · Srinagar', style: TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800)))),
      Positioned(left: 17, bottom: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(weather == null ? (weatherLoading ? '…°C' : '24°C') : '${weather!.temperature.round()}°C', style: const TextStyle(color: Colors.white, fontSize: 43, fontWeight: FontWeight.w900, height: 1)),
        const SizedBox(height: 4), Text(weather?.condition ?? (weatherLoading ? 'Checking weather' : 'Fair conditions · demo weather'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
        Text(weatherMessage, style: const TextStyle(color: Colors.white70, fontSize: 9)),
      ])),
    ]),
  ));

  Widget _airQualityCard() {
    final reading = airQuality;
    final color = reading == null ? muted : _airQualityColor(reading.category);
    return _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.air_rounded, color: green, size: 19),
        const SizedBox(width: 7),
        const Expanded(child: Text('Air quality · Srinagar', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 13))),
        IconButton(
          tooltip: 'Refresh air quality',
          visualDensity: VisualDensity.compact,
          onPressed: airQualityLoading ? null : _loadAirQuality,
          icon: const Icon(Icons.refresh, size: 18, color: forest),
        ),
      ]),
      if (reading == null) ...[
        Row(children: [
          Icon(airQualityLoading ? Icons.sync : Icons.info_outline, color: muted, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(airQualityLoading ? 'Loading nearby monitoring data…' : airQualityMessage, style: const TextStyle(color: muted, fontSize: 10))),
        ]),
      ] else ...[
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 76, height: 76,
            decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(17)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${reading.aqi}', style: TextStyle(color: color, fontSize: 27, fontWeight: FontWeight.w900, height: 1)),
              const SizedBox(height: 3),
              const Text('AQI', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)), child: Text(_airQualityLabel(reading.category), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900))),
            const SizedBox(height: 6),
            Text(reading.station, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800)),
            Text(reading.state.isEmpty ? reading.city : '${reading.city}, ${reading.state}', style: const TextStyle(color: muted, fontSize: 9)),
          ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _miniValue('PM2.5', reading.pollutants['pm25']?.toStringAsFixed(1) ?? '—'),
          _miniValue('PM10', reading.pollutants['pm10']?.toStringAsFixed(1) ?? '—'),
          _miniValue('NO₂', reading.pollutants['no2']?.toStringAsFixed(1) ?? '—'),
        ]),
        const SizedBox(height: 8),
        Text(
          '${airQualityMessage} · ${reading.updatedAt == null ? 'timestamp unavailable' : 'updated ${DateFormat('h:mm a').format(reading.updatedAt!.toLocal())}'}',
          style: const TextStyle(color: muted, fontSize: 8),
        ),
      ],
      const SizedBox(height: 5),
      const Text('Source: OAQ India mirror · CPCB / partner monitoring networks · unofficial, not AQI.in', style: TextStyle(color: muted, fontSize: 8)),
    ]));
  }

  Widget _metric(String title, String value, IconData icon, String note) => _cardBox(padding: 11, child: Row(children: [
    Icon(icon, color: green, size: 22), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w700)),
      Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
      Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 8)),
    ])),
  ]));
  Widget _stat(String value, String label, IconData icon) => _cardBox(padding: 10, child: Column(children: [Icon(icon, color: green), const SizedBox(height: 5), Text(value, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900)), Text(label, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 8))]));
  Widget _cardBox({required Widget child, double padding = 14}) => Container(width: double.infinity, padding: EdgeInsets.all(padding), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE8DE))), child: child);

  static const _zones = <String>['Overview','Farmhouse','Tomato Field','Vegetable Field','Corn Field','Animal Area','Water Tank','Storage'];
  Widget _farmPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('My Farm', 'Green Valley Farm · 12.5 ha'),
    const SizedBox(height: 12),
    SizedBox(height: 38, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _zones.length, separatorBuilder: (_,__)=>const SizedBox(width:7), itemBuilder:(context,i){
      final name=_zones[i]; final active=selectedZone==name;
      return ChoiceChip(label:Text(name,style:TextStyle(fontSize:10,fontWeight:FontWeight.w800,color:active?Colors.white:forest)),selected:active,onSelected:(_)=>setState(()=>selectedZone=name),selectedColor:forest,backgroundColor:card,side:BorderSide(color:active?forest:const Color(0xFFE4E6DC)),showCheckmark:false,padding:const EdgeInsets.symmetric(horizontal:5));
    })),
    const SizedBox(height: 10),
    _farmMap(),
    const SizedBox(height: 12),
    _zoneDetail(),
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

  Widget _farmMap() => LayoutBuilder(builder:(context,constraints){
    final w=constraints.maxWidth;
    return Container(height:330,width:double.infinity,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0xFFD7DDCC)),boxShadow:[BoxShadow(color:forest.withValues(alpha:.08),blurRadius:12,offset:const Offset(0,5))]),child:Stack(children:[
      Positioned.fill(child:GestureDetector(
        behavior:HitTestBehavior.opaque,
        onTapUp:(details){
          final x=details.localPosition.dx/w, y=details.localPosition.dy/330;
          String zone='Overview';
          // Hit regions mirror the actual parcels painted below (normalized 0–1).
          if(x>.06&&x<.43&&y>.06&&y<.41) zone='Farmhouse';
          else if(x>.57&&x<.94&&y>.05&&y<.38) zone='Water Tank';
          else if(x>.04&&x<.46&&y>.56&&y<.93) zone='Tomato Field';
          else if(x>.54&&x<.96&&y>.57&&y<.93) zone='Vegetable Field';
          else if(x>.56&&x<.96&&y>.52&&y<.57) zone='Corn Field';
          else if(x>.04&&x<.46&&y>.37&&y<.46) zone='Animal Area';
          else if(x>.56&&x<.96&&y>.37&&y<.46) zone='Storage';
          setState(()=>selectedZone=zone);
        },
        child:AnimatedBuilder(animation:ambient,builder:(_,__)=>CustomPaint(painter:_FarmMapPainter(selected:selectedZone,phase:ambient.value),size:Size.infinite)), 
      )),
      Positioned(left:12,top:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.9),borderRadius:BorderRadius.circular(20)),child:const Text('GREEN VALLEY  ·  12.5 ha',style:TextStyle(color:forest,fontSize:9,fontWeight:FontWeight.w900,letterSpacing:.6)))),
      Positioned(right:10,top:10,child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.9),shape:BoxShape.circle),child:const Icon(Icons.fullscreen,color:forest,size:17))),
      Positioned(left:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.92),borderRadius:BorderRadius.circular(20)),child:const Row(children:[Icon(Icons.touch_app,color:green,size:13),SizedBox(width:5),Text('Tap a field or building to explore',style:TextStyle(color:forest,fontSize:9,fontWeight:FontWeight.w700))]))),
      Positioned(right:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:6),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.92),borderRadius:BorderRadius.circular(20)),child:Text('${_zones.length-1} zones',style:const TextStyle(color:forest,fontSize:9,fontWeight:FontWeight.w800)))),
    ]));
  });

  Widget _zoneDetail(){
    final fieldCrops = selectedZone=='Tomato Field'
        ? farm!.crops.where((c)=>c.name.toLowerCase().contains('tomato') || c.field.toLowerCase().contains('tomato'))
        : selectedZone=='Vegetable Field'
            ? farm!.crops.where((c)=>['lettuce','carrot','potato','vegetable'].any((n)=>c.name.toLowerCase().contains(n)) || c.field.toLowerCase().contains('vegetable'))
            : selectedZone=='Corn Field'
                ? farm!.crops.where((c)=>c.name.toLowerCase().contains('corn') || c.field.toLowerCase().contains('corn'))
                : const <FarmCrop>[];
    final crop = fieldCrops.firstOrNull;
    String title=selectedZone,subtitle='Farm zone';
    IconData icon=Icons.landscape;
    if(selectedZone=='Overview'){title='Your whole farm';subtitle='12.5 hectares · 7 zones · ${farm!.crops.length} active crops';icon=Icons.map;}
    if(selectedZone=='Farmhouse'){subtitle='Farmhouse · Main residence';icon=Icons.home;}
    if(selectedZone=='Animal Area'){subtitle='${farm!.animals.length} animals · ${_avgHealth().round()}% average health';icon=Icons.pets;}
    if(selectedZone=='Water Tank'){subtitle='${farm!.waterLitres.round()} L stored · Water reserve';icon=Icons.water_drop;}
    if(selectedZone=='Storage'){subtitle='${farm!.feedKg.round()} kg feed · Farm supplies';icon=Icons.warehouse;}
    if(crop!=null){subtitle='${crop.name} · ${crop.progress.round()}% growth · ${crop.moisture.round()}% soil moisture';icon=Icons.grass;}
    return _cardBox(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:const Color(0xFFEAF0E3),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:green)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:15)),Text(subtitle,style:const TextStyle(color:muted,fontSize:9))])),if(crop!=null)Text('${crop.progress.round()}%',style:const TextStyle(color:forest,fontWeight:FontWeight.w900,fontSize:18))]),
      if(crop!=null)...[
        const SizedBox(height:11),
        ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:crop.progress/100,minHeight:7,color:green,backgroundColor:const Color(0xFFE7EAE1))),
        const SizedBox(height:8),
        Row(children:[
          _miniValue('Soil moisture', '${crop.moisture.round()}%'),
          _miniValue('Growth cycle', '${crop.daysToGrow} days'),
          _miniValue('Est. remaining', '${((100-crop.progress).clamp(0,100)/100*crop.daysToGrow).ceil()} days'),
        ]),
      ],
      if(crop==null && ['Tomato Field','Vegetable Field','Corn Field'].contains(selectedZone))...[
        const SizedBox(height:10),
        const Text('This plot is ready for planting. Add a crop to start its growth cycle.',style:TextStyle(color:muted,fontSize:10,height:1.4)),
        const SizedBox(height:8),
        SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addCrop,icon:const Icon(Icons.add),label:const Text('Plant a crop'),style:FilledButton.styleFrom(backgroundColor:forest))),
      ],
      if(selectedZone=='Animal Area')... [const SizedBox(height:10),Row(children:[Expanded(child:FilledButton(onPressed:()=>setState(()=>tab=2),style:FilledButton.styleFrom(backgroundColor:forest),child:const Text('Open livestock'))),const SizedBox(width:8),OutlinedButton(onPressed:_addAnimal,child:const Text('Raise animal'))])],
      if(selectedZone=='Water Tank')... [
        const SizedBox(height:10),
        LinearProgressIndicator(value:(farm!.waterLitres/10000).clamp(0,1),minHeight:7,color:const Color(0xFF4B9AB5),backgroundColor:const Color(0xFFE5ECEB)),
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

  Widget _miniValue(String label,String value)=>Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:muted,fontSize:8)),Text(value,style:const TextStyle(color:ink,fontWeight:FontWeight.w800,fontSize:10))]));
  Widget _exploreTile(IconData icon,String title,String subtitle,VoidCallback action)=>Material(color:card,borderRadius:BorderRadius.circular(14),child:InkWell(onTap:action,borderRadius:BorderRadius.circular(14),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Icon(icon,color:green,size:21),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:ink,fontSize:10,fontWeight:FontWeight.w900)),Text(subtitle,style:const TextStyle(color:muted,fontSize:8))])),const Icon(Icons.chevron_right,color:muted,size:17)]))));

  Widget _cropTile(FarmCrop crop, {bool compact = false}) => Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFECE8DE))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Container(width: 36,height:36,decoration:BoxDecoration(color:const Color(0xFFEAF0E3),borderRadius:BorderRadius.circular(11)),child:const Icon(Icons.eco,color:green)), const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(crop.name,style:const TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:12)),Text('${crop.field} · ${crop.daysToGrow} day growing cycle',style:const TextStyle(color:muted,fontSize:9))])), Text('${crop.progress.round()}%',style:const TextStyle(color:forest,fontWeight:FontWeight.w900))]),
    const SizedBox(height:10), ClipRRect(borderRadius:BorderRadius.circular(9),child:LinearProgressIndicator(value:crop.progress/100,minHeight:7,color:green,backgroundColor:const Color(0xFFE8EAE3))),
    const SizedBox(height:7), Row(children:[Text('Soil moisture ${crop.moisture.round()}%',style:const TextStyle(color:muted,fontSize:9)),const Spacer(),if(crop.progress>=100) const Text('Ready to harvest',style:TextStyle(color:green,fontSize:9,fontWeight:FontWeight.w800))]),
    if (!compact || true) ...[const SizedBox(height:8), Row(children:[Expanded(child:OutlinedButton(onPressed:()=>_waterSpecific(crop), child:const Text('Water',style:TextStyle(fontSize:10)))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:()=>_harvest(crop),style:FilledButton.styleFrom(backgroundColor:crop.progress>=100?forest:const Color(0xFF9BA79C)),child:Text(crop.progress>=100?'Harvest':'Growing',style:const TextStyle(fontSize:10))))])],
  ]));

  Widget _livestockPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('Livestock', 'Raise, feed and care for your animals', action: _iconButton(Icons.add, _addAnimal)),
    const SizedBox(height: 14),
    Row(children:[Expanded(child:_stat('${farm!.animals.length}','Total animals',Icons.pets)),const SizedBox(width:8),Expanded(child:_stat('${_avgHealth().round()}%','Health',Icons.favorite)),const SizedBox(width:8),Expanded(child:_stat('${farm!.feedKg.round()} kg','Feed stock',Icons.grass))]),
    const SizedBox(height:16),
    _section('Your animals', trailing: TextButton.icon(onPressed:_addAnimal,icon:const Icon(Icons.add,size:16),label:const Text('Raise animal'))),
    ...farm!.animals.map(_animalTile),
    const SizedBox(height:10),
    _cardBox(child: Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Feeding station',style:TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:15)),const SizedBox(height:5),Text('Feed available: ${farm!.feedKg.toStringAsFixed(1)} kg',style:const TextStyle(color:muted,fontSize:10)),const SizedBox(height:10),Wrap(spacing:7,runSpacing:7,children:['Cow','Chicken','Sheep','Goat'].map((type)=>FilledButton.tonal(onPressed:()=>_feedAnimals(type),child:Text('Feed $type s'))).toList()),const SizedBox(height:8),Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:_restockFeed,icon:const Icon(Icons.add,size:15),label:const Text('Restock +50 kg')))])),
  ]));

  double _avgHealth() => farm!.animals.isEmpty ? 100 : farm!.animals.map((a)=>a.health).reduce((a,b)=>a+b)/farm!.animals.length;
  Widget _animalTile(FarmAnimal animal) => Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:card,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFECE8DE))),child:Row(children:[
    Container(width:42,height:42,decoration:BoxDecoration(color:const Color(0xFFEAF0E3),borderRadius:BorderRadius.circular(13)),child:Icon(animal.type=='Cow'?Icons.pets:animal.type=='Chicken'?Icons.egg_alt:Icons.cruelty_free,color:green)),
    const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(animal.name,style:const TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:12)),Text('${animal.breed} · ${animal.type}',style:const TextStyle(color:muted,fontSize:9)),const SizedBox(height:5),Row(children:[Expanded(child:LinearProgressIndicator(value:animal.hunger/100,minHeight:5,color:const Color(0xFFD6A34F),backgroundColor:const Color(0xFFECEAE2))),const SizedBox(width:6),Text('Fed ${animal.hunger.round()}%',style:const TextStyle(color:muted,fontSize:8))])])),const SizedBox(width:8),Text('${animal.health.round()}%\nhealth',textAlign:TextAlign.center,style:const TextStyle(color:green,fontWeight:FontWeight.w900,fontSize:10))
  ]));

  Widget _cropsPage() => _scroll(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _heading('Crops & Harvest','Growth is simulated from live weather and soil moisture',action:_iconButton(Icons.add,_addCrop)),
    const SizedBox(height:14),
    _cardBox(child:Row(children:[const Icon(Icons.timelapse,color:green,size:30),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Growing season',style:TextStyle(color:ink,fontWeight:FontWeight.w900)),Text('Farm time: ${farm!.gameHours.floor()} hours · 1 real minute = 1 farm hour',style:const TextStyle(color:muted,fontSize:9))]))])),
    const SizedBox(height:14),_section('Active fields'),
    const SizedBox(height:8),...farm!.crops.map((c)=>_cropTile(c)),
    const SizedBox(height:12),_section('Activity log'),
    const SizedBox(height:8),...farm!.activity.take(15).map(_activityTile),
  ]));

  Widget _activityTile(String entry) {
    final parts=entry.split('|'); final msg=parts.length>1?parts.sublist(1).join('|'):entry;
    String time='Just now'; if(parts.length>1){try{time=DateFormat('d MMM · h:mm a').format(DateTime.parse(parts[0]).toUtc().add(const Duration(hours:5,minutes:30)));}catch(_){}}
    return Container(margin:const EdgeInsets.only(bottom:7),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:card,borderRadius:BorderRadius.circular(13)),child:Row(children:[const Icon(Icons.check_circle_outline,color:green,size:17),const SizedBox(width:8),Expanded(child:Text(msg,style:const TextStyle(color:ink,fontSize:10))),Text(time,style:const TextStyle(color:muted,fontSize:8))]));
  }

  Widget _profilePage() => _scroll(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    _heading('Farm Manager','Green Valley Farm · Srinagar, India'),
    const SizedBox(height:15),
    _cardBox(child:Column(children:[const CircleAvatar(radius:31,backgroundColor:Color(0xFFE3EDDF),child:Icon(Icons.agriculture,color:forest,size:31)),const SizedBox(height:8),const Text('Green Valley Farm',style:TextStyle(color:ink,fontWeight:FontWeight.w900,fontSize:16)),const Text('Simulation mode · IST (UTC+05:30)',style:TextStyle(color:muted,fontSize:10))])),
    const SizedBox(height:15),_section('Simulation settings'),
    ListTile(leading:const Icon(Icons.schedule,color:green),title:const Text('Farm clock',style:TextStyle(fontSize:12,fontWeight:FontWeight.w800)),subtitle:Text(DateFormat('h:mm:ss a').format(_istNow())+' IST',style:const TextStyle(fontSize:10)),trailing:const Icon(Icons.check_circle,color:green)),
    ListTile(leading:const Icon(Icons.cloud,color:green),title:const Text('Weather source',style:TextStyle(fontSize:12,fontWeight:FontWeight.w800)),subtitle:Text(weatherMessage,style:const TextStyle(fontSize:10))),
    ListTile(leading:const Icon(Icons.restart_alt,color:green),title:const Text('Start a new farm',style:TextStyle(fontSize:12,fontWeight:FontWeight.w800)),subtitle:const Text('Reset crops, livestock and resources',style:TextStyle(fontSize:10)),onTap:_resetFarm),
    const SizedBox(height:10),const Text('Your progress is saved automatically on this device. The farm continues to advance while the app is open.',style:TextStyle(color:muted,fontSize:10,height:1.5)),
  ]));

  Widget _navigation() {
    const items=[(Icons.home_rounded,'Home'),(Icons.grid_view_rounded,'Farm'),(Icons.pets_rounded,'Livestock'),(Icons.agriculture_rounded,'Crops'),(Icons.person_outline,'Profile')];
    return Container(decoration:const BoxDecoration(color:card,border:Border(top:BorderSide(color:Color(0xFFE9E4D9)))),padding:const EdgeInsets.fromLTRB(5,7,5,5),child:Row(children:List.generate(items.length,(i){final it=items[i];final active=tab==i;return Expanded(child:InkWell(onTap:()=>setState(()=>tab=i),child:Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(it.$1,color:active?forest:muted,size:21),const SizedBox(height:3),Text(it.$2,style:TextStyle(color:active?forest:muted,fontSize:9,fontWeight:active?FontWeight.w900:FontWeight.w600))]))));})));
  }

  Future<void> _waterCrop(FarmCrop crop) async {
    double litres=350;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:Text('Water ${crop.field}'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Soil moisture: ${crop.moisture.round()}%'),const SizedBox(height:12),Text('${litres.round()} litres'),Slider(value:litres,min:100,max:1200,divisions:22,label:'${litres.round()} L',onChanged:(v)=>setDialog(()=>litres=v)),Text('Tank remaining: ${farm!.waterLitres.round()} L')]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Start watering'))])));
    if(ok==true){try{farm!.water(crop,litres);await _save();_toast('Watering completed · ${litres.round()} L used');}catch(e){_toast(e.toString());}}
  }
  void _waterFirstCrop() { if(farm!.crops.isEmpty){_toast('Plant a crop first');return;} _waterSpecific(farm!.crops.first); }
  Future<void> _waterSpecific(FarmCrop crop)=>_waterCrop(crop);

  Future<void> _feedAnimals(String type) async {
    final count=farm!.animals.where((a)=>a.type==type).length;
    if(count==0){_toast('No $type s on your farm yet. Raise one first.');return;}
    double kg=(count*.8).clamp(.5,20).toDouble();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:Text('Feed $type s'),content:Column(mainAxisSize:MainAxisSize.min,children:[Text('$count animals will receive feed.'),const SizedBox(height:12),Text('${kg.toStringAsFixed(1)} kg'),Slider(value:kg,min:.5,max:20,divisions:39,onChanged:(v)=>setDialog(()=>kg=v)),Text('Available: ${farm!.feedKg.toStringAsFixed(1)} kg')]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Feed animals'))])));
    if(ok==true){try{farm!.feed(type,kg);await _save();_toast('$type s fed successfully');}catch(e){_toast(e.toString());}}
  }

  Future<void> _refillWater() async { setState(()=>farm!.waterLitres=(farm!.waterLitres+1000).clamp(0,10000).toDouble()); farm!.log('Refilled the water tank with 1,000 L.'); await _save(); _toast('Water tank refilled'); }
  Future<void> _restockFeed() async { setState(()=>farm!.feedKg+=50); farm!.log('Restocked 50 kg of animal feed.'); await _save(); _toast('50 kg feed added to storage'); }

  Future<void> _addAnimal() async {
    String type='Cow';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Raise an animal'),content:DropdownButtonFormField<String>(value:type,items:['Cow','Chicken','Sheep','Goat'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setDialog(()=>type=v??'Cow')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Add to farm'))])));
    if(ok==true){setState(()=>farm!.addAnimal(type));await _save();_toast('New $type added to your farm');}
  }

  Future<void> _addCrop() async {
    String name='Lettuce';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(title:const Text('Plant a crop'),content:DropdownButtonFormField<String>(value:name,items:['Lettuce','Carrots','Potatoes','Tomatoes','Corn','Wheat'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setDialog(()=>name=v??'Lettuce')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Plant crop'))])));
    if(ok==true){setState(()=>farm!.addCrop(name));await _save();_toast('$name planted. Growth has started.');}
  }

  Future<void> _harvest(FarmCrop crop) async {try{farm!.harvest(crop);setState((){});await _save();_toast('Harvest recorded');}catch(e){_toast(e.toString());}}
  Future<void> _resetFarm() async {final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Start a new farm?'),content:const Text('This permanently resets your local simulation progress.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Keep farm')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Reset farm'))]));if(ok==true){await store.reset();final fresh=FarmSimulation()..lastTick=DateTime.now().toUtc();setState(()=>farm=fresh);await store.save(fresh);setState(()=>tab=0);}}
  Future<void> _save() async {setState((){});await store.save(farm!);}
  void _toast(String text){if(!mounted)return;ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text),backgroundColor:forest,behavior:SnackBarBehavior.floating));}
}


class _HomeFarmScenePainter extends CustomPainter {
  _HomeFarmScenePainter({required this.phase});
  final double phase;
  @override
  void paint(Canvas canvas, Size size) {
    final sx=size.width/360, sy=size.height/190;
    canvas.save(); canvas.scale(sx,sy);
    final sky=Paint()..shader=const LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0xFFB7D9D4),Color(0xFF80B7A0)]).createShader(const Rect.fromLTWH(0,0,360,190));
    canvas.drawRect(const Rect.fromLTWH(0,0,360,190),sky);
    canvas.drawCircle(const Offset(300,48),22+math.sin(phase*math.pi*2)*1.2,Paint()..color=const Color(0xFFFFE5A2));
    final far=Path()..moveTo(0,105)..quadraticBezierTo(65,58,125,100)..quadraticBezierTo(190,48,255,100)..quadraticBezierTo(310,67,360,96)..lineTo(360,190)..lineTo(0,190)..close();
    canvas.drawPath(far,Paint()..color=const Color(0xFF6F9B70));
    final near=Path()..moveTo(0,132)..quadraticBezierTo(100,96,180,132)..quadraticBezierTo(270,92,360,130)..lineTo(360,190)..lineTo(0,190)..close();
    canvas.drawPath(near,Paint()..color=const Color(0xFF477A50));
    // Small farmhouse and barn roof.
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(226,91,62,45),const Radius.circular(4)),Paint()..color=const Color(0xFFE9D9B8));
    final roof=Path()..moveTo(218,98)..lineTo(257,68)..lineTo(296,98)..close();
    canvas.drawPath(roof,Paint()..color=const Color(0xFFB65F49));
    canvas.drawRect(const Rect.fromLTWH(252,112,13,24),Paint()..color=const Color(0xFF76533B));
    canvas.drawRect(const Rect.fromLTWH(232,105,12,11),Paint()..color=const Color(0xFF9CC9D0));
    // Orchard trees.
    for(final p in [const Offset(205,111),const Offset(310,116),const Offset(330,104),const Offset(190,125)]){
      canvas.drawRect(Rect.fromLTWH(p.dx-2,p.dy,4,13),Paint()..color=const Color(0xFF75533B));
      canvas.save(); canvas.translate(p.dx,p.dy); canvas.rotate(math.sin(phase*math.pi*2+p.dx)*.035);
      canvas.drawCircle(Offset.zero,9,Paint()..color=const Color(0xFF315F3C));
      canvas.drawCircle(const Offset(-3,-3),6,Paint()..color=const Color(0xFF79A95C)); canvas.restore();
    }
    // Foreground cultivated rows.
    final rows=Paint()..color=const Color(0xFFB68B55)..strokeWidth=2..strokeCap=StrokeCap.round;
    for(int i=0;i<7;i++){
      final y=148+i*8.0;
      canvas.drawLine(Offset(12,y),Offset(174,y-5),rows);
      for(int j=0;j<8;j++){
        final x=20+j*20.0+(i.isEven?0:5)+math.sin(phase*math.pi*2+i*.7+j*.18)*.7;
        canvas.drawOval(Rect.fromCenter(center:Offset(x,y-3),width:7,height:3),Paint()..color=i.isEven?const Color(0xFFB8D16F):const Color(0xFF8EBC62));
      }
    }
    // Soft clouds.
    final cloud=Paint()..color=Colors.white.withValues(alpha:.42);
    final drift=(phase*115)%390-15;
    canvas.drawCircle(Offset(62+drift,42),10,cloud);canvas.drawCircle(Offset(75+drift,38),13,cloud);canvas.drawCircle(Offset(89+drift,43),9,cloud);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _HomeFarmScenePainter oldDelegate)=>oldDelegate.phase!=phase;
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
    c.save(); c.translate(x,y); c.scale(scale);
    c.drawOval(Rect.fromCenter(center:Offset.zero,width:19,height:10),Paint()..color=const Color(0xFFF4EBDD));
    c.drawCircle(const Offset(9,-1),4.2,Paint()..color=const Color(0xFFE9D9C7));
    c.drawCircle(const Offset(11,-2),.7,Paint()..color=ink);
    c.drawOval(const Rect.fromLTWH(-5,-4,6,5),Paint()..color=const Color(0xFF5B5148));
    final legs=Paint()..color=const Color(0xFF5D5146)..strokeWidth=1.5..strokeCap=StrokeCap.round;
    for(int i=0;i<4;i++){final lx=-6+i*4.0;final swing=(i.isEven?step:-step);c.drawLine(Offset(lx,3),Offset(lx+swing,7),legs);}
    c.restore();
  }
  void _drawChicken(Canvas c,double x,double y,double step){
    c.save();c.translate(x,y);c.drawOval(Rect.fromCenter(center:Offset.zero,width:8,height:6),Paint()..color=const Color(0xFFFFF5D9));c.drawCircle(const Offset(4,-2),2.5,Paint()..color=const Color(0xFFFFF5D9));c.drawCircle(const Offset(6,-2),.7,Paint()..color=ink);c.drawCircle(const Offset(4,-5),1.3,Paint()..color=const Color(0xFFC95B45));final leg=Paint()..color=const Color(0xFFB87938)..strokeWidth=1;c.drawLine(Offset(-1,2),Offset(-1+step,5),leg);c.drawLine(const Offset(2,2),Offset(2-step,5),leg);c.restore();
  }
  void _plot(Canvas c,Rect r,String zone){c.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(0,3)),const Radius.circular(8)),_shadow);c.drawRRect(RRect.fromRectAndRadius(r,const Radius.circular(8)),_edge);c.drawRRect(RRect.fromRectAndRadius(r.deflate(3),const Radius.circular(6)),_soil);}
  void _cropRows(Canvas c,Rect r,{required int rows,required int plants,required int kind}){
    final furrow=Paint()..color=const Color(0xFFB99A70)..strokeWidth=1.5;
    final stem=Paint()..color=const Color(0xFF416F3B)..strokeWidth=1.3..strokeCap=StrokeCap.round;
    final fruit=Paint()..color=const Color(0xFFD95F48);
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
  void _tree(Canvas c,double x,double y,{double r=8}){c.drawCircle(Offset(x+2,y+3),r+1,_shadow);c.drawCircle(Offset(x,y),r,_edge);c.drawCircle(Offset(x-2,y-2),r*.7,_lightLeaf);}
  @override
  bool shouldRepaint(covariant _FarmMapPainter old)=>old.selected!=selected||old.phase!=phase;
}
