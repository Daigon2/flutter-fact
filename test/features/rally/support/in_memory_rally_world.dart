/// Der Vertrag gegen die Attrappe.
library;

import 'dart:io';
import 'dart:math';

import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/data/in_memory/round_name_filter.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

import 'rally_game.dart';
import 'rally_world.dart';

/// Die Stadt der Tests.
const CityId testCity = CityId('stadt');

/// Der Startpunkt der Tests.
const RoundPoint testStart = RoundPoint(48.137, 11.575);

/// Eine Attrappe mit gestellter Uhr und der ganzen Wortliste.
final class InMemoryRallyWorld implements PlanWorld {
  /// Erzeugt eine frische Welt. Mit [clock] läuft die Uhr, sonst steht sie. Ein
  /// eigener [server] geht auch.
  InMemoryRallyWorld({DateTime Function()? clock, InMemoryRallyServer? server})
    : server =
          server ??
          InMemoryRallyServer(
            clock: clock,
            random: Random(1),
            blockedTerms: blockedTermsOfTheDatabase,
          );

  /// Der Server, falls ein Test mehr braucht als der Vertrag.
  final InMemoryRallyServer server;

  final Map<Person, RallyPerson> _people = <Person, RallyPerson>{};
  final Map<String, RallyPuzzle> _puzzles = <String, RallyPuzzle>{};

  @override
  CityId get city => testCity;

  @override
  RoundPoint get start => testStart;

  @override
  Duration get blur => Duration.zero;

  @override
  String? whyNot(RallyAbility ability) => null;

  RallyPerson _of(Person person) => _people.putIfAbsent(
    person,
    () => person.isGuest ? RallyPerson.guest() : RallyPerson.account(),
  );

  @override
  Future<InMemoryRallyPhone> phone(
    Person person, {
    String languageCode = 'de',
  }) async => server.phone(_of(person), languageCode: languageCode);

  @override
  Future<List<TestStation>> stations(
    int count, {
    StationKind kind = StationKind.text,
    double legMeters = 150,
    bool hasHint = true,
  }) async {
    final List<(RallyPuzzle, TestStation)> made = <(RallyPuzzle, TestStation)>[
      for (int i = 1; i <= count; i++)
        _station(
          _puzzles.length + i,
          kind,
          // Nach Norden: Ein Grad Breite sind 111.194,93 m.
          RoundPoint(
            start.latitude + i * legMeters / 111194.93,
            start.longitude,
          ),
          hasHint: hasHint,
        ),
    ];
    for (final (RallyPuzzle puzzle, _) in made) {
      _puzzles[puzzle.puzzleId] = puzzle;
    }
    server.addPuzzles(made.map(((RallyPuzzle, TestStation) m) => m.$1));
    return <TestStation>[for (final (_, TestStation station) in made) station];
  }

  @override
  Future<void> elapse(RoundId round, Duration by) async => server.elapse(by);

  @override
  Future<void> block(Person by, Person whom) async =>
      server.block(_of(by), _of(whom));

  @override
  Future<void> archiveFactOf(TestStation station) async =>
      server.archiveFact(station.factId);

  @override
  Future<void> closeAccount(Person person) async =>
      server.closeAccount(_of(person));

  @override
  Future<void> upgrade(Person guest) async => server.upgrade(_of(guest));

  @override
  Future<RallyPlans> plans(Person person, {String languageCode = 'de'}) =>
      phone(person, languageCode: languageCode);

  @override
  Future<List<String>> reportedTexts() async => <String>[
    for (final RallyReport report in server.reports) ?report.text,
  ];

  @override
  Future<TestStation> estimateOfFact() async {
    final TestStation station = (await stations(1)).single;
    final RallyPuzzle old = _puzzles[station.puzzleId]!;
    server.addPuzzles(<RallyPuzzle>[
      RallyPuzzle(
        puzzleId: old.puzzleId,
        versionId: old.versionId,
        factId: old.factId,
        cityId: old.cityId,
        point: old.point,
        grading: PuzzleGrading.estimate,
        texts: old.texts,
      ),
    ]);
    return station;
  }

  @override
  Future<void> revisePuzzleOf(
    TestStation station, {
    required String question,
  }) async {
    final RallyPuzzle old = _puzzles[station.puzzleId]!;
    server.addPuzzles(<RallyPuzzle>[
      RallyPuzzle(
        puzzleId: old.puzzleId,
        versionId: '${old.versionId}-neu',
        factId: old.factId,
        cityId: old.cityId,
        point: old.point,
        grading: old.grading,
        type: old.type,
        correctChoiceId: old.correctChoiceId,
        expectedNumber: old.expectedNumber,
        texts: <String, RallyPuzzleText>{
          for (final MapEntry<String, RallyPuzzleText>(
                :String key,
                :RallyPuzzleText value,
              )
              in old.texts.entries)
            key: RallyPuzzleText(
              place: value.place,
              question: question,
              explanation: value.explanation,
              accepted: value.accepted,
              choices: value.choices,
              hint: value.hint,
            ),
        },
      ),
    ]);
  }
}

