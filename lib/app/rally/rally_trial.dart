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
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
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

/// Ein fertiger Plan aus [puzzles], solange es keinen Planer gibt (R14): in der
/// Stadt mit den meisten Rätseln von Ort zu Ort, immer zum nächsten. An der
/// zweiten Station steht die Schätzfrage [estimate], damit man das Finale
/// erlebt. `null` ohne genug Orte.
RallyPlan? trialPlanOf(
  Iterable<RallyPuzzle> puzzles, {
  required String languageCode,
  required String title,
  required String estimate,
}) {
  final Map<CityId, List<RallyPuzzle>> cities = <CityId, List<RallyPuzzle>>{};
  final Set<int> facts = <int>{};
  for (final RallyPuzzle puzzle in puzzles) {
    if (puzzle.isEligible(<String>[languageCode]) && facts.add(puzzle.factId)) {
      (cities[puzzle.cityId] ??= <RallyPuzzle>[]).add(puzzle);
    }
  }
  if (cities.isEmpty) {
    return null;
  }
  final List<RallyPuzzle> left = cities.values.reduce(
    (List<RallyPuzzle> a, List<RallyPuzzle> b) => b.length > a.length ? b : a,
  );
  if (left.length < _trialStations) {
    return null;
  }
  // In die Mitte der Liste, dort liegen nach Kennung meist bekannte Orte.
  final List<RallyPuzzle> route = <RallyPuzzle>[
    left.removeAt(left.length ~/ 2),
  ];
  while (route.length < _trialStations) {
    final RoundPoint here = route.last.point;
    final RallyPuzzle next = left.reduce(
      (RallyPuzzle a, RallyPuzzle b) =>
          here.metersTo(b.point) < here.metersTo(a.point) ? b : a,
    );
    left.remove(next);
    route.add(next);
  }
  return RallyPlan(
    cityId: route.first.cityId,
    languageCode: languageCode,
    title: title,
    start: OwnPlace(
      route.first.point,
      name: route.first.texts[languageCode]!.place,
    ),
    stations: <PlanStation>[
      for (final (int i, RallyPuzzle puzzle) in route.indexed)
        PlanStation(
          place: FactPlace(puzzle.factId),
          question: i + 1 == _estimateStation
              ? OwnQuestion(
                  question: estimate,
                  solution: const EstimateSolution(PlanNumber.whole(8430)),
                )
              : FactQuestion(puzzle.puzzleId),
        ),
    ],
    // Mit Zeitlimit, sonst ließe sich das Verlängern nicht ausprobieren.
    settings: const PlanSettings(limit: Duration(minutes: 60)),
  );
}

