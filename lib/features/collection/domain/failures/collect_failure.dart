/// Warum ein Sammelversuch nicht gezählt hat.
///
/// Jeder Fall entspricht einer Ablehnung von `public.collect_fact`
/// (Migration `20261023124500_discovery_rewards.sql`) oder einer
/// Vorprüfung, die dieselbe Regel schon im Gerät anwendet. Die Oberfläche
/// (P08) leitet daraus verschiedene Sätze ab: „näher heran", „GPS zu
/// ungenau", „Messung zu alt", „Konto nötig".
///
/// [code] trägt den technischen Code (`22023`, `42501`, ...) für die
/// Diagnose. Die Meldung des Servers geht nie mit, sie kann Interna nennen.
sealed class CollectFailure implements Exception {
  const CollectFailure({this.code, this.stackTrace});

  /// Technischer Code für die Diagnose, nie für den Nutzer.
  final String? code;

  /// Wo der Fehlschlag entstand, falls bekannt.
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType(code: $code)';
}

/// Weiter als 50 m vom Fakt entfernt.
final class CollectOutOfRange extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectOutOfRange({super.code, super.stackTrace});
}

/// GPS-Genauigkeit schlechter als 30 m oder unbrauchbar.
final class CollectGpsTooInaccurate extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectGpsTooInaccurate({super.code, super.stackTrace});
}

/// Messung älter als 30 s oder mehr als 5 s in der Zukunft.
final class CollectMeasurementStale extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectMeasurementStale({super.code, super.stackTrace});
}

/// Koordinaten fehlen oder liegen außerhalb der Erde.
final class CollectInvalidPosition extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectInvalidPosition({super.code, super.stackTrace});
}

/// Der Fakt ist nicht (mehr) veröffentlicht oder seine Stadt nicht live.
final class CollectFactUnavailable extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectFactUnavailable({super.code, super.stackTrace});
}

/// Gast oder abgemeldet: Sammeln auf dem Server braucht ein Konto.
final class CollectAccountRequired extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectAccountRequired({super.code, super.stackTrace});
}

/// Dieselbe Operationskennung kam schon mit anderer Nutzlast.
///
/// Ein Programmierfehler im Client, kein Nutzerfehler: eine Kennung gehört
/// zu genau einem Versuch.
final class CollectOperationConflict extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectOperationConflict({super.code, super.stackTrace});
}

/// Kein Netz, Server nicht bereit oder eine Antwort, die niemand erwartet.
///
/// Der einzige Fall, in dem ein späterer Versuch mit **derselben**
/// Operationskennung sinnvoll ist.
final class CollectUnavailable extends CollectFailure {
  /// Erzeugt den Fall.
  const CollectUnavailable({
    super.code,
    super.stackTrace,
    this.reachedServer = false,
  });

  /// Ob der Server geantwortet hat (P69).
  ///
  /// `false`: die Anfrage kam nie an oder die Antwort nie zurück, also ein
  /// Netzfehler. `true`: der Server hat geantwortet, aber mit etwas, das die
  /// App nicht als Ablehnung kennt (`0A000`, ein unbekannter Text, eine
  /// Antwort ohne lesbare Daten). Im letzten Fall kann er sogar gebucht
  /// haben; die App darf dem Nutzer dann nicht „kein Netz" sagen.
  final bool reachedServer;
}
