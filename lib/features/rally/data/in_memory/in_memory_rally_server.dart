/// Der Server der Runde, im Speicher gespielt.
///
/// Zweite Fassung derselben Regeln wie in der Datenbank, für Tests, zum
/// Zeigen und für den Probebetrieb. `rally_contract.dart` hält beide zusammen.
/// Er lehnt alles ab, was der echte ablehnt, und kennt eigene Lösungen: Aus
/// seinen Ständen erfährt die App nicht mehr als aus den echten.
///
/// Die Reihenfolge der Prüfungen ist Teil des Vertrags: Quittung, dabei?,
/// fällige Übergänge, Zustand, Rolle, Inhalt.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/data/in_memory/round_name_filter.dart';
import 'package:fact_app/features/rally/data/in_memory/round_scoring.dart';
import 'package:fact_app/features/rally/data/round_news.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_order.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:fact_app/kernel/city_id.dart';

part 'in_memory_plans.dart';
part 'in_memory_rally_phone.dart';
part 'in_memory_round.dart';

/// Jemand mit oder ohne Konto. Zwei Objekte sind zwei Personen.
final class RallyPerson {
  /// Mit Konto.
  RallyPerson.account() : _isGuest = false;

  /// Als Gast.
  RallyPerson.guest() : _isGuest = true;

  bool _isGuest;
  bool _isClosed = false;
  final Map<String, _Receipt> _receipts = <String, _Receipt>{};
  final List<DateTime> _wrongCodes = <DateTime>[];
  final List<DateTime> _opened = <DateTime>[];
  final List<DateTime> _reports = <DateTime>[];
  final Set<DateTime> _paidDays = <DateTime>{};
  final Set<RallyPerson> _blocked = <RallyPerson>{};
}

/// Eine Meldung, wie die Moderation sie bekäme.
typedef RallyReport = ({String? name, String reason});

/// Der gespielte Server.
final class InMemoryRallyServer {
  /// Erzeugt einen Server.
  ///
  /// Ohne [clock] **steht die Uhr**, und nur [elapse] stellt sie weiter. So ist
  /// ein Test auf die Millisekunde genau und hinterlässt keinen Timer. Mit
  /// [clock], etwa `DateTime.now`, läuft sie, und wer zuhört, erfährt vom
  /// Zeitende von selbst.
  ///
  /// [random] lost Teams und Codes aus. [cityTime] macht aus UTC die Uhrzeit
  /// der Stadt, sie entscheidet, welcher Tag für die Coins zählt.
  InMemoryRallyServer({
    Iterable<RallyPuzzle> puzzles = const <RallyPuzzle>[],
    this._clock,
    Random? random,
    this.access = RoundAccess.standard,
    this.languages = const <String>['de', 'en'],
    Iterable<BlockedTerm> blockedTerms = trialBlockedTerms,
    DateTime Function(DateTime utc)? cityTime,
  }) : _random = random ?? Random(),
       _names = RoundNameFilter(blockedTerms),
       _cityTime = cityTime ?? _centralEuropeanWinter {
    addPuzzles(puzzles);
  }

  /// Ein kleiner Ausschnitt der Wortliste für den Probebetrieb. Die ganze steht
  /// nur in der Datenbank.
  static const List<BlockedTerm> trialBlockedTerms = <BlockedTerm>[
    BlockedTerm('fuck'),
    BlockedTerm('hitler'),
    BlockedTerm('admin', isWholeWord: true),
  ];

  /// Hier steht die Uhr zu Beginn, wenn sie steht: ein Samstag, 15 Uhr in
  /// München.
  static final DateTime standingClock = DateTime.utc(2027, 1, 16, 14);

  static DateTime _centralEuropeanWinter(DateTime utc) =>
      utc.add(const Duration(hours: 1));

  static const Set<String> _reportReasons = <String>{
    'offensive',
    'sexual',
    'violence',
    'spam',
    'personal_data',
    'impersonation',
    'other',
  };

  /// Wer ein Konto braucht.
  final RoundAccess access;

  /// Die Sprachen, die jede Station haben muss.
  final List<String> languages;

  /// Was gemeldet wurde.
  final List<RallyReport> reports = <RallyReport>[];

  final DateTime Function()? _clock;
  final Random _random;
  final RoundNameFilter _names;
  final DateTime Function(DateTime utc) _cityTime;

