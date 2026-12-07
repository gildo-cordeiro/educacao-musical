{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: Flutter's own service worker is deprecated and only unregisters itself.
// CanvasKit comes from this site instead of Google's CDN, so the app loads from one place.
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
});
