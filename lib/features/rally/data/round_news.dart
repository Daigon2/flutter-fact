/// Wann ein neu gelesener Stand für `watch` eine Nachricht wert ist.
library;

import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

/// Neu ist eine neue Fassung, im Warteraum auch ein Lebenszeichen des
/// Gastgebers. Sonst ließe das Handy nach drei Minuten andere starten, obwohl
/// er da ist (E-462).
bool isRoundNews(RoundSnapshot? before, RoundSnapshot? after) {
  if (before == null || after == null) {
    return !identical(before, after);
  }
  return before.version != after.version ||
      (after.state == RoundState.open && _leadSeen(before) != _leadSeen(after));
}

DateTime? _leadSeen(RoundSnapshot round) {
  for (final RoundMember member in round.present) {
    if (member.isLead && !member.isMe) {
      return member.lastSeen;
    }
  }
  return null;
}
