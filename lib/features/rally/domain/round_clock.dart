/// Die Uhr des Servers auf dem Handy.
///
/// Eine verstellte Handyuhr verschiebt nichts (E-398): Gerechnet wird mit der
/// Serverzeit beim Lesen und einer Stoppuhr seither. Zu jedem neuen Stand eine
/// neue Uhr, und zwar beim Empfang und nicht erst beim Zeichnen. Im Tiefschlaf
/// kann eine Stoppuhr stehen, darum liest die App beim Öffnen neu.
final class RoundClock {
  /// Startet bei [serverNow]. [elapsed] nur für Tests.
  factory RoundClock(DateTime serverNow, {Duration Function()? elapsed}) {
    if (elapsed != null) {
      return RoundClock._(serverNow, elapsed);
    }
    final Stopwatch watch = Stopwatch()..start();
    return RoundClock._(serverNow, () => watch.elapsed);
  }

  const RoundClock._(this._serverNow, this._elapsed);

  final DateTime _serverNow;
  final Duration Function() _elapsed;

  /// Wie spät es auf dem Server gerade ist.
  DateTime get now => _serverNow.add(_elapsed());

  /// Zeit bis [endsAt], nie negativ.
  Duration remaining(DateTime endsAt) =>
      inOvertime(endsAt) ? Duration.zero : endsAt.difference(now);

  /// Ist die Zeit um? Dann kommen nur noch die letzten Antworten an.
  bool inOvertime(DateTime endsAt) => !now.isBefore(endsAt);
}