  final Map<String, RallyPuzzle> _puzzles = <String, RallyPuzzle>{};
  final Set<int> _archivedFacts = <int>{};
  final List<_Round> _rounds = <_Round>[];
  final List<_Plan> _plans = <_Plan>[];
  final Set<InMemoryRallyPhone> _phones = <InMemoryRallyPhone>{};
  Duration _moved = Duration.zero;
  int _lastId = 0;

  /// Ist die Rallye ausgeschaltet? Dann sagt jeder Aufruf [RallySwitchedOff].
  bool get isSwitchedOff => _isSwitchedOff;
  bool _isSwitchedOff = false;

  set isSwitchedOff(bool value) {
    _isSwitchedOff = value;
    _wakeAll();
  }

  /// Wie spät es hier ist.
  DateTime get now => (_clock?.call().toUtc() ?? standingClock).add(_moved);

  /// Nimmt [puzzles] in den Katalog auf.
  void addPuzzles(Iterable<RallyPuzzle> puzzles) {
    for (final RallyPuzzle puzzle in puzzles) {
      _puzzles[puzzle.versionId] = puzzle;
    }
  }

  /// Ein Handy von [person]. Zweimal gerufen: zwei Handys derselben Person.
  InMemoryRallyPhone phone(RallyPerson person, {String languageCode = 'de'}) {
    final InMemoryRallyPhone phone = InMemoryRallyPhone._(
      this,
      person,
      languageCode,
    );
    _phones.add(phone);
    return phone;
  }

  /// Lässt [by] vergehen. Wer zuhört, erfährt, was dadurch fällig wurde.
  void elapse(Duration by) {
    _moved += by;
    _wakeAll();
  }

  /// [by] blockiert [whom].
  void block(RallyPerson by, RallyPerson whom) => by._blocked.add(whom);

  /// Die Redaktion archiviert den Fakt [factId].
  void archiveFact(int factId) => _archivedFacts.add(factId);

  /// Der Gast legt ein Konto an und bleibt dieselbe Person.
  void upgrade(RallyPerson guest) => guest._isGuest = false;

  /// [person] löscht ihr Konto: Sie verlässt ihre Runde, ihr Name verschwindet
  /// überall, die Antworten bleiben beim Team.
  void closeAccount(RallyPerson person) {
    for (final _Round round in _roundsOf(person)) {
      final _Member member = round.memberOf(person)!;
      if (round.isActive && member.isPresent) {
        _leave(round, member);
      }
      member
        ..name = null
        ..person = null;
      round.version++;
    }
    person._isClosed = true;
    _wakeAll();
  }

  /// Erst gelten alle Zuhörenden als da, dann lesen sie. Sonst hinge es an der
  /// Reihenfolge der Handys, wer das Lebenszeichen des Gastgebers sieht.
  void _wakeAll() {
    for (final InMemoryRallyPhone phone in _phones) {
      phone._beat();
    }
    for (final InMemoryRallyPhone phone in _phones.toList()) {
      phone._wake();
    }
  }

  String _newId() => 'r${++_lastId}';

  // Finden ------------------------------------------------------------------

  /// Die Runden von [person], fällige Übergänge nachgeholt.
  List<_Round> _roundsOf(RallyPerson person) => <_Round>[
    for (final _Round round in _kept())
      if (round.memberOf(person) != null) round,
  ];

  /// Alle Runden, die es noch gibt.
  List<_Round> _kept() {
    _rounds.forEach(_settle);
    _rounds.removeWhere(
      (_Round r) =>
          r.closedAt != null &&
          !now.isBefore(r.closedAt!.add(RoundRules.keptAfterEnd)),
    );
    return _rounds.toList();
  }

  _Round? _activeRoundOf(RallyPerson person) {
    for (final _Round round in _roundsOf(person)) {
      if (round.isActive && round.memberOf(person)!.isPresent) {
        return round;
      }
    }
    return null;
  }

  _Round? _currentRoundOf(RallyPerson person) {
    if (_activeRoundOf(person) case final _Round active) {
      return active;
    }
    _Round? latest;
    for (final _Round round in _roundsOf(person)) {
      if (round.belongsTo(round.memberOf(person)!) &&
          (latest == null || !round.closedAt!.isBefore(latest.closedAt!))) {
        latest = round;
      }
    }
    return latest;
  }

