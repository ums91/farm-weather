# FarmWeather

A realistic, responsive farming weather dashboard built with Flutter Web.

## Starter source

The initial Flutter source bundle is provided in `farm-weather-source.zip`. Extract it to inspect the complete project structure. The GitHub Actions workflow builds the extracted Flutter project and deploys it to GitHub Pages.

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