/// Was nur ein Handy an der Attrappe kann: Funkloch, verlorene Antwort, Fehler.
extension FakePhone on RallyPlayer {
  /// Das Handy samt seinen Schaltern.
  InMemoryRallyPhone get fake => phone as InMemoryRallyPhone;
}

/// Eine Station und ihre Kehrseite.
(RallyPuzzle, TestStation) _station(
  int no,
  StationKind kind,
  RoundPoint point, {
  required bool hasHint,
}) {
  final String thousandth = '$no'.padLeft(3, '0');
  final (
    PuzzleGrading grading,
    Map<String, String> right,
    Map<String, String> wrong,
  ) = switch (kind) {
    StationKind.text => (
      PuzzleGrading.text,
      <String, String>{'de': 'Drachen$no', 'en': 'Dragon$no'},
      <String, String>{'de': 'Kamel', 'en': 'Camel'},
    ),
    StationKind.number => (
      PuzzleGrading.number,
      // Jede richtige wäre in der anderen Sprache falsch: T25 prüft das.
      <String, String>{'de': '1.$thousandth', 'en': '1,$thousandth'},
      <String, String>{'de': '1,$thousandth', 'en': '1.$thousandth'},
    ),
    StationKind.choice => (
      PuzzleGrading.choice,
      <String, String>{'de': 'b', 'en': 'b'},
      <String, String>{'de': 'a', 'en': 'a'},
    ),
    StationKind.compass => (
      PuzzleGrading.text,
      <String, String>{'de': 'Nordosten', 'en': 'north-east'},
      <String, String>{'de': 'Süden', 'en': 'south'},
    ),
  };
  RallyPuzzleText text(String language) {
    final bool german = language == 'de';
    return RallyPuzzleText(
      place: german ? 'Platz $no' : 'Square $no',
      question: german ? 'Was steht hier? ($no)' : 'What is here? ($no)',
      explanation: german ? 'Weil Nummer $no.' : 'Because of number $no.',
      hint: !hasHint
          ? null
          : german
          ? 'Schau nach oben ($no).'
          : 'Look up ($no).',
      accepted: grading == PuzzleGrading.text
          ? <String>[right[language]!]
          : const <String>[],
      choices: kind == StationKind.choice
          ? <RoundChoice>[
              RoundChoice(id: 'a', label: german ? 'ein Haus' : 'a house'),
              RoundChoice(id: 'b', label: german ? 'ein Baum' : 'a tree'),
            ]
          : const <RoundChoice>[],
    );
  }

  final RallyPuzzle puzzle = RallyPuzzle(
    puzzleId: 'raetsel-$no',
    versionId: 'fassung-$no',
    factId: no,
    cityId: testCity,
    point: point,
    grading: grading,
    type: kind == StationKind.compass ? 'kompass' : null,
    correctChoiceId: kind == StationKind.choice ? 'b' : null,
    expectedNumber: kind == StationKind.number ? 1000 + no : null,
    texts: <String, RallyPuzzleText>{'de': text('de'), 'en': text('en')},
  );
  return (
    puzzle,
    TestStation(
      factId: puzzle.factId,
      puzzleId: puzzle.puzzleId,
      versionId: puzzle.versionId,
      kind: kind,
      right: right,
      wrong: wrong,
      explanation: <String, String>{
        for (final MapEntry<String, RallyPuzzleText>(
              :String key,
              :RallyPuzzleText value,
            )
            in puzzle.texts.entries)
          key: value.explanation,
      },
      hint: !hasHint
          ? null
          : <String, String>{
              for (final MapEntry<String, RallyPuzzleText>(
                    :String key,
                    :RallyPuzzleText value,
                  )
                  in puzzle.texts.entries)
                key: value.hint!,
            },
    ),
  );
}

/// Die Wortliste, wie die Migrationen sie anlegen. Gelesen statt abgeschrieben,
/// damit sie nicht auseinanderläuft.
final List<BlockedTerm> blockedTermsOfTheDatabase = <BlockedTerm>[
  for (final File file in Directory(
    'supabase/migrations',
  ).listSync().whereType<File>())
    for (final RegExpMatch insert in RegExp(
      r'insert into private\.username_blocked_terms\(term,whole_word\) values([^;]*);',
    ).allMatches(file.readAsStringSync()))
      for (final RegExpMatch row in RegExp(
        r"\('([a-z0-9]+)',(true|false)\)",
      ).allMatches(insert[1]!))
        BlockedTerm(row[1]!, isWholeWord: row[2] == 'true'),
];
