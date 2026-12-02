import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm_weather/main.dart';

void main() {
  testWidgets('FarmWeather renders the responsive dashboard shell', (tester) async {
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FarmWeatherApp());

    expect(find.text('FarmWeather'), findsOneWidget);
    expect(find.text('FIELD CONDITIONS'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
  });
}
