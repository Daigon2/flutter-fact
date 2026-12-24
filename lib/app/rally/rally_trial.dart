/// Der Probebetrieb: eine ganze Runde auf einem Handy, ohne Server.
///
/// `--dart-define=NEW_FEATURES=rally --dart-define=RALLY_TRIAL=true`, und nur in
/// einem Bau zum Entwickeln. In einem Release-Build ist [rallyTrialIsBuiltIn]
/// eine Konstante `false`, der Rest fällt beim Bauen heraus.
///
/// Der Server ist der gespielte aus den Tests. Er kennt keine Lösungen, denn die
/// App bekommt keine; was hier richtig ist, steht in [trialAnswerOf].
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/rally/data/in_memory/in_memory_rally_server.dart';
import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob dieser Bau den Probebetrieb kennt.
const bool rallyTrialIsBuiltIn =
    !kReleaseMode && bool.fromEnvironment('RALLY_TRIAL');

/// Der Probebetrieb, `null` ohne. Einer je Start der App.
final Provider<RallyTrial?> rallyTrialProvider = Provider<RallyTrial?>((ref) {
  if (!rallyTrialIsBuiltIn) {
    return null;
  }
  final RallyTrial trial = RallyTrial();
  ref.onDispose(trial.dispose);
  return trial;
});

/// Was im Probebetrieb richtig ist: die erste Auswahl, beim Kompass Norden,
/// sonst die 7. So steht es auch im Streifen.
String trialAnswerOf(RoundQuestion question) =>
    question.choices.firstOrNull?.id ?? _typedAnswer(question.type);

String _typedAnswer(String? type) => type == 'kompass' ? 'N' : '7';

/// Die Rätsel aus [facts], mit erfundenen Lösungen.
Iterable<RallyPuzzle> trialPuzzlesOf(
  Iterable<Fact> facts, {
  required List<String> languages,
}) sync* {
  for (final Fact fact in facts) {
    final city = fact.city?.id;
    final coordinates = fact.coordinates;
    if (city == null || coordinates == null) {
      continue;
    }
    for (final FactPuzzle puzzle in fact.puzzles) {
      final String? version = puzzle.versionId;
      if (version == null) {
        continue;
      }
      final List<RoundChoice> choices = <RoundChoice>[
        for (int i = 0; i < puzzle.choices.length; i++)
          RoundChoice(
            id: puzzle.choiceIds.elementAtOrNull(i) ?? '$i',
            label: puzzle.choices[i],
          ),
      ];
      yield RallyPuzzle(
        puzzleId: puzzle.id ?? version,
        versionId: version,
        factId: fact.id.value,
        cityId: city,
        point: RoundPoint(coordinates.latitude, coordinates.longitude),
        type: puzzle.type,
        grading: choices.isEmpty ? PuzzleGrading.text : PuzzleGrading.choice,
        correctChoiceId: choices.firstOrNull?.id,
        isFindable: puzzle.isFindable,
        texts: <String, RallyPuzzleText>{
          for (final String language in languages)
            if (puzzle.isAvailableIn(language))
              language: _textOf(fact, puzzle, choices, language),
        },
      );
    }
  }
}

RallyPuzzleText _textOf(
  Fact fact,
  FactPuzzle puzzle,
  List<RoundChoice> choices,
  String language,
) {
  final FactText text = fact.contentFor(language);
  return RallyPuzzleText(
    place: text.place?.split(',').first.trim() ?? text.title ?? '',
    question: puzzle.question,
    explanation: puzzle.explanation ?? '',
    choices: choices,
    accepted: <String>[_typedAnswer(puzzle.type)],
    hint: puzzle.hint,
  );
}

/// Der gespielte Server und wer außer der Person am Handy mitspielt.
final class RallyTrial {
  /// Erzeugt den Probebetrieb. [pace] ist die Zeit, die eine gespielte Person
  /// für Weg und Antwort braucht.
  RallyTrial({
    InMemoryRallyServer? server,
    this.pace = const Duration(seconds: 12),
  }) : _server = server ?? InMemoryRallyServer(clock: DateTime.now);

  /// Wer dazukommen kann, der Reihe nach.
  static const List<String> names = <String>['Mia', 'Ben', 'Lea'];

  /// Siehe Konstruktor.
  final Duration pace;

  final InMemoryRallyServer _server;
  final Map<String?, RallyPerson> _people = <String?, RallyPerson>{};
  final List<_TrialMate> _mates = <_TrialMate>[];

  /// Das Handy für [account], ohne Konto das eines Gastes.
  RallyRounds phoneOf(String? account, {required String languageCode}) =>
      _server.phone(
        _people.putIfAbsent(
          account,
          () => account == null ? RallyPerson.guest() : RallyPerson.account(),
        ),
        languageCode: languageCode,
      );

