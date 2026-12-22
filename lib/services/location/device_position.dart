/// Eine Ortung des Geräts, so wie der Ortungsdienst sie liefert.
///
/// ## Warum es diesen Typ ein drittes Mal gibt
///
/// Er beschreibt dasselbe Konzept wie `FactCoordinates` in `features/facts` und
/// wie `MapPosition` in `map/domain`, und er ist die **dritte** Instanz
/// derselben Sperre. Die beiden anderen tragen sie im Kopfkommentar:
/// `lib/features/facts/domain/value_objects/fact_coordinates.dart` und
/// `lib/map/domain/map_position.dart`. Gate 6 des Prüfskripts
/// (`tool/check_architecture.dart`, `_isAllowedDomainImport`) lässt in einer
/// Domäne nur `dart:`-Importe und Dateien der eigenen Domäne zu; ein
/// gemeinsamer Typ in `core/geo/`, den `project-structure.md` vorsieht, ist
/// damit für jede Domäne unerreichbar.
///
/// **Dieser Typ hier steht nicht in einer Domäne, sondern in `services/`, und
/// trotzdem entsteht er neu.** Der Grund ist der umgekehrte: ein Dienst, der
/// `MapPosition` liefert, gäbe dem Karten-Host den Aufenthaltsort des Nutzers
/// als Vertragsfläche, und ein Dienst, der `FactCoordinates` liefert, machte
/// die Nutzerposition zu einer Fakt-Koordinate. Der Ortungsdienst ist laut
/// `docs/architecture/domain-map.md:153-156` („The following are **not**
/// business domains", `geolocation provider`) keine Fachdomäne und darf
/// deshalb keine fremde Fachsprache erben.
///
/// **Offen und ausdrücklich nicht hier entschieden (D-9):** ob es künftig
/// **einen** geteilten Geo-Typ gibt oder weiter je einen lokalen. Fällt die
/// Antwort auf „einen gemeinsamen", wird diese Datei **ersatzlos gelöscht** und
/// nicht umgebaut: sie ist absichtlich so klein, dass ein „ja" eine Datei
/// kostet und keinen Umbau. Die Umrechnung nach `MapPosition` passiert deshalb
/// beim Verbraucher (`features/discovery`) und nicht hier.
///
/// ## Warum die Genauigkeit dazugehört
///
/// Ohne sie wäre der 35-Meter-Filter der Verhaltensquelle nicht baubar:
/// `02_Frontend/app/screen-map.jsx:2744` verwirft jede Ortung mit
/// `p.coords.accuracy > 35`, und der Kommentar darüber (`:2740-2741`) nennt den
/// Grund: sonst springt der Marker während der Aufwärmfolge Funkzelle → WLAN →
/// GPS beim Kaltstart. Die Genauigkeit ist damit kein Beiwerk, sondern der
/// einzige Grund, warum eine Ortung überhaupt verworfen wird.
///
/// `final class`, weil der Typ Wertgleichheit hat: eine Unterklasse mit einem
/// vierten Feld wäre nach diesem `==` gleich einer [DevicePosition], umgekehrt
/// aber nicht, und `a == b` hinge an der Reihenfolge der Operanden.
final class DevicePosition {
  /// Erzeugt eine Ortung. Prüft nur, dass [measuredAtUtc] UTC ist.
  ///
  /// Nicht mehr `const`: die Prüfung braucht `isUtc`, und das ist kein
  /// konstanter Ausdruck.
  DevicePosition({
    required this.latitude,
    required this.longitude,
    required this.accuracyInMeters,
    required this.measuredAtUtc,
    this.speedInMetersPerSecond,
  }) {
    if (!measuredAtUtc.isUtc) {
      throw ArgumentError.value(
        measuredAtUtc,
        'measuredAtUtc',
        'muss UTC sein',
      );
    }
  }

  /// Breitengrad in Dezimalgrad.
  final double latitude;

  /// Längengrad in Dezimalgrad.
  final double longitude;

  /// Radius des 68-Prozent-Vertrauensbereichs in Metern.
  ///
  /// Dieselbe Größe wie `GeolocationCoordinates.accuracy` im Browser und
  /// `Position.accuracy` in `geolocator`. Kleiner ist besser.
  final double accuracyInMeters;

  /// Wann das Gerät diese Position gemessen hat, UTC.
  ///
  /// **Nach welcher Uhr, hängt an der Plattform** (P77,
  /// `docs/rebuild/p77-messalter.md`): unter Android ist es
  /// `Location.getTime()`, bei GPS die Uhr der Satelliten und sonst meist die
  /// Geräteuhr; unter iOS `CLLocation.timestamp`, die Geräteuhr. Eine
  /// monotone Zeit des Fix reicht `geolocator` nicht weiter. Mit der Uhr des
  /// Geräts verglichen ist das Alter deshalb nur plausibel, nicht bewiesen.
  ///
  /// `collect_fact` nimmt nur Messungen, die höchstens 30 s alt sind. Der
  /// Zeitpunkt gehört deshalb zur Gleichheit: zwei Messungen am selben Ort
  /// zu verschiedenen Zeiten sind verschiedene Messungen, und Riverpod darf
  /// die neuere nicht als „unverändert" verwerfen.
  final DateTime measuredAtUtc;

  /// Die Geschwindigkeit, die das Gerät meldet, in m/s, oder `null`, wenn es
  /// keine gültige meldet.
  ///
  /// Für die Schrittgrenze der Ankunftsregeln (P29, `isWalkingSpeed`). Wie
  /// `coords.speed` im Browser (`screen-map.jsx:4121-4122`) und bewusst nicht
  /// aus zwei Ortungen gerechnet: bei einigen Metern GPS-Rauschen je Sekunde
  /// läge eine solche Differenz auch im Stehen oft über 2 m/s.
  ///
  /// In der Gleichheit, aus demselben Grund wie die übrigen Felder: zwei
  /// Messungen, die sich in einer Größe unterscheiden, sind verschiedene.
  final double? speedInMetersPerSecond;

  @override
  bool operator ==(Object other) =>
      other is DevicePosition &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracyInMeters == accuracyInMeters &&
      other.measuredAtUtc == measuredAtUtc &&
      other.speedInMetersPerSecond == speedInMetersPerSecond;

  @override
  int get hashCode => Object.hash(
    latitude,
    longitude,
    accuracyInMeters,
    measuredAtUtc,
    speedInMetersPerSecond,
  );

  /// Bewusst ohne die Zahlen.
  ///
  /// `docs/engineering/security.md` §6 verbietet genaue Koordinaten im Log, und
  /// hier wiegt das schwerer als bei einem Fakt: eine [DevicePosition] ist
  /// immer der Aufenthaltsort des Nutzers. Die Genauigkeit bleibt sichtbar, sie
  /// ist keine Ortsangabe und ohne sie wäre eine Diagnose der Filterschwelle
  /// wertlos.
  @override
  String toString() => 'DevicePosition(accuracyInMeters: $accuracyInMeters)';
}
