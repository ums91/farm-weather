import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/main.dart';

void main() {
  testWidgets('Farm app renders its main navigation and home screen', (tester) async {
    await tester.pumpWidget(const FarmWeatherApp());

    expect(find.text('Good morning ☀️'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Farm'), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Harvest'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
