/// Wer im Warteraum starten kann und was noch fehlt.
library;

import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';

/// Der Warteraum, wie ihn eine Person gerade sieht.
final class WaitingRoom {
  /// Liest [round] zur Serverzeit [now].
  WaitingRoom(this.round, DateTime now)
    : mayStart = round.mayStart(now),
      lead = _leadOf(round);

  /// Der Stand.
  final RoundSnapshot round;

  /// Darf diese Person jetzt starten?
  final bool mayStart;

  /// Der Gastgeber, solange er da ist.
  final RoundMember? lead;

  /// Wie viele Leute noch fehlen, damit jedes Team besetzt ist.
  int get missing {
    final int missing = round.teamCount - round.present.length;
    return missing > 0 ? missing : 0;
  }

  /// Ist niemand sonst da?
  bool get isAlone => round.present.length == 1;

  /// Zu dritt in zwei Teams spielt eine Person allein gegen zwei.
  bool get isUnfair => round.teamCount == 2 && round.present.length == 3;

  /// Wie lange der Gastgeber noch schweigen darf, bevor alle starten dürfen.
  /// `null`, wenn sich daran für diese Person nichts mehr ändert.
  Duration? leadWaitsUntil(DateTime now) {
    final RoundMember? lead = this.lead;
    return lead == null || lead.isMe || mayStart
        ? null
        : RoundRules.leadSilence - now.difference(lead.lastSeen);
  }

  static RoundMember? _leadOf(RoundSnapshot round) {
    for (final RoundMember member in round.present) {
      if (member.isLead) {
        return member;
      }
    }
    return null;
  }
}
