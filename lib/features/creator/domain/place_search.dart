/// Die Suche nach einer Adresse oder einem Ort (P107).
///
/// Ein Vertrag ohne Anbieter: wer ihn erfüllt, steht in `creator/data/` und
/// lässt sich tauschen. Was hinausgeht, ist hier festgelegt und nicht dort,
/// damit ein neuer Anbieter nicht mehr erfährt als der alte.
library;

/// Ab so vielen Zeichen wird gesucht.
const int placeQueryMinLength = 3;

/// Länger ist keine Adresse. Wer versehentlich einen ganzen Text einfügt,
/// schickt ihn damit nicht an den Anbieter.
const int placeQueryMaxLength = 120;

/// Was gesucht wird, und alles, was der Anbieter davon erfährt.
final class PlaceQuery {
  const PlaceQuery._({
    required this.text,
    required this.languageCode,
    required this.near,
  });

  /// Die Anfrage zu [typed], `null`, wenn es dafür zu kurz oder zu lang ist.
  ///
  /// [mapCenter] ist die Mitte des sichtbaren Kartenausschnitts, nie der eigene
  /// Standort. Sie wird hier auf eine Nachkommastelle gerundet, gut elf
  /// Kilometer: genug, damit „Hauptstraße 5“ in der Nähe zuerst kommt, zu
  /// wenig, um eine Stelle zu erkennen.
  static PlaceQuery? of(
    String typed, {
    required String languageCode,
    ({double latitude, double longitude})? mapCenter,
  }) {
    final String text = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
    final int length = text.runes.length;
    if (length < placeQueryMinLength || length > placeQueryMaxLength) {
      return null;
    }
    return PlaceQuery._(
      text: text,
      languageCode: languageCode,
      near: mapCenter == null
          ? null
          : (
              latitude: _oneDigit(mapCenter.latitude),
              longitude: _oneDigit(mapCenter.longitude),
            ),
    );
  }

  /// Der getippte Text ohne überzählige Leerzeichen.
  final String text;

  /// Die Sprache der App.
  final String languageCode;

  /// Die grobe Gegend, in der Treffer zuerst kommen.
  final ({double latitude, double longitude})? near;

  static double _oneDigit(double degrees) =>
      (degrees * 10).roundToDouble() / 10;

  @override
  bool operator ==(Object other) =>
      other is PlaceQuery &&
      other.text == text &&
      other.languageCode == languageCode &&
      other.near == near;

  @override
  int get hashCode => Object.hash(text, languageCode, near);

  /// Ohne den Text, damit er in kein Protokoll gerät (`security.md` §6).
  @override
  String toString() => 'PlaceQuery(gesetzt)';
}

/// Wie groß ein Treffer ist. Danach richtet sich, wie nah die Karte fährt.
enum FoundPlaceKind {
  /// Ein Haus, eine Sehenswürdigkeit, ein See.
  spot,

  /// Eine Straße.
  street,

  /// Ein Dorf oder ein Stadtteil.
  district,

  /// Eine Stadt oder Gemeinde.
  city,

  /// Ein Landkreis, ein Bundesland, ein Staat.
  region,
}

/// Ein Vorschlag.
final class FoundPlace {
  /// Erzeugt den Vorschlag.
  const FoundPlace({
    required this.name,
    required this.detail,
    required this.kind,
    required this.latitude,
    required this.longitude,
  });

  /// Die erste Zeile: „Kloster Andechs“ oder „Marienplatz 1“.
  final String name;

  /// Die zweite Zeile: „Bergstraße 2, 82346 Andechs“. Leer, wenn der Anbieter
  /// nichts weiter weiß.
  final String detail;

  /// Wie groß der Ort ist.
  final FoundPlaceKind kind;

  /// Breite.
  final double latitude;

  /// Länge.
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is FoundPlace &&
      other.name == name &&
      other.detail == detail &&
      other.kind == kind &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(name, detail, kind, latitude, longitude);

  /// Ohne Namen und Koordinaten, siehe [PlaceQuery.toString].
  @override
  String toString() => 'FoundPlace(${kind.name})';
}

/// Straße und Hausnummer, wie jemand sie getippt hat.
final class TypedAddress {
  const TypedAddress._(this.number, this._street, this.withoutNumber);

