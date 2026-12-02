import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/main.dart';

void main() {
  testWidgets('FarmWeather app shows initial dashboard prompt', (tester) async {
    await tester.pumpWidget(const FarmWeatherApp());
    expect(find.text('FarmWeather'), findsOneWidget);
    expect(find.text('Your farm, at a glance'), findsOneWidget);
    expect(find.text('Choose farm location'), findsOneWidget);
  });
}
