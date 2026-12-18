{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  config: {
    // Privacy: keep every request on the Folding Table server. Flutter would
    // otherwise fetch fallback fonts from Google's font CDN for characters
    // our bundled fonts lack. (CanvasKit is bundled by building with
    // --no-web-resources-cdn.)
    fontFallbackBaseUrl: 'assets/fallback-fonts/',
  },
});
