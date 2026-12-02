import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/main.dart';

void main() {
  testWidgets('FarmWeather renders the dashboard shell', (tester) async {
    await tester.pumpWidget(const FarmWeatherApp());

    expect(find.text('FarmWeather'), findsOneWidget);
    expect(find.text('FIELD CONDITIONS'), findsOneWidget);
  });
}
