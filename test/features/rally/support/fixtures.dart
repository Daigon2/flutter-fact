/// Die Beispieldateien, gegen die Attrappe **und** Datenbank laufen.
library;

import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

Object? _read(String name) =>
    jsonDecode(File('test/features/rally/fixtures/$name').readAsStringSync());

List<Map<String, Object?>> _maps(Object? list) =>
    (list! as List<Object?>).cast<Map<String, Object?>>();

/// Ein Name und was daraus wird (`name_cases.json`).
final class NameCase {
  NameCase._(Map<String, Object?> json)
    : title = json['title']! as String,
      input = json['input']! as String,
      saved = json['saved'] as String?,
      problem = json['problem'] as String?,
      isBlockedWord = json['blockedWord'] == true;

  /// Worum es geht.
  final String title;

  /// Die Eingabe.
  final String input;

  /// Wie der Server ihn speichert.
  final String? saved;

  /// Der Name des `RoundNameProblem`, wenn die Form nicht stimmt.
  final String? problem;

  /// Enthält er ein Wort der Sperrliste? Das weiß nur der Server.
  final bool isBlockedWord;
}

/// Alle Namen.
final List<NameCase> nameCases = <NameCase>[
  for (final Map<String, Object?> json in _maps(_read('name_cases.json')))
    NameCase._(json),
];

final Map<String, Object?> _scoring =
    _read('scoring_cases.json')! as Map<String, Object?>;

/// Eine Station, S1 bis S7.
final class StationCase {
  StationCase._(Map<String, Object?> json)
    : no = json['no']! as String,
      kind = json['kind']! as String,
      takesHint = json['hint'] == true,
      answers = <bool>[
        for (final Object? answer in json['answers']! as List<Object?>)
          answer == 'right',
      ],
      points = json['points']! as int,
      state = json['state']! as String;

  /// Die Nummer im Plan.
  final String no;

  /// `text`, `choice` oder `compass`.
  final String kind;

  /// Nimmt das Team vorher den Hinweis?
  final bool takesHint;

  /// Ist die Antwort richtig, je Versuch. Leer heißt ausgelassen.
  final List<bool> answers;

  /// Was die Station einbringt.
  final int points;

  /// Der Name des `StationState` danach.
  final String state;
}

/// S1 bis S7.
final List<StationCase> stationCases = <StationCase>[
  for (final Map<String, Object?> json in _maps(_scoring['stations']))
    StationCase._(json),
];

/// Was ein Team an einer Station tut.
enum StationDeed {
  /// Sofort richtig.
  right,

  /// Erst falsch, dann richtig.
  second,

  /// Zweimal falsch.
  wrong,

  /// Ausgelassen.
  skip,
}

/// Ein Schritt eines Teams.
typedef TeamStep = ({Duration at, StationDeed deed, bool reported});

/// Eine erwartete Zeile der Rangliste.
typedef ExpectedRank = ({
  int answers,
  int speed,
  int? rank,
  SpeedRefusal? refused,
});

Duration _time(String text) {
  final List<String> parts = text.split(':');
  return Duration(
    minutes: int.parse(parts.first),
    seconds: int.parse(parts.last),
  );
}

/// Eine ganze Runde, S8 bis S19.
final class RoundCase {
  RoundCase._(Map<String, Object?> json)
    : no = json['no']! as String,
      title = json['title']! as String,
      stationCount = json['stationCount']! as int,
      limit = Duration(minutes: json['limitMinutes']! as int),
      legMeters = (json['legMeters']! as num).toDouble(),
      needsExactTime = json['exactTime'] == true,
      teams = <({List<TeamStep> steps, Duration? leavesAt})>[
        for (final Map<String, Object?> team in _maps(json['teams']))
          (
            steps: <TeamStep>[
              for (final Map<String, Object?> step in _maps(team['stations']))
                (
                  at: _time(step['at']! as String),
                  deed: StationDeed.values.byName(step['do']! as String),
                  reported: step['reported'] == true,
                ),
            ],
            leavesAt: team['leavesAt'] == null
                ? null
                : _time(team['leavesAt']! as String),
          ),
      ],
      expected = <ExpectedRank>[
        for (final Map<String, Object?> row in _maps(json['expected']))
          (
            answers: row['answers']! as int,
            speed: row['speed']! as int,
            rank: row['rank'] as int?,
            refused: switch (row['refused']) {
              final String name => SpeedRefusal.values.byName(name),
              _ => null,
            },
          ),
      ];

  /// Die Nummer im Plan.
  final String no;

  /// Worum es geht.
  final String title;

  /// Wie viele Stationen die Runde hat.
  final int stationCount;

  /// Das Zeitlimit.
  final Duration limit;

  /// Luftlinie von einer Station zur nächsten und vom Start zur ersten. Alle
  /// liegen auf einer Geraden.
  final double legMeters;

  /// Geht es um dieselbe Millisekunde? Dann nur mit gestellter Uhr.
  final bool needsExactTime;

  /// Was die Teams tun, in ihrer eigenen Reihenfolge.
  final List<({List<TeamStep> steps, Duration? leavesAt})> teams;

  /// Was herauskommt, je Team in der Reihenfolge von [teams].
  final List<ExpectedRank> expected;
}

/// S8 bis S19.
final List<RoundCase> roundCases = <RoundCase>[
  for (final Map<String, Object?> json in _maps(_scoring['rounds']))
    RoundCase._(json),
];

