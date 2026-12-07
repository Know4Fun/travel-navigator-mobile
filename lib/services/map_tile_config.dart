/// Build-time map tile provider resolution implementing ADR-0007.
class MapTileConfig {
  const MapTileConfig({
    required this.urlTemplate,
    required this.attribution,
    required this.providerLabel,
  });

  static const defaultOsmUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const defaultOsmAttribution = '© OpenStreetMap contributors';
  static const mapTilerAttribution =
      '© MapTiler © OpenStreetMap contributors';

  final String urlTemplate;
  final String attribution;
  final String providerLabel;

  /// Resolves tile URL and required attribution from compile-time defines.
  factory MapTileConfig.fromEnvironment() {
    const explicitUrl = String.fromEnvironment('MAP_TILE_URL');
    const legacyOsmUrl = String.fromEnvironment('OSM_TILE_URL');
    const mapTilerKey = String.fromEnvironment('MAPTILER_API_KEY');
    const explicitAttribution = String.fromEnvironment('MAP_TILE_ATTRIBUTION');
    return MapTileConfig.resolve(
      explicitUrl: explicitUrl.isNotEmpty ? explicitUrl : legacyOsmUrl,
      mapTilerApiKey: mapTilerKey,
      explicitAttribution: explicitAttribution,
    );
  }

  /// Pure helper for deterministic unit testing of provider fallback rules.
  factory MapTileConfig.resolve({
    String explicitUrl = '',
    String mapTilerApiKey = '',
    String explicitAttribution = '',
  }) {
    final trimmedUrl = explicitUrl.trim();
    final trimmedKey = mapTilerApiKey.trim();
    final trimmedAttr = explicitAttribution.trim();

    if (trimmedUrl.isNotEmpty) {
      final isMapTiler = trimmedUrl.contains('maptiler.com');
      return MapTileConfig(
        urlTemplate: trimmedUrl,
        attribution: trimmedAttr.isNotEmpty
            ? trimmedAttr
            : (isMapTiler ? mapTilerAttribution : defaultOsmAttribution),
        providerLabel: isMapTiler ? 'MapTiler' : 'Custom',
      );
    }

    if (trimmedKey.isNotEmpty) {
      return MapTileConfig(
        urlTemplate:
            'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}.png?key=$trimmedKey',
        attribution: trimmedAttr.isNotEmpty ? trimmedAttr : mapTilerAttribution,
        providerLabel: 'MapTiler Streets',
      );
    }

    return MapTileConfig(
      urlTemplate: defaultOsmUrl,
      attribution: trimmedAttr.isNotEmpty ? trimmedAttr : defaultOsmAttribution,
      providerLabel: 'OpenStreetMap',
    );
  }
}
