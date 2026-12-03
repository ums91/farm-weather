import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:farm_weather/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Farm simulation renders its navigation and IST greeting', (tester) async {
    await tester.pumpWidget(const FarmWeatherApp());
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('Good '), findsOneWidget);
    expect(find.textContaining('Green Valley Farm'), findsWidgets);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Farm'), findsOneWidget);
    expect(find.text('Livestock'), findsOneWidget);
    expect(find.text('Crops'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('Livestock screen exposes animal raising and feeding actions', (tester) async {
    await tester.pumpWidget(const FarmWeatherApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Livestock'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Your animals'), findsOneWidget);
    expect(find.text('Raise animal'), findsOneWidget);
    expect(find.text('Feeding station'), findsOneWidget);
  });
}
