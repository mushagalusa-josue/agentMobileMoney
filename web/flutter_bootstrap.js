{{flutter_js}}
{{flutter_build_config}}

// Keep rendering resources local for LAN-only installations.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: 'canvaskit/',
    fontFallbackBaseUrl: 'fonts/'
  }
});
