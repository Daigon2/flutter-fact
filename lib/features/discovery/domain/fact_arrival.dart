/// Die Ankunftsregeln (P29): wann ein Fakt beim Näherkommen von selbst
/// aufspringt, also gesammelt wird.
///
/// Quelle: `screen-map.jsx:2358-2391` am Stand `e24d67d`, eingeführt mit
/// `d555f66` (Sperren) und `68566b7` (Ankommen). Der ganze PWA-Stand mit
/// Fundstellen steht in `docs/rebuild/p29-ankunft.md`.
///
/// Rein und ohne Flutter, damit jede Regel samt Rand ohne Widget prüfbar
/// ist. Die Verdrahtung sitzt in `fact_collect_overlay.dart`.
library;

/// Bis zu welcher Entfernung ein Fakt als „angekommen“ gilt, `d <= 18` in
/// `screen-map.jsx:2382`.
///
/// **18 und nicht 30**, obwohl der Kommentar darüber „30m“ sagt (E-68). Das
/// Verhalten ist die Referenz.
const double factAutoCollectRadiusInMeters = 18;

/// Ob bei [distanceInMeters] angekommen ist. Einschließend wie die Quelle;
/// beim Tipp gilt nach E-67 das ausschließende `<`, und das ist Absicht.
///
/// Eine eigene Funktion, weil genau 18,0 Meter über zwei Koordinaten nicht
/// erreichbar sind; nur mit einer Zahl ist der Rand prüfbar.
bool factAutoCollectsAt(double distanceInMeters) =>
    distanceInMeters <= factAutoCollectRadiusInMeters;

/// Wie weit man den Radius verlassen haben muss, damit ein vorgemerkter Fakt
/// wieder aufspringen darf (J9, 16.12.2026).
///
/// Ein zweiter, größerer Kreis statt derselben Grenze: bei 18 m zitterte das
/// GPS sonst einen Fakt am Rand immer wieder frei und wieder herein.
const double factArrivalReleaseMarginInMeters = 10;

/// Ob man bei [distanceInMeters] weggegangen ist. Genau auf der Grenze noch
/// nicht.
bool factArrivalReleasesAt(double distanceInMeters) =>
    distanceInMeters >
    factAutoCollectRadiusInMeters + factArrivalReleaseMarginInMeters;

/// Die Schrittgrenze, `speedRef.current <= 2` in `screen-map.jsx:2361`.
/// 2 m/s sind 7,2 km/h: zügiges Gehen ja, Rad, Bus und Auto nein.
const double walkingSpeedLimitInMetersPerSecond = 2;

/// Ob [speedInMetersPerSecond] Schritttempo ist.
///
/// **Unbekannt heißt erlaubt**, wie in der Quelle („coords.speed fehlt oft
/// (null) → dann erlaubt“, `:2360`). Sonst sammelte ein Gerät, das nie eine
/// Geschwindigkeit meldet, nie etwas von selbst.
bool isWalkingSpeed(double? speedInMetersPerSecond) =>
    speedInMetersPerSecond == null ||
    speedInMetersPerSecond <= walkingSpeedLimitInMetersPerSecond;

/// Warum ein Scan nicht läuft.
enum FactArrivalHold {
  /// Die Karte ist nicht der sichtbare Reiter, oder die App liegt im
  /// Hintergrund (`isVisibleRef`, `:2364`).
  mapHidden,

  /// Ein Fakt-Blatt liegt über der Karte (`factSheetOpenRef`, `:2365`).
  factOpen,

  /// Ein Münzflug läuft noch (`collectAnim`, `:2366`).
  collecting,

  /// Eine Schnitzeljagd läuft; deren Stationen gehen über das Rätsel
  /// (`activeHuntRef`, `:2367`).
  huntRunning,

  /// Schneller als [walkingSpeedLimitInMetersPerSecond] (`:2369`).
  tooFast,

  /// Die Fakten sind noch nicht geladen. Neu im Neubau: in der PWA sind sie
  /// gebündelt. Ohne diese Sperre schaltete ein Fix ohne Fakten scharf, und
  /// der nächste Fix am selben Fleck spränge doch beim Start auf.
  factsLoading,

  /// Die Ortung ist ungenauer als `collect_fact` annimmt (E2, 30 m). Vor dem
  /// Scharfschalten, damit ein ungenauer Fix nicht scharfschaltet, aus dessen
  /// falscher Lage der Fakt nebenan außer Reichweite schien.
  gpsTooInaccurate,
}

/// Die erste Sperre, die greift, oder `null`, wenn der Scan laufen darf.
///
/// In der Reihenfolge der Quelle (`:2363-2369`), die beiden neuen dahinter.
/// Die Reihenfolge ändert nichts daran, **ob** gesperrt wird; sie bestimmt
/// nur, welcher Grund genannt wird.
FactArrivalHold? factArrivalHoldOf({
  required bool mapVisible,
  required bool factOpen,
  required bool collecting,
  required bool huntRunning,
  required double? speedInMetersPerSecond,
  required bool factsLoaded,
  required bool accurateEnough,
}) {
  if (!mapVisible) {
    return FactArrivalHold.mapHidden;
  }
  if (factOpen) {
    return FactArrivalHold.factOpen;
  }
  if (collecting) {
    return FactArrivalHold.collecting;
  }
  if (huntRunning) {
    return FactArrivalHold.huntRunning;
  }
  if (!isWalkingSpeed(speedInMetersPerSecond)) {
    return FactArrivalHold.tooFast;
  }
  if (!factsLoaded) {
    return FactArrivalHold.factsLoading;
  }
  if (!accurateEnough) {
    return FactArrivalHold.gpsTooInaccurate;
  }
  return null;
}