  ({_Round round, _Member member}) _membership(RallyPerson person, RoundId id) {
    for (final _Round round in _roundsOf(person)) {
      if (round.id == id) {
        final _Member member = round.memberOf(person)!;
        if (member.isRemoved) {
          throw const RemovedFromRound();
        }
        return (round: round, member: member);
      }
    }
    throw const RoundNotFound();
  }

  /// Die Runde hinter [code], so wie [person] ihr beitreten dürfte.
  _Round _roundByCode(RallyPerson person, RoundCode code) {
    _throttle(
      person._wrongCodes,
      RoundRules.maxWrongCodes,
      RoundRules.wrongCodeWindow,
    );
    for (final _Round round in _kept()) {
      if (round.code != code) {
        continue;
      }
      final _Member? member = round.memberOf(person);
      if (member != null && member.isRemoved) {
        throw const RemovedFromRound();
      }
      if (member == null || !member.isPresent) {
        final RallyPerson? lead = round.lead?.person;
        if (lead != null &&
            (lead._blocked.contains(person) ||
                person._blocked.contains(lead))) {
          break;
        }
      }
      if (member == null &&
          round.state == RoundState.running &&
          now.isAfter(round.startedAt!.add(round.limit ~/ 2))) {
        throw const RoundHalfOver();
      }
      return round;
    }
    person._wrongCodes.add(now);
    throw const RoundNotFound();
  }

  /// Lehnt ab, wenn in [window] schon [most] Einträge liegen.
  void _throttle(List<DateTime> entries, int most, Duration window) {
    entries.removeWhere((DateTime at) => !now.isBefore(at.add(window)));
    if (entries.length >= most) {
      throw TooManyAttempts(entries[entries.length - most].add(window));
    }
  }

  // Anlegen und beitreten ---------------------------------------------------

  void _requireOpenAccount(RallyPerson person, {required bool registered}) {
    if (person._isClosed || (registered && person._isGuest)) {
      throw const AccountRequired();
    }
  }

  RoundPreview _preview(RallyPerson person, RoundCode code) {
    _requireOpenAccount(person, registered: access.joinNeedsAccount);
    final _Round round = _roundByCode(person, code);
    return RoundPreview(
      cityId: round.cityId,
      startPoint: round.startPoint,
      limit: round.limit,
      teamCount: round.teamCount,
      stationCount: round.stations.length,
      memberCount: round.present.length,
      isRunning: round.state == RoundState.running,
    );
  }

  ({_Round round, _Member member}) _open(
    RallyPerson person,
    RoundRequest request,
    String operationId,
  ) {
    final Object payload = (
      'open',
      request.cityId,
      request.puzzleVersionIds.join('\n'),
      request.startPoint,
      request.duration,
      request.teamCount,
      request.name,
    );
    if (_receiptOf(person, operationId, payload)
        case final _RoundReceipt receipt) {
      return _replayed(person, receipt);
    }
    _requireOpenAccount(person, registered: access.openNeedsAccount);
    if (_activeRoundOf(person) case final _Round active) {
      throw AlreadyInRound(active.id);
    }
    _throttle(person._opened, RoundRules.maxOpened, RoundRules.openWindow);
    _checkTeamCount(request.teamCount);
    final List<RallyPuzzle> stations = _eligibleStations(request);
    final String name = _checkedName(request.name);

    final _Round round = _Round(
      id: RoundId(_newId()),
      code: _newCode(),
      cityId: request.cityId,
      startPoint: request.startPoint,
      limit: request.duration.asDuration,
      teamCount: request.teamCount,
      stations: stations,
      createdAt: now,
    );
    final _Member member = _Member(
      id: MemberId(_newId()),
      person: person,
      name: name,
      joinedAt: now,
    )..isLead = true;
    round.members.add(member);
    _rounds.add(round);
    person._opened.add(now);
    person._receipts[operationId] = _RoundReceipt(payload, round.id, null);
    return (round: round, member: member);
  }

  /// Anlegen oder beitreten, noch einmal gesendet: der Platz von damals mit dem
  /// Stand von heute. Wer inzwischen gegangen ist, hat keinen mehr.
  ({_Round round, _Member member}) _replayed(
    RallyPerson person,
    _RoundReceipt receipt,
  ) {
    final ({_Round round, _Member member}) seat = _membership(
      person,
      receipt.round,
    );
    if (!seat.member.isPresent && !seat.round.belongsTo(seat.member)) {
      throw const RoundNotFound();
    }
    return seat;
  }

