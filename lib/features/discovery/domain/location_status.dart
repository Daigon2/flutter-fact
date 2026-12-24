/// Wie die Karte zum Standort kommt und was sie solange zeigt (P36).
///
/// Die PWA-Regeln stehen in `docs/rebuild/p36-gps.md`: der Start in
/// `screen-map.jsx:4142-4175` (kurz `sm`), die Pille in `sm:5825-5853`, die
/// Erklärkarte in `sm:5855-5894`, die Genauigkeit in `sm:4105-4119`.
///
/// Reine Regeln ohne Flutter und ohne Riverpod. Wer sie anwendet, ist
/// `presentation/notifiers/location_access_providers.dart`.
library;

/// Was das Gerät über den Standortzugriff sagt.
///
/// Ein eigener Typ und nicht der des Ortungsdienstes, aus demselben Grund wie
/// bei den Koordinaten (D-9): eine Domäne importiert nichts aus `services/`.
enum LocationAccess {
  /// Freigegeben, „während der Nutzung“ oder immer.
  granted,

  /// Freigegeben, aber nur der ungefähre Standort.
  approximate,

  /// Noch nicht entschieden: eine Systemabfrage würde etwas zeigen.
  askable,

  /// Abgelehnt, und das System fragt nicht mehr.
  denied,

  /// Die Ortung des Geräts ist ausgeschaltet.
  ///
  /// In der Quelle `err.code === 2` (`sm:4130`), ohne eigene Anzeige.
  serviceOff,
}

/// Was der Nutzer auf der Erklärkarte gewählt hat, `fact_loc_primed`.
enum LocationPrimeChoice {
  /// Noch nichts.
  none(null),

  /// „Standort erlauben“ (`sm:5874`).
  asked('asked'),

  /// „Später“ (`sm:5884`).
  later('later');

  const LocationPrimeChoice(this.storageValue);

  /// Der Wert im Gerätespeicher, wie in der Quelle.
  final String? storageValue;

  /// Liest den gespeicherten Wert. Unbekanntes heißt „noch nichts“.
  static LocationPrimeChoice fromStorage(String? value) => switch (value) {
    'asked' => asked,
    'later' => later,
    _ => none,
  };
}

/// Wo die Karte mit dem Standort steht.
enum LocationPhase {
  /// Die Berechtigung wird gerade gelesen.
  checking,

  /// Die Erklärkarte ist dran, `locPrime === 'card'`.
  primeCard,

  /// „Später“ gewählt, `locPrime === 'later'`.
  later,

  /// Die Systemabfrage läuft.
  requesting,

  /// Freigegeben: der Ortungsstrom darf laufen.
  active,

  /// Nur der ungefähre Standort ist erlaubt. Der Ortungsstrom ruht: was käme,
  /// wäre auf Kilometer ungenau (P121, E-676).
  approximate,

  /// Abgelehnt, `gpsError === 'denied'`.
  denied,

  /// Die Ortung des Geräts ist aus.
  serviceOff,
}

/// Der Start, `sm:4151-4175`.
///
/// „Offen, Erklärung schon gesehen“ fragt sofort das System
/// (`primed === 'asked'`, `sm:4168`): wer einmal „Standort erlauben“ gedrückt
/// hat, sieht die Karte nicht wieder.
LocationPhase locationStartOf(
  LocationAccess access,
  LocationPrimeChoice choice,
) => switch (access) {
  LocationAccess.granted => LocationPhase.active,
  LocationAccess.approximate => LocationPhase.approximate,
  LocationAccess.denied => LocationPhase.denied,
  LocationAccess.serviceOff => LocationPhase.serviceOff,
  LocationAccess.askable => switch (choice) {
    LocationPrimeChoice.asked => LocationPhase.requesting,
    LocationPrimeChoice.later => LocationPhase.later,
    LocationPrimeChoice.none => LocationPhase.primeCard,
  },
};

/// Nach der Systemabfrage.
///
/// **Fragbar heißt hier: einmal Nein.** Android würde noch einmal fragen, also
/// führt der Weg zurück zur Frage und nicht in die Einstellungen (P121, E-678).
/// Erst das zweite Nein ist [LocationAccess.denied].
LocationPhase locationAfterRequest(LocationAccess access) => switch (access) {
  LocationAccess.granted => LocationPhase.active,
  LocationAccess.approximate => LocationPhase.approximate,
  LocationAccess.serviceOff => LocationPhase.serviceOff,
  LocationAccess.askable => LocationPhase.later,
  LocationAccess.denied => LocationPhase.denied,
};

/// Die Berechtigung, neu gelesen beim Zurückkommen in die App und wenn die
/// Ortung des Geräts geschaltet wurde.
///
/// Neu gegenüber der Quelle, die nichts nachliest. Wer in den Einstellungen
/// erlaubt und zurückkommt, soll nicht bis zum nächsten Start „Standort aus“
/// lesen.
///
/// Fragbar lässt den bisherigen Zustand meist stehen, denn Android nennt auch
/// ein endgültiges Nein so. Zwei Zustände wären dann aber falsch: war die Ortung
/// aus, ist sie jetzt an, und es geht weiter wie beim Start (E-677). Und wer
/// suchte, sucht ohne Freigabe vergeblich.
LocationPhase locationAfterRecheck(
  LocationPhase current,
  LocationAccess access,
  LocationPrimeChoice choice,
) => switch (access) {
  LocationAccess.granted => LocationPhase.active,
  LocationAccess.approximate => LocationPhase.approximate,
  LocationAccess.denied => LocationPhase.denied,
  LocationAccess.serviceOff => LocationPhase.serviceOff,
  LocationAccess.askable => switch (current) {
    LocationPhase.serviceOff => locationStartOf(access, choice),
    LocationPhase.active || LocationPhase.approximate => LocationPhase.later,
    _ => current,
  },
};

