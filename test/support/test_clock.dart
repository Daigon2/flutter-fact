/// Eine Uhr, die nur der Test weiterdreht (P20).
///
/// Stand vorher in vier Testdateien zu Karte und Kamera.
library;

/// Monotone Zeit als [Duration], aufrufbar wie `Duration Function()`.
///
/// Der Test stellt [now] selbst weiter, ohne echtes Warten und ohne sich auf
/// die Verzahnung von `Stopwatch` und `fake_async` zu verlassen, die
/// `map_page.dart`s eigener Kommentar bei `_now` beschreibt.
class TestClock {
  /// Die aktuelle Zeit.
  Duration now = Duration.zero;

  /// Liefert [now].
  Duration call() => now;

  /// Dreht die Uhr um [by] weiter.
  void advance(Duration by) => now += by;
}