  void _checkTeamCount(int count) {
    if (count < 1 || count > RoundRules.maxTeams) {
      throw RoundRequestRejected('team count $count');
    }
  }

  List<RallyPuzzle> _eligibleStations(RoundRequest request) {
    final List<String> ids = request.puzzleVersionIds;
    if (ids.length < RoundRules.minStations ||
        ids.length > RoundRules.maxStations) {
      throw RoundRequestRejected('station count ${ids.length}');
    }
    final Set<String> seen = <String>{};
    final List<String> refused = <String>[
      for (final String id in ids)
        if (!seen.add(id) || !_isEligible(_puzzles[id], request)) id,
    ];
    if (refused.isNotEmpty) {
      throw StationsNotEligible(List<String>.unmodifiable(refused));
    }
    return <RallyPuzzle>[for (final String id in ids) _puzzles[id]!];
  }

  bool _isEligible(RallyPuzzle? puzzle, RoundRequest request) =>
      puzzle != null &&
      puzzle.cityId == request.cityId &&
      !_archivedFacts.contains(puzzle.factId) &&
      puzzle.isEligible(languages);

  /// Eindeutig unter allen Runden, die es noch gibt, auch den beendeten: Sonst
  /// führte ein alter Zettel in eine fremde Runde.
  RoundCode _newCode() {
    while (true) {
      final String code = List<String>.generate(
        RoundCode.length,
        (_) => RoundCode.alphabet[_random.nextInt(RoundCode.alphabet.length)],
      ).join();
      if (_names.allows(code) &&
          !_rounds.any((_Round r) => r.usedCodes.contains(code))) {
        return RoundCode(code);
      }
    }
  }

  ({_Round round, _Member member}) _join(
    RallyPerson person,
    RoundCode code,
    String name,
    String operationId, {
    required bool leaveOther,
  }) {
    final Object payload = ('join', code, name, leaveOther);
    if (_receiptOf(person, operationId, payload)
        case final _RoundReceipt receipt) {
      return _replayed(person, receipt);
    }
    _requireOpenAccount(person, registered: access.joinNeedsAccount);
    final _Round round = _roundByCode(person, code);
    _Member? member = round.memberOf(person);
    if (member == null || !member.isPresent) {
      final _Round? other = _activeRoundOf(person);
      if (other != null && !leaveOther) {
        throw AlreadyInRound(other.id);
      }
      if (round.present.length >= RoundRules.maxPeople ||
          (member == null &&
              round.members.length >= RoundRules.maxDifferentPeople)) {
        throw const RoundFull();
      }
      final String free = _freeName(round, member, _checkedName(name));
      // Erst jetzt steht fest, dass er hier hineinkommt (E-472).
      if (other != null) {
        _leave(other, other.memberOf(person)!);
      }
      if (member == null) {
        member = _Member(
          id: MemberId(_newId()),
          person: person,
          name: free,
          joinedAt: now,
        );
        round.members.add(member);
      } else {
        member
          ..name = free
          ..leftAt = null;
      }
      if (round.state == RoundState.running && member.team == null) {
        _assign(member, _smallestTeam(round));
      }
      member.lastSeen = now;
      round.version++;
    }
    person._receipts[operationId] = _RoundReceipt(payload, round.id, null);
    return (round: round, member: member);
  }

  String _checkedName(String input) {
    if (RoundName.problemOf(input) != null || !_names.allows(input)) {
      throw const NameNotAllowed();
    }
    return RoundName.clean(input);
  }

  /// „Lea“, „Lea 2“, „Lea 3“. Auch Gegangene behalten ihren Namen, sie können
  /// wiederkommen, und an ihren Antworten steht er noch.
  String _freeName(_Round round, _Member? self, String name) {
    final Set<String> taken = <String>{
      for (final _Member member in round.members)
        if (!identical(member, self)) ?member.name?.toLowerCase(),
    };
    String candidate = name;
    for (int n = 2; taken.contains(candidate.toLowerCase()); n++) {
      final String suffix = ' $n';
      final String stem = String.fromCharCodes(
        name.runes.take(RoundRules.maxNameLength - suffix.length),
      );
      candidate = '${stem.trimRight()}$suffix';
    }
    return candidate;
  }