/// Eine Schätzfrage und was die Teams getippt haben, S20 bis S27.
final class EstimateCase {
  EstimateCase._(Map<String, Object?> json)
    : no = json['no']! as String,
      title = json['title']! as String,
      value = _number(json['value']! as num),
      guesses = <PlanNumber?>[
        for (final Object? guess in json['guesses']! as List<Object?>)
          guess == null ? null : _number(guess as num),
      ],
      excluded = <int>{
        ...(json['excluded'] as List<Object?>? ?? const <Object?>[])
            .cast<int>(),
      },
      expected = (json['expected']! as List<Object?>).cast<int>();

  static PlanNumber _number(num value) =>
      PlanNumber.thousandths((value * 1000).round());

  /// Die Nummer im Plan.
  final String no;

  /// Worum es geht.
  final String title;

  /// Der echte Wert.
  final PlanNumber value;

  /// Je Team sein Tipp, `null` ohne.
  final List<PlanNumber?> guesses;

  /// Die Nummern der Teams außer Wertung.
  final Set<int> excluded;

  /// Je Team die Punkte.
  final List<int> expected;
}

/// S20 bis S27.
final List<EstimateCase> estimateCases = <EstimateCase>[
  for (final Map<String, Object?> json in _maps(_scoring['estimates']))
    EstimateCase._(json),
];

/// Was die Leitung in einem Beispiel tut.
typedef LeadDeed = ({String deed, int team, int station, int points});

/// Eine geplante Runde, S24, S28 und S29. Alle spielen dieselben [steps], nur
/// die Leitung greift anders ein.
final class PlannedCase {
  PlannedCase._(Map<String, Object?> json)
    : no = json['no']! as String,
      title = json['title']! as String,
      deeds = <LeadDeed>[
        for (final Map<String, Object?> deed in _maps(json['lead']))
          (
            deed: deed['do']! as String,
            team: deed['team'] as int? ?? 0,
            station: deed['station'] as int? ?? 0,
            points: deed['points'] as int? ?? 0,
          ),
      ],
      expected = <({int answers, int speed, int total, int? rank})>[
        for (final Map<String, Object?> row in _maps(json['expected']))
          (
            answers: row['answers']! as int,
            speed: row['speed']! as int,
            total: row['total']! as int,
            rank: row['rank'] as int?,
          ),
      ];

  static final Map<String, Object?> _json =
      _scoring['planned']! as Map<String, Object?>;

  /// Wie viele Stationen.
  static final int stationCount = _json['stationCount']! as int;

  /// Siehe [RoundCase.legMeters].
  static final double legMeters = (_json['legMeters']! as num).toDouble();

  /// Je Team seine Schritte in seiner Reihenfolge.
  static final List<List<({Duration at, StationDeed deed})>> steps =
      <List<({Duration at, StationDeed deed})>>[
        for (final Map<String, Object?> team in _maps(_json['teams']))
          <({Duration at, StationDeed deed})>[
            for (final Map<String, Object?> step in _maps(team['stations']))
              (
                at: _time(step['at']! as String),
                deed: StationDeed.values.byName(step['do']! as String),
              ),
          ],
      ];

  /// Die Nummer im Plan.
  final String no;

  /// Worum es geht.
  final String title;

  /// Was die Leitung tut, kurz bevor das letzte Team fertig ist.
  final List<LeadDeed> deeds;

  /// Je Team.
  final List<({int answers, int speed, int total, int? rank})> expected;
}

/// S24 bis S29.
final List<PlannedCase> plannedCases = <PlannedCase>[
  for (final Map<String, Object?> json in _maps(PlannedCase._json['cases']))
    PlannedCase._(json),
];

/// Was für eine Zahl von Teams herauskommt.
typedef ExpectedFairness = ({List<int> meters, double ratio, bool isFair});

/// Eine Route und wie fair sie ist (`route_cases.json`), gerechnet mit
/// `rally-engine.js`. Orte in Metern östlich und nördlich vom Start.
final class RouteCase {
  RouteCase._(Map<String, Object?> json)
    : no = json['no']! as String,
      title = json['title']! as String,
      stations = <(num, num)>[
        for (final Object? point in json['stations']! as List<Object?>)
          _point(point),
      ],
      finish = json['finish'] == null ? null : _point(json['finish']),
      meters = json['meters']! as int,
      minutes = json['minutes']! as int,
      teams = <int, ExpectedFairness>{
        for (final MapEntry<String, Object?>(:String key, :Object? value)
            in (json['teams']! as Map<String, Object?>).entries)
          int.parse(key): _fairness(value! as Map<String, Object?>),
      };

  static (num, num) _point(Object? json) {
    final List<Object?> point = json! as List<Object?>;
    return (point[0]! as num, point[1]! as num);
  }

  static ExpectedFairness _fairness(Map<String, Object?> json) => (
    meters: (json['meters']! as List<Object?>).cast<int>(),
    ratio: (json['ratio']! as num).toDouble(),
    isFair: json['fair']! as bool,
  );

  /// Die Nummer.
  final String no;

  /// Worum es geht.
  final String title;

  /// Die Stationen.
  final List<(num, num)> stations;

  /// Das Ziel, ohne geht es zurück zum Start.
  final (num, num)? finish;

  /// Der ganze Fußweg in der Reihenfolge des Plans.
  final int meters;

  /// Wie lange Erwachsene dafür brauchen.
  final int minutes;

  /// Je Zahl von Teams.
  final Map<int, ExpectedFairness> teams;
}

/// F1 bis F7.
final List<RouteCase> routeCases = <RouteCase>[
  for (final Map<String, Object?> json in _maps(_read('route_cases.json')))
    RouteCase._(json),
];