/// Was die Pille oben zeigt.
enum GpsPill {
  /// Keine Pille.
  none,

  /// `map.gps.searching`.
  searching,

  /// `map.gps.offTap`, antippbar: zeigt die Erklärkarte wieder.
  offTap,

  /// `map.gps.denied`, antippbar: öffnet die App-Einstellungen.
  denied,

  /// `map.gps.approximate`, antippbar: fragt nach dem genauen Standort.
  approximate,

  /// `map.gps.serviceOff`, antippbar: öffnet die Ortungseinstellungen.
  serviceOff,
}

/// Die Pille, `sm:5826`, nicht neben der Erklärkarte.
///
/// Gesucht wird nur ohne Position und nicht während einer Jagd. Fällt der
/// Standort weg, sagt die Pille es in jedem Fall: die alte Position steht dann
/// noch da, und ohne Hinweis sieht es aus, als liefe alles (E-677). Nur
/// neben einem Rundgang schweigt sie, dessen Karte sagt es selbst.
///
/// Eine Stufe „schwaches GPS“ hat die Quelle nicht: zu ungenaue Ortungen
/// verwirft [acceptsFixAccuracy], und bis eine durchkommt, heißt es „wird
/// gesucht“.
GpsPill gpsPillOf({
  required LocationPhase phase,
  required bool hasFix,
  required bool huntActive,
  required bool hasTour,
}) {
  if (hasTour) {
    return GpsPill.none;
  }
  return switch (phase) {
    LocationPhase.primeCard => GpsPill.none,
    // Der Tipp zeigt die Erklärkarte, und die wartet das Ende der Jagd ab.
    LocationPhase.later => huntActive ? GpsPill.none : GpsPill.offTap,
    LocationPhase.denied => GpsPill.denied,
    LocationPhase.approximate => GpsPill.approximate,
    LocationPhase.serviceOff => GpsPill.serviceOff,
    LocationPhase.checking ||
    LocationPhase.requesting ||
    LocationPhase.active =>
      hasFix || huntActive ? GpsPill.none : GpsPill.searching,
  };
}

/// Ob die Erklärkarte jetzt erscheint, `sm:5856`.
///
/// [held] heißt: das Tutorial kann noch kommen. Die Karte erscheint erst
/// danach und nie gleichzeitig.
bool showsLocationPrimeCard({
  required LocationPhase phase,
  required bool held,
  required bool huntActive,
}) => phase == LocationPhase.primeCard && !held && !huntActive;

/// Bis zu dieser Genauigkeit gilt eine Ortung sofort, `MAP_ACC_GOOD`.
const double fixAccuracyGoodInMeters = 35;

/// Bis zu dieser Genauigkeit nach [fixAccuracyRelaxAfter], `MAP_ACC_OK`.
const double fixAccuracyFallbackInMeters = 100;

/// Ohne gute Ortung seit so langer Zeit gilt [fixAccuracyFallbackInMeters],
/// `MAP_ACC_WAIT_MS`.
const Duration fixAccuracyRelaxAfter = Duration(seconds: 8);

/// Ob eine Ortung mit [accuracyInMeters] angenommen wird, `sm:4113-4115`.
///
/// [sinceLastAccepted] läuft ab dem Start der Suche und ab jeder
/// angenommenen Ortung. „Länger als“, wie `Date.now() - last > 8000`.
///
/// Die Sammelgrenze von 30 m (E2) bleibt davon unberührt: eine Ortung mit
/// 80 m setzt die Figur, aber sie sammelt nicht.
bool acceptsFixAccuracy(
  double accuracyInMeters, {
  required Duration sinceLastAccepted,
}) {
  final double limit = sinceLastAccepted > fixAccuracyRelaxAfter
      ? fixAccuracyFallbackInMeters
      : fixAccuracyGoodInMeters;
  return accuracyInMeters <= limit;
}

/// Wo die Wahl auf der Erklärkarte gemerkt wird, `fact_loc_primed`.
///
/// Lesen synchron, wie bei jedem Speicher auf `KeyValueStore`: die Karte
/// entscheidet beim ersten Bild.
abstract interface class LocationPrimeStore {
  /// Die gemerkte Wahl.
  LocationPrimeChoice read();

  /// Merkt [choice]. Scheitert still, wie `localStorage` in der Quelle.
  Future<void> write(LocationPrimeChoice choice);
}

/// Flüchtiger Standard für Tests und bis `bootstrap()` überschreibt.
final class InMemoryLocationPrimeStore implements LocationPrimeStore {
  /// Startet mit [_value].
  InMemoryLocationPrimeStore([this._value = LocationPrimeChoice.none]);

  LocationPrimeChoice _value;

  @override
  LocationPrimeChoice read() => _value;

  @override
  Future<void> write(LocationPrimeChoice choice) async => _value = choice;
}