const int _trialStations = 5;
const int _estimateStation = 2;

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

  /// Was sie bei der Schätzfrage tippen.
  static const Map<String, String> guesses = <String, String>{
    'Mia': '6500',
    'Ben': '9100',
    'Lea': '12000',
  };

  /// Siehe Konstruktor.
  final Duration pace;

  final InMemoryRallyServer _server;
  final Map<String?, RallyPerson> _people = <String?, RallyPerson>{};
  final List<_TrialMate> _mates = <_TrialMate>[];
  final Set<RallyPerson> _hasPlan = <RallyPerson>{};
  List<RallyPuzzle> _puzzles = const <RallyPuzzle>[];

  /// Das Handy für [account], ohne Konto das eines Gastes.
  RallyRounds phoneOf(String? account, {required String languageCode}) =>
      _phoneOf(account, languageCode);

  /// Die Pläne von [account]. Der erste heißt [title] und liegt schon bereit.
  RallyPlans plansOf(
    String? account, {
    required String languageCode,
    required String title,
    required String estimate,
  }) {
    final InMemoryRallyPhone phone = _phoneOf(account, languageCode);
    final RallyPlan? example = trialPlanOf(
      _puzzles,
      languageCode: languageCode,
      title: title,
      estimate: estimate,
    );
    if (account != null && example != null && _hasPlan.add(phone.person)) {
      // Der Aufruf kommt vor dem ersten `list` an, sie laufen der Reihe nach.
      reportDetached(
        phone.create(example, newOperationId()),
        origin: 'rally.trial.plan',
      );
    }
    return phone;
  }

  InMemoryRallyPhone _phoneOf(String? account, String languageCode) =>
      _server.phone(
        _people.putIfAbsent(
          account,
          () => account == null ? RallyPerson.guest() : RallyPerson.account(),
        ),
        languageCode: languageCode,
      );

  /// Nimmt die Rätsel aus [facts] auf.
  void learn(Iterable<Fact> facts) {
    _puzzles = trialPuzzlesOf(facts, languages: _server.languages).toList();
    _server.addPuzzles(_puzzles);
  }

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

  /// Lässt eine gespielte Person eine Verabredung für heute leiten. Sie hat
  /// schon gelost, spielt selbst für das erste Team und startet, sobald das
  /// andere ein Handy hat. Am Ende löst sie auf.
  Future<RoundCode?> beInvitedToMeeting({
    required String languageCode,
    required String title,
    required String estimate,
  }) async {
    final RallyPlan? example = trialPlanOf(
      _puzzles,
      languageCode: languageCode,
      title: title,
      estimate: estimate,
    );
    final _TrialMate? mate = example == null ? null : _nextMate();
    if (mate == null) {
      return null;
    }
    try {
      final SavedPlan plan = await mate.phone.create(
        example!,
        newOperationId(),
      );
      final RoundSnapshot round = await mate.phone.openPlanned(
        PlannedRoundRequest(
          plan: plan.id,
          planVersion: plan.version,
          settings: RoundSettings(
            title: title,
            teamCount: 2,
            appointment: RoundAppointment(_server.now),
            limit: example.settings.limit,
          ),
          guests: const <String>['Mia', 'Ben', 'Lea', 'Tom', 'Ida', 'Emil'],
          name: mate.name,
        ),
        newOperationId(),
      );
      await mate.phone.act(round.id, const DrawTeams(), newOperationId());
      await mate.phone.act(round.id, const ChooseTeam(1), newOperationId());
      mate.follow(round);
      return round.code;
    } on RallyFailure {
      _mates.remove(mate);
      return null;
    }
  }

  /// Wie viel [skipAhead] vorspult: so viel, dass ein Team ohne Netz als still
  /// gilt.
  static const Duration leap = PlanRules.teamSilence;

  /// Lässt [leap] vergehen.
  void skipAhead() => _server.elapse(leap);

  /// Hat gerade ein gespieltes Team kein Netz?
  bool get hasQuietTeam =>
      _mates.any((_TrialMate mate) => !mate.phone.isOnline);

  /// Nimmt der letzten gespielten Person mit Team das Netz, oder gibt es ihr
  /// zurück.
  void toggleQuietTeam() {
    final bool isQuiet = hasQuietTeam;
    for (final _TrialMate mate in _mates.reversed) {
      if (isQuiet ? !mate.phone.isOnline : mate.hasTeam) {
        mate.phone.isOnline = isQuiet;
        // Wer zuschaut, soll es gleich sehen.
        _server.elapse(Duration.zero);
        return;
      }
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
  final InMemoryRallyPhone phone;
  final Duration _pace;

  StreamSubscription<RoundUpdate>? _watching;
  Timer? _next;
  bool isDone = false;

  /// Spielt sie gerade für ein Team?
  bool hasTeam = false;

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
    hasTeam = round?.me.team != null;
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

  /// Vor dem Start: ein Team nehmen, das noch keiner hat, oder als Leitung
  /// starten, sobald alle bereit sind.
  static RoundAction? _meetingAction(
    RoundSnapshot round,
    PlannedRound planned,
  ) {
    final List<int> free = <int>[
      for (int no = 1; no <= round.teamCount; no++)
        if (round.phoneOf(no) == null) no,
    ];
    if (round.me.isLead) {
      return round.state == RoundState.open && free.isEmpty
          ? const StartRound()
          : null;
    }
    return round.state == RoundState.open &&
            planned.canChooseTeam &&
            round.me.team == null &&
            free.isNotEmpty
        ? ChooseTeam(free.first)
        : null;
  }

  /// Unterwegs: lesen, was die Leitung schreibt. Leitet sie selbst, macht sie
  /// von jedem etwas vor, nach jeder ihrer Stationen das nächste.
  static RoundAction? _leadAction(RoundSnapshot round, PlannedRound planned) {
    if (planned.news.lastOrNull case final RoundNews news) {
      return ReadNews(news.no);
    }
    final LeadSight? lead = planned.lead;
    final int? mine = round.me.team;
    if (lead == null || mine == null) {
      return null;
    }
    final LeadTeam? other = lead.teams
        .where((LeadTeam team) => team.no != mine)
        .firstOrNull;
    final int done = lead.stations.length - lead.team(mine)!.open.length;
    if (done >= 1 && lead.message == null) {
      return const SendMessage.phrase(LeadPhrase.takeBreak);
    }
    if (done >= 2 && lead.extensions == 0 && round.limit != null) {
      return const ExtendTime(1);
    }
    if (other == null) {
      return null;
    }
    if (done >= 3 && other.adjustments.isEmpty) {
      return AdjustPoints(
        other.no,
        const PointsAdjustment(50, 'Beste Verkleidung'),
      );
    }
    // Die Schätzfrage bleibt, sonst wäre das Finale nur halb so schön.
    final int? last = other.open
        .where((int no) => no != _estimateStation)
        .lastOrNull;
    return done >= 4 &&
            last != null &&
            !lead.wouldEnd(last) &&
            !lead.stations.any((LeadStation station) => station.isClosed)
        ? CloseStation(last)
        : null;
  }

  RoundAction? _actionIn(RoundSnapshot round) {
    if (round.planned case final PlannedRound planned
        when round.isAppointment) {
      return _meetingAction(round, planned);
    }
    if (round.state == RoundState.open) {
      return round.me.isLead && round.present.length > 1
          ? const StartRound()
          : null;
    }
    if (round.planned case final PlannedRound planned
        when round.state == RoundState.running) {
      if (_leadAction(round, planned) case final RoundAction action) {
        return action;
      }
    }
    if (round.planned?.reveal case final RoundReveal reveal) {
      if (!round.me.isLead) {
        return null;
      }
      return reveal.isComplete ? const EndRound() : RevealNext(reveal.step);
    }
    final RoundStation? station = round.stations
        .where((RoundStation each) => !each.state.isSettled)
        .firstOrNull;
    if (round.state != RoundState.running || station == null) {
      return null;
    }
    final bool hasHuman = round.present.any(
      (RoundMember each) =>
          each.team == round.myTeam &&
          each.id != round.me.id &&
          !RallyTrial.names.contains(each.name),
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
      answer: station.question!.isEstimate
          ? RallyTrial.guesses[name]!
          : trialAnswerOf(station.question!),
    );
  }
}
