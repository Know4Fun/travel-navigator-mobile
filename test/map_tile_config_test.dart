import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/services/map_tile_config.dart';

void main() {
  test('defaults to OpenStreetMap with required attribution', () {
    final config = MapTileConfig.resolve();
    expect(config.urlTemplate, MapTileConfig.defaultOsmUrl);
    expect(config.attribution, MapTileConfig.defaultOsmAttribution);
    expect(config.providerLabel, 'OpenStreetMap');
  });

  test('resolves MapTiler Streets when API key is provided', () {
    final config = MapTileConfig.resolve(mapTilerApiKey: 'test-key-123');
    expect(
      config.urlTemplate,
      'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}.png?key=test-key-123',
    );
    expect(config.attribution, MapTileConfig.mapTilerAttribution);
    expect(config.providerLabel, 'MapTiler Streets');
  });

  test('explicit tile URL and attribution override defaults', () {
    final config = MapTileConfig.resolve(
      explicitUrl: 'https://tiles.example.com/{z}/{x}/{y}.png',
      explicitAttribution: '© Example Tiles',
    );
    expect(config.urlTemplate, 'https://tiles.example.com/{z}/{x}/{y}.png');
    expect(config.attribution, '© Example Tiles');
  });
}
