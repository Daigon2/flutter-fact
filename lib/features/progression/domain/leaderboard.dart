import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';

/// Punkte für eine gesammelte Geschichte, die Regel `discover`.
///
/// **Nur für den Satz über der Liste.** Gezählt wird auf dem Server; ändert
/// eine Migration die Regel, fällt `leaderboard_test.dart`.
const int scorePerStory = 10;

/// Eine Zeile der Rangliste.
final class LeaderboardRow {
  /// Erzeugt eine Zeile.
  const LeaderboardRow({required this.player, required this.isOwn});

  /// Wer dort steht.
  final RankedPlayer player;

  /// Ob es das eigene Konto ist.
  final bool isOwn;
}

/// Die fertige Rangliste: die Zeilen und, falls nötig, der eigene Platz
/// darunter.
final class Leaderboard {
  /// Erzeugt die Liste.
  const Leaderboard({required this.rows, required this.ownBelow});

  /// Die sichtbaren Zeilen in der Reihenfolge des Servers.
  final List<LeaderboardRow> rows;

  /// Der eigene Eintrag, wenn er nicht in [rows] steht.
  final RankedPlayer? ownBelow;

  /// Ob es gar nichts zu zeigen gibt.
  bool get isEmpty => rows.isEmpty && ownBelow == null;
}

/// Stellt [top] und den eigenen Eintrag [own] zusammen.
///
/// Plätze und Reihenfolge kommen vom Server und bleiben unangetastet, auch
/// bei Gleichstand. Wer keine Punkte hat, steht nicht in der Liste: der
/// Server liefert solche Konten mit, und beim Start wären alle auf Platz 1.
/// Sie stehen immer hinten, das Weglassen reißt also keine Lücke.
Leaderboard arrangeLeaderboard({
  required List<RankedPlayer> top,
  required RankedPlayer? own,
}) {
  final List<LeaderboardRow> rows = <LeaderboardRow>[
    for (final RankedPlayer player in top)
      if (player.score > 0)
        LeaderboardRow(player: player, isOwn: player.handle == own?.handle),
  ];
  final bool ownIsMissing =
      own != null && own.score > 0 && !rows.any((row) => row.isOwn);
  return Leaderboard(
    rows: List<LeaderboardRow>.unmodifiable(rows),
    ownBelow: ownIsMissing ? own : null,
  );
}