  /// Die Adresse in [typed], `null` ohne Hausnummer oder ohne Straße.
  static TypedAddress? of(String typed) {
    final List<String> words = typed
        .split(RegExp(r'[\s,;]+'))
        .where((String word) => word.isNotEmpty)
        .toList();
    final int at = words.lastIndexWhere(_houseNumber.hasMatch);
    if (at < 0) {
      return null;
    }
    // Deutsch steht die Straße vor der Nummer, englisch dahinter.
    final String? street =
        _streetWords(words.take(at).join(' ')).lastOrNull ??
        _streetWords(words.skip(at + 1).join(' ')).firstOrNull;
    if (street == null) {
      return null;
    }
    final String number = words.removeAt(at);
    return TypedAddress._(
      number,
      street.length < 5 ? street : street.substring(0, 5),
      words.join(' '),
    );
  }

  /// Die Hausnummer, wie getippt.
  final String number;

  /// Der Anfang der Straße, klein geschrieben.
  final String _street;

  /// Alles außer der Hausnummer.
  final String withoutNumber;

  bool _names(String text) =>
      _streetWords(text).any((String word) => word.startsWith(_street));

  /// Ob [place] in der getippten Straße liegt.
  bool isOnStreet(FoundPlace place) =>
      _names(place.name) || _names(place.detail);

  /// Ob [place] in der getippten Straße liegt, aber nicht an der getippten
  /// Nummer. Der Ort hinter der Postleitzahl zählt nicht als Straße: „1010
  /// Wien“ ist keine Hausnummer.
  bool missesNumber(FoundPlace place) {
    if (place.kind != FoundPlaceKind.street &&
        place.kind != FoundPlaceKind.spot) {
      return false;
    }
    final List<String> parts = <String>[
      place.name,
      for (final String part in place.detail.split(', '))
        if (!_postcode.hasMatch(part)) part,
    ];
    return parts.any(_names) &&
        !parts
            .expand((String part) => part.toLowerCase().split(' '))
            .contains(number.toLowerCase());
  }

  static final RegExp _houseNumber = RegExp(r'^\d{1,4}[a-zA-Z]?$');
  static final RegExp _postcode = RegExp(r'^\d{4,5} ');

  /// Was in fast jeder Adresse steht und darum nichts verrät.
  static const Set<String> _streetKinds = <String>{
    'straße',
    'strasse',
    'platz',
    'gasse',
    'allee',
    'street',
    'road',
    'avenue',
    'square',
  };

  /// Die Wörter in [text], an denen man eine Straße erkennt.
  static List<String> _streetWords(String text) => <String>[
    for (final String word in text.toLowerCase().split(RegExp(r'[\s,;.\-/]+')))
      if (word.length > 3 &&
          !_streetKinds.contains(word) &&
          !word.startsWith(RegExp(r'\d')))
        word,
  ];
}

/// Warum eine Suche nichts lieferte. „Nichts gefunden“ gehört nicht dazu, das
/// ist eine leere Liste.
enum PlaceSearchFailureKind {
  /// Das Gerät erreicht den Dienst nicht.
  offline,

  /// Der Dienst antwortet nicht rechtzeitig, bremst oder schickt Unsinn.
  unavailable,

  /// Die Anfrage wurde mit [PlaceSearchCall.cancel] abgebrochen.
  cancelled,
}

/// Der einzige Fehler, den eine Suche wirft.
///
/// Er trägt absichtlich keine Ursache: die Meldungen von `dart:io` enthalten
/// die Adresse der Anfrage und damit den getippten Text.
final class PlaceSearchFailure implements Exception {
  /// Erzeugt den Fehler.
  const PlaceSearchFailure(this.kind);

  /// Was los war.
  final PlaceSearchFailureKind kind;

  @override
  String toString() => 'PlaceSearchFailure(${kind.name})';
}

/// Eine laufende Anfrage.
abstract interface class PlaceSearchCall {
  /// Die Treffer, die besten zuerst. Scheitert nur mit [PlaceSearchFailure].
  Future<List<FoundPlace>> get places;

  /// Bricht die Anfrage ab. Danach scheitert [places] mit
  /// [PlaceSearchFailureKind.cancelled], falls es nicht schon fertig war.
  void cancel();
}

/// Sucht Orte.
abstract interface class PlaceSearch {
  /// Beginnt eine Suche.
  PlaceSearchCall find(PlaceQuery query);
}
