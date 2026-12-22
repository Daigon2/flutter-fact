import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was eine Ortssuche hinausgeben darf (P107).
void main() {
  PlaceQuery? of(
    String text, {
    ({double latitude, double longitude})? center,
  }) => PlaceQuery.of(text, languageCode: 'de', mapCenter: center);

  test('unter drei Zeichen keine Anfrage, Leerzeichen zählen nicht', () {
    for (final String text in <String>['', '  ', 'Mü', ' Mü  ', '🏰🏰']) {
      expect(of(text), isNull, reason: text);
    }
    expect(of('Ulm'), isNotNull);
  });

  test('ein eingefügter Aufsatz geht nicht hinaus', () {
    expect(of('x' * placeQueryMaxLength), isNotNull);
    expect(of('x' * (placeQueryMaxLength + 1)), isNull);
  });

  test('überzählige Leerzeichen machen keine neue Anfrage', () {
    expect(of(' Kloster   Andechs '), of('Kloster Andechs'));
    expect(of('Kloster Andechs')!.text, 'Kloster Andechs');
  });

  test('die Gegend geht nur auf gut zehn Kilometer genau hinaus', () {
    final PlaceQuery query = of(
      'Hauptstraße',
      center: (latitude: 48.13716, longitude: -11.57549),
    )!;
    expect(query.near, (latitude: 48.1, longitude: -11.6));
    expect(of('Hauptstraße')!.near, isNull);
  });

  group('Ein Treffer ohne die getippte Hausnummer', () {
    bool misses(
      String typed,
      String name,
      String detail, [
      FoundPlaceKind kind = FoundPlaceKind.spot,
    ]) =>
        TypedAddress.of(typed)?.missesNumber(
          FoundPlace(
            name: name,
            detail: detail,
            kind: kind,
            latitude: 48,
            longitude: 11,
          ),
        ) ??
        false;

    test('die Straße, oder ein anderes Haus darin', () {
      const FoundPlaceKind street = FoundPlaceKind.street;
      const String town = '80331 München';
      expect(
        misses('Sendlinger Str. 9', 'Sendlinger Straße', town, street),
        isTrue,
      );
      expect(
        misses('9 Baker Street London', 'Baker Street', 'London', street),
        isTrue,
      );
      expect(misses('Klenzestraße 9a', 'Klenzestraße 9', town), isTrue);
      expect(
        misses('Klenzestraße 9', 'Bäckerei', 'Klenzestraße 12, $town'),
        isTrue,
      );
    });

    test('nicht, wenn sie stimmt oder gar keine Hausnummer gemeint ist', () {
      expect(
        misses('Klenzestraße 9a', 'Klenzestraße 9A', '80469 München'),
        isFalse,
      );
      expect(
        misses('Klenzestraße 9', 'Bäckerei', 'Klenzestraße 9, 80469 München'),
        isFalse,
      );
      expect(misses('Klenzestraße', 'Klenzestraße', '80469 München'), isFalse);
      // Österreichs Postleitzahlen haben vier Ziffern.
      expect(
        misses('1010 Wien', 'Wien', 'Österreich', FoundPlaceKind.city),
        isFalse,
      );
      expect(misses('1010 Wien', 'Prater', '1020 Wien'), isFalse);
      // In einer anderen Straße fehlt nicht die Nummer, sondern die Straße.
      expect(
        misses('Klenzestraße 9', 'Hauptstraße 4', '80469 München'),
        isFalse,
      );
    });
  });

  test('weder Suchtext noch Ort geraten in ein Protokoll', () {
    final String shown = <Object?>[
      of('Kloster Andechs', center: (latitude: 48, longitude: 11)),
      const FoundPlace(
        name: 'Kloster Andechs',
        detail: '82346 Andechs',
        kind: FoundPlaceKind.spot,
        latitude: 47.97,
        longitude: 11.18,
      ),
      const PlaceSearchFailure(PlaceSearchFailureKind.offline),
    ].join(' ');
    expect(shown, isNot(contains('Andechs')));
    expect(shown, isNot(contains('4')));
  });
}
