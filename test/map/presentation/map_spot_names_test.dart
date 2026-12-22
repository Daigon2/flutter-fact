import 'dart:async';

import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/presentation/map_spot_names.dart';
import 'package:flutter_test/flutter_test.dart';

const MapPosition _here = MapPosition(latitude: 48, longitude: 11);

Map<String, Object?> _feature(
  String kind,
  Map<String, Object?> names,
  String type,
  Object? coordinates,
) => <String, Object?>{
  'type': 'Feature',
  'properties': <String, Object?>{'class': kind, ...names},
  'geometry': <String, Object?>{'type': type, 'coordinates': coordinates},
};

Map<String, Object?> _street(String name, {String kind = 'minor'}) => _feature(
  kind,
  <String, Object?>{'name': name},
  'LineString',
  <Object?>[
    <Object?>[10.999, 48],
    <Object?>[11.001, 48],
  ],
);

Map<String, Object?> _village(String name) => _feature(
  'village',
  <String, Object?>{'name': name},
  'Point',
  <Object?>[11.001, 48.001],
);

/// Antwortet je Ebene der Reihe nach, die letzte Antwort bleibt.
class _Tiles {
  _Tiles({
    this.streets = const <List<Object?>>[<Object?>[]],
    this.places = const <List<Object?>>[<Object?>[]],
  });

  final List<List<Object?>> streets;
  final List<List<Object?>> places;
  final List<String> asked = <String>[];

  Future<List<Object?>> query(String layer) async {
    final int before = asked.where((String l) => l == layer).length;
    asked.add(layer);
    final List<List<Object?>> answers = layer == 'place' ? places : streets;
    return answers[before < answers.length ? before : answers.length - 1];
  }
}

Future<MapSpotName?> _ask(_Tiles tiles, {bool Function()? isCurrent}) =>
    MapSpotNames(
      tiles.query,
    ).nameAt(_here, languageCode: 'de', isCurrent: isCurrent ?? () => true);

void main() {
  group('nameAt', () {
    testWidgets('fragt nach einer nahen Straße nicht noch die Orte', (
      WidgetTester tester,
    ) async {
      final _Tiles tiles = _Tiles(
        streets: <List<Object?>>[
          <Object?>[_street('Besengassl')],
        ],
      );
      final Future<MapSpotName?> name = _ask(tiles);
      await tester.pump(Duration.zero);
      expect((await name)?.name, 'Besengassl');
      expect(tiles.asked, <String>['transportation_name']);
    });

    testWidgets('wartet nach einem Sprung auf die neuen Kacheln', (
      WidgetTester tester,
    ) async {
      final _Tiles tiles = _Tiles(
        streets: <List<Object?>>[
          <Object?>[],
          <Object?>[_street('Obere Brücke')],
        ],
        places: <List<Object?>>[
          <Object?>[_village('Bamberg')],
        ],
      );
      final Future<MapSpotName?> name = _ask(tiles);
      await tester.pump(Duration.zero);
      await tester.pump(mapSpotNamePauses[1]);
      expect(await name, (name: 'Obere Brücke', kind: MapSpotNameKind.street));
    });

    testWidgets('nennt den Ort, wenn auch am Ende keine Straße da ist', (
      WidgetTester tester,
    ) async {
      final _Tiles tiles = _Tiles(
        places: <List<Object?>>[
          <Object?>[_village('Andechs')],
        ],
      );
      final Future<MapSpotName?> name = _ask(tiles);
      for (final Duration pause in mapSpotNamePauses) {
        await tester.pump(pause);
      }
      expect(await name, (name: 'Andechs', kind: MapSpotNameKind.place));
      expect(tiles.asked, hasLength(2 * mapSpotNamePauses.length));
    });

    testWidgets('hört auf, sobald die Karte weiterbewegt wurde', (
      WidgetTester tester,
    ) async {
      bool current = true;
      final _Tiles tiles = _Tiles(
        places: <List<Object?>>[
          <Object?>[_village('Andechs')],
        ],
      );
      final Future<MapSpotName?> name = _ask(tiles, isCurrent: () => current);
      await tester.pump(Duration.zero);
      final int asked = tiles.asked.length;
      current = false;
      await tester.pump(mapSpotNamePauses[1]);
      expect(await name, isNull);
      expect(tiles.asked, hasLength(asked));
    });

    testWidgets('verwirft eine Antwort, die zu spät kommt', (
      WidgetTester tester,
    ) async {
      bool current = true;
      final Completer<List<Object?>> tiles = Completer<List<Object?>>();
      final Future<MapSpotName?> name = MapSpotNames(
        (_) => tiles.future,
      ).nameAt(_here, languageCode: 'de', isCurrent: () => current);
      await tester.pump(Duration.zero);
      current = false;
      tiles.complete(<Object?>[_street('Alt')]);
      expect(await name, isNull);
    });
  });

  group('mapNamedFeatureOf', () {
    String? nameOf(Map<String, Object?> names, String languageCode) =>
        mapNamedFeatureOf(
          _feature('city', names, 'Point', <Object?>[12.48, 41.9]),
          MapSpotNameKind.place,
          languageCode,
        )?.name;

    test('nimmt den Namen in der Sprache der App, sonst den lateinischen', () {
      const Map<String, Object?> rome = <String, Object?>{
        'name': 'Roma',
        'name:de': 'Rom',
        'name:latin': 'Roma',
      };
      expect(nameOf(rome, 'de'), 'Rom');
      expect(nameOf(rome, 'en'), 'Roma');
      expect(nameOf(const <String, Object?>{'name': 'Αθήνα'}, 'de'), 'Αθήνα');
    });

    test('lässt Fähren und Länder weg', () {
      expect(
        mapNamedFeatureOf(
          _street('Herrsching - Dießen', kind: 'ferry'),
          MapSpotNameKind.street,
          'de',
        ),
        isNull,
      );
      expect(
        mapNamedFeatureOf(
          _feature(
            'country',
            const <String, Object?>{'name': 'Staat Vatikanstadt'},
            'Point',
            <Object?>[12.45, 41.9],
          ),
          MapSpotNameKind.place,
          'de',
        ),
        isNull,
      );
    });

    test('liest Länge vor Breite, auch aus mehreren Linien', () {
      final MapNamedFeature? feature = mapNamedFeatureOf(
        _feature(
          'path',
          const <String, Object?>{'name': 'Tal'},
          'MultiLineString',
          <Object?>[
            <Object?>[
              <Object?>[11, 48],
              <Object?>[11.1, 48.1],
            ],
            <Object?>[
              <Object?>[11.2, 48.2],
            ],
          ],
        ),
        MapSpotNameKind.street,
        'de',
      );
      expect(feature?.lines, hasLength(2));
      expect(feature?.lines.first.first, _here);
    });

    test('übergeht, was kaputt ist oder keinen Namen hat', () {
      final List<Object?> broken = <Object?>[
        null,
        'Marienplatz',
        <String, Object?>{'properties': null, 'geometry': null},
        _street('  '),
        _feature('minor', const <String, Object?>{}, 'LineString', <Object?>[
          <Object?>[11, 48],
        ]),
        _feature(
          'minor',
          const <String, Object?>{'name': 'Tal'},
          'LineString',
          'kaputt',
        ),
        _feature(
          'minor',
          const <String, Object?>{'name': 'Tal'},
          'Polygon',
          <Object?>[],
        ),
      ];
      for (final Object? raw in broken) {
        expect(
          mapNamedFeatureOf(raw, MapSpotNameKind.street, 'de'),
          isNull,
          reason: '$raw',
        );
      }
    });
  });
}
