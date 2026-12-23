/// Die Beispieldateien, gegen die Attrappe **und** Datenbank laufen.
library;

import 'dart:convert';
import 'dart:io';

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
typedef ExpectedRank = ({int answers, int speed, int? rank});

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
          ),
      ];

  static Duration _time(String text) {
    final List<String> parts = text.split(':');
    return Duration(
      minutes: int.parse(parts.first),
      seconds: int.parse(parts.last),
    );
  }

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
