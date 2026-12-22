import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/creator/data/photon_place_mapper.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// Antworten von Photon, aufgezeichnet am 22.12.2026 mit `limit=10`
/// (Daten © OpenStreetMap-Mitwirkende, ODbL).
void main() {
  List<FoundPlace> sample(String file, String typed) => photonPlacesOf(
    jsonDecode(
      File(
        'test/features/creator/data/photon_samples/$file.json',
      ).readAsStringSync(),
    ),
    typed: typed,
  );
  List<String> lines(List<FoundPlace> places) => <String>[
    for (final FoundPlace p in places) '${p.name} | ${p.detail}',
  ];

  Map<String, Object?> hit(
    Map<String, Object?> properties, {
    Object? coordinates = const <Object?>[11.5, 48.1],
  }) => <String, Object?>{
    'type': 'Feature',
    'properties': properties,
    'geometry': <String, Object?>{'type': 'Point', 'coordinates': coordinates},
  };
  List<FoundPlace> of(List<Object?> features, {String typed = 'suche'}) =>
      photonPlacesOf(<String, Object?>{'features': features}, typed: typed);

  test('Kloster Andechs: das Kloster zuerst, keine zwei gleichen Zeilen', () {
    final List<FoundPlace> places = sample(
      'kloster_andechs',
      'Kloster Andechs',
    );
    expect(lines(places).take(3), <String>[
      'Kloster Andechs | 82346 Andechs',
      'Kloster Andechs | Bergstraße 2, 82346 Andechs',
      'Kloster Andechs | Seefelder Straße, 82346 Andechs',
    ]);
    expect(places, hasLength(photonMaxPlaces));
    expect(lines(places).toSet(), hasLength(photonMaxPlaces));
    expect(places.first.latitude, closeTo(47.9744, 0.001));
    expect(places.first.longitude, closeTo(11.1831, 0.001));
    expect(places.first.kind, FoundPlaceKind.spot);
  });

  test('Marienplatz 1: die Adresse, nicht der Kiosk darin', () {
    expect(lines(sample('marienplatz_1', 'Marienplatz 1 München')), <String>[
      'Marienplatz 1 | 80331 München',
      'Marienplatz 1 | 82041 Oberhaching',
      'Pasinger Marienplatz 1 | 81241 München',
      'DAV Servicestelle Marienplatz | Rosenstraße 1-5, 80331 München',
    ]);
  });

  test('wer den Namen tippt, bekommt den Namen', () {
    expect(
      lines(sample('marienplatz_1', "Woerner's Marienplatz 1")),
      contains("Woerner's | Marienplatz 1, 80331 München"),
    );
  });

  test('Erling: gleichnamige Dörfer unterscheidet der Landkreis', () {
    final List<FoundPlace> places = sample('erling', 'Erling');
    expect(lines(places).take(2), <String>[
      'Erling | Andechs, Landkreis Starnberg, Deutschland',
      'Erling | Aham, Landkreis Landshut, Deutschland',
    ]);
    expect(places.first.kind, FoundPlaceKind.district);
  });

  test('Rome auf Englisch, mit Land', () {
    final FoundPlace rome = sample('rome_en', 'Rome').first;
    expect(rome.name, 'Rome');
    expect(rome.detail, 'Roma Capitale, Italy');
    expect(rome.kind, FoundPlaceKind.city);
  });

  test('Kaufinger: das Land nur, wenn die Treffer in mehreren liegen', () {
    expect(lines(sample('kaufinger', 'Kaufinger')).take(4), <String>[
      'Kaufingerstraße | 80331 München, Deutschland',
      'Kaufinger Tor | Passage di Aperitivo, 80331 München, Deutschland',
      'Kaufingertor-Passage | 80331 München, Deutschland',
      'Kaufinger Straße | 4690 Schwanenstadt, Österreich',
    ]);
    expect(sample('kaufinger', 'Kaufinger').first.kind, FoundPlaceKind.street);
  });

  test('ein kaputter Treffer kostet nicht die anderen', () {
    const Map<String, Object?> good = <String, Object?>{
      'type': 'house',
      'name': 'Da',
    };
    expect(
      lines(
        of(<Object?>[
          null,
          'x',
          <String, Object?>{'properties': good},
          hit(good, coordinates: null),
          hit(good, coordinates: <Object?>[11.5]),
          hit(good, coordinates: <Object?>['11', '48']),
          hit(good, coordinates: <Object?>[11.5, 98.1]),
          hit(good, coordinates: <Object?>[191.5, 48.1]),
          hit(<String, Object?>{'type': 'house', 'name': '  '}),
          hit(<String, Object?>{'type': 'house', 'name': 7}),
          hit(good),
        ]),
      ),
      <String>['Da | '],
    );
  });

  test('ohne Ort steht der Landkreis da', () {
    expect(
      lines(
        of(<Object?>[
          hit(<String, Object?>{
            'type': 'other',
            'name': 'Walchensee',
            'county': 'Landkreis Bad Tölz-Wolfratshausen',
            'state': 'Bayern',
          }),
        ]),
      ),
      <String>['Walchensee | Landkreis Bad Tölz-Wolfratshausen'],
    );
  });

  test('keine Treffer sind kein Fehler, eine fremde Antwort schon', () {
    expect(of(<Object?>[]), isEmpty);
    for (final Object? body in <Object?>[
      null,
      <Object?>[],
      <String, Object?>{'message': 'Kloster'},
      <String, Object?>{'features': 'Kloster'},
    ]) {
      expect(
        () => photonPlacesOf(body, typed: 'Kloster'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => '$e',
            'ohne Inhalt',
            isNot(contains('Kloster')),
          ),
        ),
      );
    }
  });

  group('ohne Hausnummer nachfragen', () {
    FoundPlace place(String name, [String detail = '81371 München']) =>
        FoundPlace(
          name: name,
          detail: detail,
          kind: FoundPlaceKind.spot,
          latitude: 48,
          longitude: 11,
        );
    final List<FoundPlace> wrong = <FoundPlace>[
      place('München-Isartalbahnhof', 'Schäftlarnstraße 9, 81371 München'),
    ];
    for (final (String typed, String? again) in <(String, String?)>[
      ('Sendlinger Str 9', 'Sendlinger Str'),
      ('Sendlinger Straße 9 München', 'Sendlinger Straße München'),
      ('München, Sendlinger Str. 9a', 'München Sendlinger Str.'),
      ('9 Downing Street London', 'Downing Street London'),
      ('Schäftlarnstr 9', null),
      ('Sendlinger Str', null),
      ('81371 München', null),
      ('Platz 5', null),
    ]) {
      test('„$typed“', () => expect(photonWithoutNumber(typed, wrong), again));
    }

    test('auch ein Treffer, der Laden heißt, steht in der Straße', () {
      final List<FoundPlace> shop = <FoundPlace>[
        place('Bäckerei', 'Klenzestraße 12, 80469 München'),
      ];
      expect(photonWithoutNumber('Klenzestr. 12', shop), isNull);
    });
  });
}
