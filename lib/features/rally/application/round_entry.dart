import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie sich die eigene Runde nach einem Start der App zeigt.
enum RoundEntry {
  /// Gar nicht: Es gibt keine, oder die App weiß es noch nicht.
  none,

  /// Die Seite öffnet sich von selbst.
  page,

  /// Als Karte unter „Spielen“.
  card,
}

/// Wohin ein Start der App führt. Wer hinführt, entscheidet `lib/app/`.
///
/// Ein altes Ergebnis soll niemanden mitten in etwas anderem überfallen. Eine
/// Runde, die nie stattfand, ist nur eine Karte wert.
final Provider<RoundEntry> roundEntryProvider = Provider<RoundEntry>((Ref ref) {
  final CurrentRound current = ref.watch(currentRoundProvider);
  final RoundSnapshot? round = current.snapshot;
  if (round == null || round.isAppointment) {
    return RoundEntry.none;
  }
  return switch (round.state) {
    RoundState.open ||
    RoundState.running ||
    RoundState.revealing => RoundEntry.page,
    RoundState.cancelled => RoundEntry.card,
    RoundState.finished =>
      current.clock!.now.difference(round.closedAt!) < RoundRules.resultOpensFor
          ? RoundEntry.page
          : RoundEntry.card,
  };
});
