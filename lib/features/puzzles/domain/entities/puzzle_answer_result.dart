import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';

/// Was der Server zu einer Antwort sagt (`submit_puzzle_answer`, P13).
///
/// Die App rechnet hier nichts nach. Ob die Antwort stimmt, was sie einbringt
/// und wie viele Versuche bleiben, steht nur in dieser Antwort.
final class PuzzleAnswerResult {
  /// Erzeugt ein Ergebnis.
  const PuzzleAnswerResult({
    required this.correct,
    required this.alreadySolved,
    required this.creditedCoins,
    required this.coinBalance,
    required this.xp,
    required this.score,
    this.attemptsLeft,
    this.lockedUntilUtc,
    this.explanation,
    this.region = const <List<ImagePoint>>[],
  });

  /// Stimmt die Antwort?
  final bool correct;

  /// War das Rätsel schon vorher gelöst? Dann zählt der Versuch nicht und es
  /// gibt nichts mehr.
  final bool alreadySolved;

  /// Wie viele Coins dieser Aufruf gebucht hat.
  final int creditedCoins;

  /// Kontostand danach.
  final int coinBalance;

  /// XP danach.
  final int xp;

  /// Ranglistenpunkte danach.
  final int score;

  /// Verbleibende Versuche, nur nach einer falschen Antwort.
  final int? attemptsLeft;

  /// Ab wann es weitergeht, wenn keiner übrig ist.
  final DateTime? lockedUntilUtc;

  /// Die Erklärung, nur nach einer richtigen Antwort.
  final String? explanation;

  /// Die gesuchte Fläche als Vielecke, nur nach einer richtigen Antwort auf
  /// eine Bildstelle (F5).
  final List<List<ImagePoint>> region;
}
