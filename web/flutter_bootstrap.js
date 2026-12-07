{{flutter_js}}
{{flutter_build_config}}

// Our own service worker, only for push notifications (ADR 0030). Flutter's is deprecated and only removes itself,
// so serviceWorkerSettings is left out.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('sw.js').catch((e) => console.warn('Service worker not registered:', e));
}

// CanvasKit comes from this site instead of Google's CDN, so the app loads from one place.
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
});