  /// Das kleinste Team, das noch etwas zu tun hat, bei Gleichstand das erste.
  _Team _smallestTeam(_Round round) {
    int size(_Team team) =>
        round.present.where((_Member m) => m.team == team).length;
    final List<_Team> playing = round.teams
        .where((_Team t) => t.current != null)
        .toList();
    return (playing.isEmpty ? round.teams : playing).reduce(
      (_Team a, _Team b) => size(b) < size(a) ? b : a,
    );
  }

  void _assign(_Member member, _Team team) {
    member
      ..team = team
      ..joinedLate = team.done * 2 >= team.runs.length;
  }

  // Aktionen ----------------------------------------------------------------

  /// Die Quittung zu [operationId]. Runden und Pläne teilen sich die Kennungen:
  /// Gleicher Inhalt heißt also auch gleiche Art.
  T? _receiptOf<T extends _Receipt>(
    RallyPerson person,
    String operationId,
    Object payload,
  ) {
    final _Receipt? receipt = person._receipts[operationId];
    if (receipt != null && receipt.payload != payload) {
      throw const OperationConflict();
    }
    return receipt as T?;
  }

  ({RoundOutcome outcome, _Round round, _Member member}) _act(
    RallyPerson person,
    RoundId id,
    RoundAction action,
    String operationId,
  ) {
    final Object payload = ('act', id, action);
    final _RoundReceipt? receipt = _receiptOf(person, operationId, payload);
    final (:_Round round, :_Member member) = _membership(person, id);
    if (receipt != null) {
      return (outcome: receipt.outcome!, round: round, member: member);
    }
    if (!member.isPresent && !round.belongsTo(member) && !member.isDismissed) {
      throw const RoundNotFound();
    }
    member.lastSeen = now;
    final RoundOutcome outcome = _perform(round, member, action);
    person._receipts[operationId] = _RoundReceipt(payload, id, outcome);
    return (outcome: outcome, round: round, member: member);
  }

  RoundOutcome _perform(_Round round, _Member member, RoundAction action) {
    switch (action) {
      case StationAction():
        return _performAtStation(round, member, action);
      case StartRound():
        if (round.state == RoundState.running) {
          return const Superseded();
        }
        _requireState(round, RoundState.open);
        _requireStarter(round, member);
        _start(round);
        return const Applied();
      case SetTeamCount(:final int count):
        _requireState(round, RoundState.open);
        _requireStarter(round, member);
        _checkTeamCount(count);
        return _change(round, round.teamCount != count, () {
          round.teamCount = count;
        });
      case RenewCode():
        _requireActive(round);
        _requireLead(member);
        return _change(round, true, () => round.renewCode(_newCode()));
      case RemoveMember(member: final MemberId id):
        _requireActive(round);
        _requireLead(member);
        final _Member target = _other(round, member, id);
        return _change(round, !target.isRemoved, () {
          target
            ..isRemoved = true
            ..leftAt ??= now;
          _endIfDone(round);
        });
      case MoveMember(member: final MemberId id, :final int team):
        _requireState(round, RoundState.running);
        _requireLead(member);
        return _move(round, id, team);
      case CancelRound():
        if (!round.isActive) {
          return const Superseded();
        }
        _requireState(round, RoundState.open);
        _requireLead(member);
        round.close(RoundState.cancelled, RoundClosing.cancelledByLead, now);
        return const Applied();
      case EndRound():
        if (!round.isActive) {
          return const Superseded();
        }
        _requireState(round, RoundState.running);
        _requireLead(member);
        round.close(RoundState.finished, RoundClosing.endedByLead, now);
        return const Applied();
      case LeaveRound():
        if (!round.isActive) {
          return const Superseded();
        }
        _leave(round, member);
        return const Applied();
      case DismissResult():
        _requireClosed(round);
        return _change(round, !member.isDismissed, () {
          member.isDismissed = true;
        });
      case ClaimReward():
        _requireClosed(round);
        return _claim(round, member);
      case ReportMember(member: final MemberId id, :final String reason):
        final _Member target = _other(round, member, id);
        if (!_reportReasons.contains(reason)) {
          throw RoundRequestRejected('report reason $reason');
        }
        final RallyPerson person = member.person!;
        _throttle(
          person._reports,
          RoundRules.maxReports,
          RoundRules.reportWindow,
        );
        person._reports.add(now);
        reports.add((name: target.name, reason: reason));
        return const Applied();
    }
  }

  RoundOutcome _change(_Round round, bool isNew, void Function() change) {
    if (!isNew) {
      return const Superseded();
    }
    change();
    round.version++;
    return const Applied();
  }

