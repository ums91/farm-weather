{{flutter_js}}
{{flutter_build_config}}

Promise.resolve(_flutter.loader.load({
  onEntrypointLoaded: async function(engineInitializer) {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
      window.__farmWeatherReady = true;
      const panel = document.getElementById('app-loading');
      if (panel) panel.remove();
    } catch (error) {
      window.__farmWeatherShowError?.(error && (error.stack || error.message) || error);
      console.error('FarmWeather startup failed:', error);
    }
  }
})).catch(function(error) {
  window.__farmWeatherShowError?.(error && (error.stack || error.message) || error);
  console.error('Flutter loader failed:', error);
});
