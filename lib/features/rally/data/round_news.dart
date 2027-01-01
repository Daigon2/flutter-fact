/// Wann ein neu gelesener Stand für `watch` eine Nachricht wert ist.
library;

import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

/// Neu ist eine neue Fassung, im Warteraum und im Finale auch ein Lebenszeichen
/// einer Leitung. Sonst böte das Handy nach drei Minuten „Los geht’s“ an oder
/// blätterte weiter, obwohl sie da ist (E-462). Unterwegs will die Leitung
/// wissen, wann sich jedes Team zuletzt gemeldet hat.
bool isRoundNews(RoundSnapshot? before, RoundSnapshot? after) {
  if (before == null || after == null) {
    return !identical(before, after);
  }
  return before.version != after.version ||
      ((after.state == RoundState.open ||
              after.state == RoundState.revealing) &&
          _leadsSeen(before) != _leadsSeen(after)) ||
      _teamsSeen(before) != _teamsSeen(after);
}

String _leadsSeen(RoundSnapshot round) => <DateTime>[
  for (final RoundMember member in round.present)
    if (member.isLead && !member.isMe) member.lastSeen,
].join();

String _teamsSeen(RoundSnapshot round) => <DateTime?>[
  for (final LeadTeam team in round.planned?.lead?.teams ?? const <LeadTeam>[])
    team.lastSeen,
].join();
