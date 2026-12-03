import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/farm_weather.dart';
import '../services/weather_service.dart';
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

class _FarmAppScreenState extends State<FarmAppScreen> {
  int tab = 0;
  final store = FarmSimulationStore();
  final weatherService = WeatherService();
  FarmSimulation? farm;
  FarmWeather? weather;
  bool loading = true, weatherLoading = true;
  Timer? ticker;
  String weatherMessage = 'Fetching live farm weather…';

  @override
  void initState() {
    super.initState();
    _initialize();
    _loadWeather();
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

  void _advance() {
    if (farm == null || !mounted) return;
    farm!.advance(temperature: weather?.temperature ?? 24, humidity: weather?.humidity ?? 55, raining: (weather?.daily.first.rainChance ?? 0) > 65);
    setState(() {});
    store.save(farm!);
  }

  @override
  void dispose() { ticker?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (loading || farm == null) return const Scaffold(backgroundColor: paper, body: Center(child: CircularProgressIndicator(color: forest)));
    final pages = [_home(), _farmPage(), _livestockPage(), _cropsPage(), _profilePage()];
    return Scaffold(backgroundColor: paper, body: SafeArea(child: Column(children: [
      Expanded(child: IndexedStack(index: tab, children: pages)),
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
    const SizedBox(height: 16),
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
      Positioned(right: 23, top: 20, child: Icon(Icons.wb_sunny_rounded, size: 68, color: Colors.amber.shade100)),
      Positioned(left: 16, top: 15, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .88), borderRadius: BorderRadius.circular(20)), child: const Text('📍 Green Valley · Srinagar', style: TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800)))),
      Positioned(left: 17, bottom: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(weather == null ? (weatherLoading ? '…°C' : '24°C') : '${weather!.temperature.round()}°C', style: const TextStyle(color: Colors.white, fontSize: 43, fontWeight: FontWeight.w900, height: 1)),
        const SizedBox(height: 4), Text(weather?.condition ?? (weatherLoading ? 'Checking weather' : 'Fair conditions · demo weather'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
        Text(weatherMessage, style: const TextStyle(color: Colors.white70, fontSize: 9)),
      ])),
      Positioned(right: 18, bottom: 20, child: const Icon(Icons.agriculture, color: Colors.white70, size: 47)),
    ]),
  ));

  Widget _metric(String title, String value, IconData icon, String note) => _cardBox(padding: 11, child: Row(children: [
    Icon(icon, color: green, size: 22), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w700)),
      Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
      Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 8)),
    ])),
  ]));
  Widget _stat(String value, String label, IconData icon) => _cardBox(padding: 10, child: Column(children: [Icon(icon, color: green), const SizedBox(height: 5), Text(value, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w900)), Text(label, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 8))]));
  Widget _cardBox({required Widget child, double padding = 14}) => Container(width: double.infinity, padding: EdgeInsets.all(padding), decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE8DE))), child: child);

  Widget _farmPage() => _scroll(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _heading('My Farm', 'Green Valley Farm · 12.5 ha'),
    const SizedBox(height: 14),
    _farmMap(),
    const SizedBox(height: 14),
    _section('Fields & crops', trailing: TextButton.icon(onPressed: _addCrop, icon: const Icon(Icons.add, size: 16), label: const Text('Plant'))),
    ...farm!.crops.map((c) => _cropTile(c, compact: true)),
    const SizedBox(height: 12),
    _cardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Water tank', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 15)),
      const SizedBox(height: 5), Text('${farm!.waterLitres.round()} litres available', style: const TextStyle(color: muted, fontSize: 10)),
      const SizedBox(height: 8), LinearProgressIndicator(value: (farm!.waterLitres / 10000).clamp(0,1), minHeight: 8, color: const Color(0xFF4B9AB5), backgroundColor: const Color(0xFFE5ECEB)),
      const SizedBox(height: 10), Row(children:[Expanded(child:FilledButton.icon(onPressed:_waterFirstCrop,icon:const Icon(Icons.water_drop),label:const Text('Water a field'),style:FilledButton.styleFrom(backgroundColor:forest))),const SizedBox(width:8),OutlinedButton(onPressed:_refillWater,child:const Text('Refill +1,000 L',style:TextStyle(fontSize:10))) ]),
    ])),
  ]));

  Widget _farmMap() => Container(height: 205, decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [Color(0xFF9FBD80), Color(0xFF6D9A62)])), child: Stack(children: [
    Positioned.fill(child: CustomPaint(painter: _MapPainter())),
    _mapPin(.18,.24,'Farmhouse',Icons.home), _mapPin(.68,.22,'Crop fields',Icons.grass), _mapPin(.2,.72,'Livestock',Icons.pets), _mapPin(.72,.72,'Water tank',Icons.water_drop),
    const Positioned(left: 12, top: 10, child: Text('GREEN VALLEY FARM MAP', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1))),
  ]));
  Widget _mapPin(double x,double y,String label,IconData icon) => Positioned(left: x*MediaQuery.of(context).size.width*.82, top: y*205, child: GestureDetector(onTap: () => setState(() => tab = label == 'Livestock' ? 2 : 3), child: Column(children: [Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:.15), blurRadius: 5)]), child: Icon(icon, color: forest, size: 18)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 3)]))])));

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

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas,Size s){final p=Paint();p.color=const Color(0xFFB8A47D);canvas.drawRect(Rect.fromLTWH(s.width*.46,0,s.width*.08,s.height),p);canvas.drawRect(Rect.fromLTWH(0,s.height*.45,s.width,s.height*.08),p);for(int r=0;r<4;r++){for(int c=0;c<6;c++){p.color=const Color(0xFF477D48);canvas.drawCircle(Offset(s.width*(.08+c*.055),s.height*(.12+r*.06)),2.5,p);canvas.drawCircle(Offset(s.width*(.59+c*.055),s.height*(.12+r*.06)),2.5,p);}}}
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate)=>false;
}