  /// Nimmt die Rätsel aus [facts] auf.
  void learn(Iterable<Fact> facts) =>
      _server.addPuzzles(trialPuzzlesOf(facts, languages: _server.languages));

  /// Lässt die nächste gespielte Person mit [code] beitreten. `false`, wenn
  /// niemand mehr da ist oder die Runde sie nicht nimmt.
  Future<bool> addMate(RoundCode code) async {
    final _TrialMate? mate = _nextMate();
    if (mate == null) {
      return false;
    }
    try {
      mate.follow(await mate.phone.join(code, mate.name, newOperationId()));
      return true;
    } on RallyFailure {
      _mates.remove(mate);
      return false;
    }
  }

  /// Lässt eine gespielte Person eine Runde auf [route] anlegen und starten,
  /// sobald noch jemand dabei ist. Liefert den Code.
  Future<RoundCode?> beInvited(RoundRoute route) async {
    final _TrialMate? mate = _nextMate();
    if (mate == null) {
      return null;
    }
    try {
      final RoundSnapshot round = await mate.phone.open(
        RoundRequest(
          cityId: route.cityId,
          puzzleVersionIds: route.puzzleVersionIds,
          startPoint: route.start,
          duration: RoundDuration.sixty,
          teamCount: 1,
          name: mate.name,
        ),
        newOperationId(),
      );
      mate.follow(round);
      return round.code;
    } on RallyFailure {
      _mates.remove(mate);
      return null;
    }
  }

  /// Wer in keiner Runde mehr ist, darf wieder mitspielen.
  _TrialMate? _nextMate() {
    _mates.removeWhere((_TrialMate mate) => mate.isDone);
    final String? name = names
        .where((String name) => _mates.every((_TrialMate m) => m.name != name))
        .firstOrNull;
    if (name == null) {
      return null;
    }
    final _TrialMate mate = _TrialMate(
      name,
      _server.phone(RallyPerson.account()),
      pace,
    );
    _mates.add(mate);
    return mate;
  }

  /// Beendet alle gespielten Personen.
  void dispose() {
    for (final _TrialMate mate in _mates) {
      mate.stop();
    }
  }
}

/// Eine gespielte Person.
///
/// In einem Team nur aus Gespielten macht sie alles. Spielt ein Mensch mit,
/// lässt sie ihm die Arbeit und antwortet nur an jeder dritten Station, damit
/// man auch sieht, wie das ist.
final class _TrialMate {
  _TrialMate(this.name, this.phone, this._pace);

  final String name;
  final RallyRounds phone;
  final Duration _pace;

  StreamSubscription<RoundUpdate>? _watching;
  Timer? _next;
  bool isDone = false;

  void follow(RoundSnapshot round) {
    _watching = phone
        .watch(round.id)
        .listen(
          (RoundUpdate update) => _plan(update.snapshot),
          onError: (Object _) => stop(),
          onDone: stop,
        );
  }

  void stop() {
    isDone = true;
    _next?.cancel();
    unawaited(_watching?.cancel());
  }

  void _plan(RoundSnapshot? round) {
    if (round == null || isDone || (_next?.isActive ?? false)) {
      return;
    }
    final RoundAction? action = _actionIn(round);
    if (action != null) {
      _next = Timer(
        _pace,
        () => reportDetached(_do(round.id, action), origin: 'rally.trial.mate'),
      );
    }
  }

  Future<void> _do(RoundId id, RoundAction action) async {
    try {
      final RoundReply reply = await phone.act(id, action, newOperationId());
      _plan(reply.snapshot);
    } on RallyFailure {
      // Jemand war schneller. Der nächste Stand sagt, was zu tun ist.
    }
  }

  RoundAction? _actionIn(RoundSnapshot round) {
    if (round.state == RoundState.open) {
      return round.me.isLead && round.present.length > 1
          ? const StartRound()
          : null;
    }
    final RoundStation? station = round.stations
        .where((RoundStation each) => !each.state.isSettled)
        .firstOrNull;
    if (round.state != RoundState.running || station == null) {
      return null;
    }
    final bool hasHuman = round.present.any(
      (RoundMember each) =>
          each.team == round.myTeam && !RallyTrial.names.contains(each.name),
    );
    final bool isThird = station.no % 3 == 0;
    if (station.state == StationState.ahead) {
      return hasHuman ? null : ReportArrival(station.no, ArrivalKind.located);
    }
    if (hasHuman && !isThird) {
      return null;
    }
    // Ohne Menschen geht jede dritte daneben, sonst wäre es kein Spiel.
    if (!hasHuman && isThird) {
      return SkipStation(station.no);
    }
    return AnswerStation(
      station.no,
      attempt: station.state == StationState.secondTry ? 2 : 1,
      languageCode: 'de',
      answer: trialAnswerOf(station.question!),
    );
  }
}
