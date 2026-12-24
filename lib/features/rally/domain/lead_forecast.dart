/// Reicht die Zeit? Was die Leitung unterwegs wissen will (R17).
library;

import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_order.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// So lange braucht [team] nach Plan noch: der Weg über seine offenen Stationen
/// und die Zeit an jeder.
///
/// Wo das Team gerade ist, weiß die App nicht und soll sie nicht wissen. Der Weg
/// zur nächsten Station fehlt deshalb, die Schätzung ist also eher zu kurz.
Duration forecastFor(LeadSight lead, LeadTeam team) {
  final double meters = airMetersAlong(<RoundPoint>[
    for (final int no in team.open) lead.station(no)!.point,
  ]);
  final double minutes =
      meters *
          RoundRules.detour /
          1000 /
          lead.audience.kmPerHour *
          Duration.minutesPerHour +
      team.open.length * lead.audience.minutesPerQuestion;
  return Duration(seconds: (minutes * 60).round());
}

/// Die Teams, denen [left] nach Plan nicht reicht.
List<int> teamsShortOf(LeadSight lead, Duration left) => <int>[
  for (final LeadTeam team in lead.teams)
    if (forecastFor(lead, team) > left) team.no,
];