  void _requireActive(_Round round) {
    if (!round.isActive) {
      throw const RoundOver();
    }
  }

  void _requireState(_Round round, RoundState state) {
    _requireActive(round);
    if (round.state != state) {
      throw state == RoundState.open
          ? const AlreadyRunning()
          : const NotStarted();
    }
  }

  void _requireClosed(_Round round) {
    if (round.isActive) {
      throw round.state == RoundState.open
          ? const NotStarted()
          : const AlreadyRunning();
    }
  }

  void _requireLead(_Member member) {
    if (!member.isLead) {
      throw const LeadRequired();
    }
  }

  /// Der Gastgeber, oder jede Person, wenn er still ist oder es keinen gibt.
  void _requireStarter(_Round round, _Member member) {
    final _Member? lead = round.lead;
    if (lead != null &&
        !member.isLead &&
        now.difference(lead.lastSeen) < RoundRules.leadSilence) {
      throw const LeadRequired();
    }
  }

  /// Jemand anderes in dieser Runde, auch wenn er schon gegangen ist.
  _Member _other(_Round round, _Member self, MemberId id) {
    for (final _Member member in round.members) {
      if (member.id == id && !identical(member, self)) {
        return member;
      }
    }
    throw const RoundRequestRejected('member');
  }

  void _start(_Round round) {
    final List<_Member> players = round.present..shuffle(_random);
    if (players.length < round.teamCount) {
      throw TeamEmpty(round.teamCount - players.length);
    }
    for (int no = 1; no <= round.teamCount; no++) {
      final List<int> order = stationOrder(
        team: no,
        teamCount: round.teamCount,
        stationCount: round.stations.length,
      );
      round.teams.add(
        _Team(no, <_Run>[
          for (final int i in order) _Run(i + 1, round.stations[i]),
        ]),
      );
    }
    for (final (int i, _Member player) in players.indexed) {
      _assign(player, round.teams[i % round.teamCount]);
    }
    round
      ..state = RoundState.running
      ..startedAt = now
      ..version += 1;
  }

  RoundOutcome _move(_Round round, MemberId id, int no) {
    _Member? target;
    for (final _Member member in round.present) {
      if (member.id == id) {
        target = member;
      }
    }
    if (target == null || no < 1 || no > round.teams.length) {
      throw const RoundRequestRejected('move');
    }
    final _Team from = target.team!;
    if (from.no == no) {
      return const Superseded();
    }
    if (target.hasAnswered ||
        round.present.where((_Member m) => m.team == from).length == 1) {
      throw const MoveNotPossible();
    }
    _assign(target, round.teams[no - 1]);
    round.version++;
    return const Applied();
  }

  void _leave(_Round round, _Member member) {
    member.leftAt = now;
    round.version++;
    if (member.isLead) {
      member.isLead = false;
      for (final _Member heir in round.present) {
        if (!heir.person!._isGuest) {
          heir.isLead = true;
          break;
        }
      }
    }
    if (round.present.isEmpty) {
      member.endedRound = true;
      round.close(
        round.state == RoundState.open
            ? RoundState.cancelled
            : RoundState.finished,
        RoundClosing.everyoneLeft,
        now,
      );
    } else {
      _endIfDone(round);
    }
  }

  RoundOutcome _claim(_Round round, _Member member) {
    if (member.person!._isGuest) {
      throw const AccountRequired();
    }
    if (_rewardOf(round, member) is! RewardWaiting) {
      return const Superseded();
    }
    return _change(round, true, () {
      member.isPaid = true;
      member.person!._paidDays.add(_dayOf(round));
    });
  }

  DateTime _dayOf(_Round round) {
    final DateTime local = _cityTime(round.closedAt!);
    return DateTime.utc(local.year, local.month, local.day);
  }

  RoundReward? _rewardOf(_Round round, _Member member) {
    if (round.state != RoundState.finished) {
      return null;
    }
    if (member.isPaid) {
      return const RewardPaid(RoundRules.rewardCoins);
    }
    final RewardRefusal? refusal =
        member.refusal ??
        (member.person!._paidDays.contains(_dayOf(round))
            ? RewardRefusal.alreadyToday
            : null);
    return refusal == null
        ? const RewardWaiting(RoundRules.rewardCoins)
        : RewardRefused(refusal);
  }

  // An der Station -----------------------------------------------------------

