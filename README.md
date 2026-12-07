# FarmWeather

A realistic, responsive farming weather dashboard built with Flutter Web.

## Stack

- Flutter Web / Dart
- Open-Meteo Geocoding API
- Open-Meteo Forecast API

## Local development

Extract `farm-weather-source.zip`, enter the `farm-weather` directory, then run:

```bash
flutter pub get
flutter run -d chrome
```

## Deployment

Enable **GitHub Actions** under Settings → Pages. Pushes to `main` trigger the deployment workflow.

Weather data: [Open-Meteo](https://open-meteo.com/).