/// Ein Fakt, der aufspringen dürfte, mit seiner Entfernung.
///
/// „Dürfte“ heißt: noch nicht gesammelt und mit lesbarer Kennung. Das
/// entscheidet der Aufrufer; die Vormerkung dieser Sitzung prüft [FactArrivals].
final class FactArrivalCandidate {
  /// Erzeugt einen Kandidaten.
  const FactArrivalCandidate({
    required this.factId,
    required this.distanceInMeters,
  });

  /// Die Kennung des Fakts.
  final String factId;

  /// Die Entfernung vom Nutzer.
  final double distanceInMeters;
}

/// Das Ergebnis eines Scans.
final class FactArrivalStep {
  /// Erzeugt ein Ergebnis.
  const FactArrivalStep({required this.arrivals, required this.arrivedFactId});

  /// Das Gedächtnis nach dem Scan.
  final FactArrivals arrivals;

  /// Der Fakt, der jetzt aufspringt, oder `null`.
  final String? arrivedFactId;
}

/// Das Gedächtnis einer Kartensitzung: scharf oder nicht, und welche Fakten
/// gerade nicht von selbst aufspringen.
///
/// `autoScanArmedRef` und `autoOpenedRef` (`screen-map.jsx:2152-2153`), und
/// es lebt wie dort so lange wie der Kartenbildschirm. Unveränderlich: ein
/// Scan gibt ein neues Gedächtnis zurück.
final class FactArrivals {
  /// Der Anfang einer Sitzung: nicht scharf, nichts vorgemerkt.
  const FactArrivals.unarmed() : armed = false, _handled = const <String>{};

  const FactArrivals._(this.armed, this._handled);

  /// Ob der erste durchgelassene Scan schon war.
  final bool armed;

  final Set<String> _handled;

  /// Ob [factId] vorgemerkt ist und deshalb nicht von selbst aufspringt.
  ///
  /// Bis man weggeht ([release]). Die Quelle leert `autoOpenedRef` nie; dort
  /// springt ein Fakt auch nach einer Stunde Spaziergang nicht wieder auf.
  bool hasHandled(String factId) => _handled.contains(factId);

  /// Gibt frei, wovon man sich entfernt hat ([factArrivalReleasesAt]).
  ///
  /// Eigene Methode neben [scan], weil man auch weggeht, während nichts
  /// aufspringen darf: im Bus, in einer Jagd, mit offenem Reisebuch. Der
  /// Aufrufer gibt nur Entfernungen aus einer genauen Ortung hinein. Was nicht
  /// unter [candidates] ist, bleibt vorgemerkt.
  FactArrivals release(Iterable<FactArrivalCandidate> candidates) {
    if (_handled.isEmpty) {
      return this;
    }
    final Set<String> left = <String>{
      for (final FactArrivalCandidate candidate in candidates)
        if (factArrivalReleasesAt(candidate.distanceInMeters)) candidate.factId,
    };
    return FactArrivals._(
      armed,
      Set<String>.unmodifiable(_handled.difference(left)),
    );
  }

  /// Ein Scan über [candidates], die schon an allen Sperren vorbei sind.
  ///
  /// 1. Gesucht wird unter den nicht vorgemerkten Kandidaten im Radius, der
  ///    nächste gewinnt, bei Gleichstand der frühere (`d < nearestD`).
  /// 2. **Nicht beim App-Start:** ist das Gedächtnis noch nicht scharf, wird
  ///    es scharf, alles im Radius wird vorgemerkt, und nichts springt auf
  ///    (`:2387`).
  /// 3. **Keine Kette am selben Fleck:** springt einer auf, wird **alles** im
  ///    Radius vorgemerkt, nicht nur er (`:2389`). Der Rescan 600 ms nach dem
  ///    Schließen findet den Nachbarn deshalb nicht mehr.
  /// 4. Wovon man sich entfernt hat, wird frei ([release]).
  FactArrivalStep scan(Iterable<FactArrivalCandidate> candidates) {
    final FactArrivals current = release(candidates);
    final List<String> inRange = <String>[];
    String? nearest;
    double nearestDistance = double.infinity;
    for (final FactArrivalCandidate candidate in candidates) {
      if (current._handled.contains(candidate.factId) ||
          !factAutoCollectsAt(candidate.distanceInMeters)) {
        continue;
      }
      inRange.add(candidate.factId);
      if (candidate.distanceInMeters < nearestDistance) {
        nearest = candidate.factId;
        nearestDistance = candidate.distanceInMeters;
      }
    }
    final FactArrivals marked = FactArrivals._(
      true,
      Set<String>.unmodifiable(<String>{...current._handled, ...inRange}),
    );
    if (!armed) {
      return FactArrivalStep(arrivals: marked, arrivedFactId: null);
    }
    if (nearest == null) {
      return FactArrivalStep(arrivals: current, arrivedFactId: null);
    }
    return FactArrivalStep(arrivals: marked, arrivedFactId: nearest);
  }
}