  RoundOutcome _performAtStation(
    _Round round,
    _Member member,
    StationAction action,
  ) {
    if (round.state == RoundState.open) {
      throw const NotStarted();
    }
    if (!round.isActive) {
      return const TooLate();
    }
    final _Team team = member.team!;
    final _Run? run = team.runOf(action.station);
    if (run == null) {
      throw const NotTheCurrentStation();
    }
    if (run.state.isSettled) {
      return Superseded(run.settledBy);
    }
    final _Run current = team.current!;
    if (!identical(run, current)) {
      if (action is! ReportArrival && action is! SkipStation ||
          !identical(run, team.after(current)) ||
          current.state == StationState.ahead) {
        throw const NotTheCurrentStation();
      }
      current.settle(
        current.state == StationState.secondTry
            ? StationState.wrong
            : StationState.skipped,
        member,
        now,
      );
      round.version++;
    }
    final RoundOutcome outcome = switch (action) {
      ReportArrival(:final ArrivalKind kind) => _arrive(run, member, kind),
      TakeHint() => _takeHint(run, member),
      AnswerStation() => _answer(run, member, action),
      SkipStation() => _skip(run, member),
    };
    if (outcome is Applied) {
      round.version++;
      _endIfDone(round);
    }
    return outcome;
  }

  RoundOutcome _arrive(_Run run, _Member member, ArrivalKind kind) {
    if (run.state != StationState.ahead) {
      return Superseded(run.openedBy);
    }
    run
      ..state = StationState.open
      ..openedBy = member.id
      ..isReported = kind == ArrivalKind.reported;
    return const Applied();
  }

  RoundOutcome _takeHint(_Run run, _Member member) {
    if (run.state == StationState.ahead) {
      throw const NotTheCurrentStation();
    }
    if (run.puzzle.texts.values.first.hint == null) {
      throw const HintNotAvailable();
    }
    if (run.hintBy != null) {
      return Superseded(run.hintBy);
    }
    run.hintBy = member.id;
    return const Applied();
  }

  RoundOutcome _answer(_Run run, _Member member, AnswerStation action) {
    if (run.state == StationState.ahead) {
      throw const NotTheCurrentStation();
    }
    final int due = run.answers.length + 1;
    if (action.attempt == 1 && due == 2) {
      return Superseded(run.answers.last.by);
    }
    if (action.attempt != due) {
      throw RoundRequestRejected('attempt ${action.attempt}');
    }
    final bool? isRight = utf8.encode(action.answer).length > 1000
        ? null
        : run.puzzle.check(action.languageCode, action.answer);
    if (isRight == null) {
      throw const AnswerDoesNotFit();
    }
    member.hasAnswered = true;
    run.answers.add(
      TeamAnswer(
        attempt: due,
        value: action.answer,
        by: member.id,
        isRight: isRight,
      ),
    );
    if (!isRight && due == 1 && run.puzzle.allowsSecondTry) {
      run.state = StationState.secondTry;
      return const Applied();
    }
    run
      ..settle(isRight ? StationState.right : StationState.wrong, member, now)
      ..points = stationPoints(
        isRight: isRight,
        attempt: due,
        tookHint: run.hintBy != null,
      );
    return const Applied();
  }

  RoundOutcome _skip(_Run run, _Member member) {
    run.settle(
      run.state == StationState.secondTry
          ? StationState.wrong
          : StationState.skipped,
      member,
      now,
    );
    return const Applied();
  }

  // Von selbst --------------------------------------------------------------

  /// Holt nach, was fällig ist. Das Ende trägt die fällige Zeit.
  void _settle(_Round round) {
    switch (round.state) {
      case RoundState.open:
        final DateTime due = round.createdAt.add(RoundRules.waitingRoomLife);
        if (!now.isBefore(due)) {
          round.close(RoundState.cancelled, RoundClosing.expired, due);
        }
      case RoundState.running:
        final DateTime due = round.endsAt!.add(RoundRules.overtime);
        if (now.isAfter(due)) {
          round.close(RoundState.finished, RoundClosing.timeUp, due);
        }
      case RoundState.finished || RoundState.cancelled:
        break;
    }
  }

  /// Schluss, sobald jedes Team mit Leuten fertig ist.
  void _endIfDone(_Round round) {
    if (round.state == RoundState.running &&
        round.present.every((_Member m) => m.team!.current == null)) {
      round.close(RoundState.finished, RoundClosing.everyoneFinished, now);
    }
  }
}
