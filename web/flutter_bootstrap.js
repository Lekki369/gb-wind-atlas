{{flutter_js}}
{{flutter_build_config}}

const loading = document.getElementById('loading');
const couldNotStart = () => {
  loading.lastElementChild.textContent = 'The map could not start. Reload the page to try again.';
};
// A script that fails to download only reports it to listeners that capture.
addEventListener('error', couldNotStart, { capture: true });
addEventListener('unhandledrejection', couldNotStart);
addEventListener('flutter-first-frame', () => loading.remove(), { once: true });

// CanvasKit comes from this site, so that it can be copied for offline use.
_flutter.loader.load({ config: { canvasKitBaseUrl: 'canvaskit/' } });

if ('serviceWorker' in navigator) {
  addEventListener('flutter-first-frame', async () => {
    await navigator.serviceWorker.register('offline_worker.js');
    const { active } = await navigator.serviceWorker.ready;
    // Files loaded before the worker started, and those for the other pages.
    active.postMessage([
      document.baseURI,
      ...performance.getEntriesByType('resource').map((entry) => entry.name),
      ...['calm_days', 'climate', 'el_nino_impacts', 'gb_map', 'turbines', 'uk_wind', 'wind_farms', 'wind_model', 'world_land'].map(
        (name) => new URL(`assets/assets/${name}.json`, document.baseURI).href,
      ),
    ]);
  }, { once: true });
}
