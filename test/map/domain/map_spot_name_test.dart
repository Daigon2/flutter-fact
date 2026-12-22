import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Punkt [north] und [east] Meter neben dem Marienplatz.
MapPosition _at(double north, double east) => MapPosition(
  latitude: 48.13716 + north / 111195,
  longitude: 11.57549 + east / (111195 * 0.66735),
);

MapNamedFeature _street(String name, List<MapPosition> line) => MapNamedFeature(
  name: name,
  kind: MapSpotNameKind.street,
  lines: <List<MapPosition>>[line],
);

MapNamedFeature _place(String name, MapPosition at) => MapNamedFeature(
  name: name,
  kind: MapSpotNameKind.place,
  lines: <List<MapPosition>>[
    <MapPosition>[at],
  ],
);

void main() {
  final MapPosition here = _at(0, 0);

  test('zählt der Abstand zum Verlauf, nicht zu den Eckpunkten', () {
    final MapSpotName? name = nearestSpotName(<MapNamedFeature>[
      _street('Eckpunkt nah', <MapPosition>[_at(30, 0), _at(300, 0)]),
      _street('Verlauf näher', <MapPosition>[_at(10, -500), _at(10, 500)]),
    ], here);
    expect(name, (name: 'Verlauf näher', kind: MapSpotNameKind.street));
  });

  test('geht eine nahe Straße vor einem noch näheren Ort', () {
    final MapSpotName? name = nearestSpotName(<MapNamedFeature>[
      _place('München', _at(1, 0)),
      _street('Marienplatz', <MapPosition>[_at(50, -9), _at(50, 9)]),
    ], here);
    expect(name?.name, 'Marienplatz');
  });

  test('ist eine Straße jenseits von 60 Metern keine Auskunft', () {
    final MapSpotName? name = nearestSpotName(<MapNamedFeature>[
      _street('Bergstraße', <MapPosition>[_at(64, -9), _at(64, 9)]),
      _place('Erling', _at(815, 0)),
      _place('Andechs', _at(32, 0)),
    ], here);
    expect(name, (name: 'Andechs', kind: MapSpotNameKind.place));
  });

  test('bleibt es still, wenn alles weit weg ist', () {
    // So sieht es mitten im Ammersee aus, und gleich nach einem Sprung.
    expect(
      nearestSpotName(<MapNamedFeature>[
        _place('Ried', _at(2003, 0)),
        _street('Amalienstraße', <MapPosition>[_at(35443, 0)]),
      ], here),
      isNull,
    );
    expect(nearestSpotName(const <MapNamedFeature>[], here), isNull);
  });

  test('rechnet Längengrade in München kürzer als Breitengrade', () {
    // 0,0007 Grad: nach Osten 52 Meter, nach Norden 78.
    const MapPosition at = MapPosition(latitude: 48, longitude: 11);
    const MapPosition east = MapPosition(latitude: 48, longitude: 11.0007);
    const MapPosition north = MapPosition(latitude: 48.0007, longitude: 11);
    expect(
      nearestSpotName(<MapNamedFeature>[
        _street('Ost', <MapPosition>[east]),
      ], at)?.name,
      'Ost',
    );
    expect(
      nearestSpotName(<MapNamedFeature>[
        _street('Nord', <MapPosition>[north]),
      ], at),
      isNull,
    );
  });
}
