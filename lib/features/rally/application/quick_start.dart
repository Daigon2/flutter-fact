import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Formular des Schnellstarts und wie weit das Anlegen ist.
final class QuickStart {
  /// Erzeugt einen Stand.
  const QuickStart({
    this.duration = RoundDuration.sixty,
    this.teamCount = 1,
    this.name = '',
    this.hasChosenStart = false,
    this.route,
    this.isTooThin = false,
    this.hasNoOther = false,
    this.sending = SendingPhase.idle,
    this.nameProblem,
    this.failure,
  });

  /// Wie viel Zeit die Gruppe hat.
  final RoundDuration duration;

  /// Zusammen oder in zwei Teams.
  final int teamCount;

  /// Der Name, wie er im Feld steht.
  final String name;

  /// Auf der Karte gewählt statt am Standort?
  final bool hasChosenStart;

  /// Die vorgeschlagene Route. Ohne Startpunkt oder Fakten gibt es keine.
  final RoundRoute? route;

  /// Der Start, wie ihn der Server und alle mit dem Code sehen.
  ///
  /// Auf der Karte gewählt oder zu einer Station gerückt: genau dieser Punkt.
  /// Der eigene Standort geht nur grob hinaus (E-471).
  RoundPoint? get sharedStart => switch (route) {
    null => null,
    final RoundRoute route =>
      hasChosenStart || route.isMoved ? route.start : route.start.coarse,
  };

  /// Am Startpunkt gibt es zu wenige Stationen.
  final bool isTooThin;

  /// „Andere Route“ hat nichts anderes gefunden.
  final bool hasNoOther;

  /// Wie weit das Anlegen ist.
  final SendingPhase sending;

  /// Was am Namen nicht stimmt.
  final RoundNameProblem? nameProblem;

  /// Woran das Anlegen gescheitert ist. `StationsNotEligible` heißt: auch nach
  /// [RoundRules.maxRebuilds] neuen Routen nicht.
  final RallyFailure? failure;

  QuickStart _with({
    RoundDuration? duration,
    int? teamCount,
    String? name,
    SendingPhase? sending,
    bool hasNoOther = false,
    RoundNameProblem? nameProblem,
    RallyFailure? failure,
  }) => QuickStart(
    duration: duration ?? this.duration,
    teamCount: teamCount ?? this.teamCount,
    name: name ?? this.name,
    hasChosenStart: hasChosenStart,
    route: route,
    isTooThin: isTooThin,
    hasNoOther: hasNoOther,
    sending: sending ?? this.sending,
    nameProblem: nameProblem,
    failure: failure,
  );
}

/// Der Schnellstart: Formular, Route, Anlegen.
///
/// Bleibt stehen, wenn die Seite zugeht: Ein Gast meldet sich dazwischen an
/// und soll nichts zweimal wählen. Wer sich abmeldet, bekommt ein leeres.
final NotifierProvider<QuickStartNotifier, QuickStart> quickStartProvider =
    NotifierProvider<QuickStartNotifier, QuickStart>(QuickStartNotifier.new);

/// Hält [quickStartProvider].
class QuickStartNotifier extends Notifier<QuickStart> {
  late RoundSending _sending;
  RoundPoint? _chosenStart;
  RoundPoint? _plannedFrom;

  /// Schon gezeigte Rätselfassungen, für „Andere Route“.
  Set<String> _shown = <String>{};

  /// Vom Server abgelehnte. Sie kommen nicht wieder.
  final Set<String> _refused = <String>{};

  @override
  QuickStart build() {
    _sending = RoundSending(
      () => state = state._with(
        sending: _sending.phase,
        nameProblem: state.nameProblem,
        failure: state.failure,
      ),
    );
    ref
      ..onDispose(_sending.dispose)
      ..listen<String?>(roundAccountProvider, (String? before, String? now) {
        if (before != null && before != now) {
          _startOver();
        }
      })
      ..listen(roundRoutePlannerProvider, (_, _) => _planIfMissing())
      ..listen(roundPositionProvider, (_, _) => _planIfMissing());
    return _planned(const QuickStart());
  }

  /// Die Seite geht wieder auf. Wer inzwischen woanders steht, bekommt eine
  /// Route von dort.
  void reopen() {
    final bool isElsewhere =
        _chosenStart == null && _plannedFrom != null && _here != _plannedFrom;
    state = isElsewhere ? _replanned(state._with()) : state._with();
  }

  /// Wählt die Dauer.
  void chooseDuration(RoundDuration duration) {
    if (duration != state.duration) {
      state = _replanned(state._with(duration: duration));
    }
  }

  /// Wählt zusammen (1) oder gegeneinander (2).
  void chooseTeams(int count) {
    if (count != state.teamCount) {
      state = _replanned(state._with(teamCount: count));
    }
  }

  /// Setzt den Startpunkt auf der Karte, mit `null` wieder den Standort.
  void chooseStart(RoundPoint? point) {
    _chosenStart = point;
    state = _replanned(state._with());
  }

  /// Übernimmt, was im Namensfeld steht.
  void rename(String name) => state = state._with(name: name);

  /// Würfelt nicht, sondern lässt weg, was schon zu sehen war. Geht nichts
  /// Neues mehr, fängt es von vorn an.
  void another() {
    final RoundRoute? shown = state.route;
    if (shown == null) {
      return;
    }
    _shown.addAll(shown.puzzleVersionIds);
    QuickStart next = _planned(state._with());
    if (next.route == null) {
      _shown = <String>{};
      next = _planned(state._with());
    }
    final Set<String> before = shown.puzzleVersionIds.toSet();
    state = next._with(
      hasNoOther: next.route?.puzzleVersionIds.every(before.contains) ?? true,
    );
  }

  /// Legt die Runde an. `true`, wenn sie in `currentRoundProvider` steht.
  Future<bool> open() async {
    final RoundNameProblem? problem = RoundName.problemOf(state.name);
    if (problem != null) {
      state = state._with(nameProblem: problem);
      return false;
    }
    state = state._with();
    int rebuilds = 0;
    while (true) {
      final RoundRoute? route = state.route;
      if (route == null) {
        return false;
      }
      try {
        return await _open(route);
      } on StationsNotEligible catch (failure) {
        if (!ref.mounted) {
          return false;
        }
        _refused.addAll(failure.puzzleVersionIds);
        final bool isEnough = rebuilds++ == RoundRules.maxRebuilds;
        // Auch nach der Absage: Der nächste Druck soll nicht dasselbe fragen.
        state = _planned(state);
        if (isEnough) {
          state = state._with(failure: failure);
          return false;
        }
      } on RallyFailure catch (failure) {
        if (ref.mounted) {
          state = state._with(failure: failure);
          if (failure is AlreadyInRound) {
            reportDetached(
              ref.read(currentRoundProvider.notifier).refresh(),
              origin: 'rally.quick_start.already_in_round',
            );
          }
        }
        return false;
      }
    }
  }

  Future<bool> _open(RoundRoute route) async {
    final RallyRounds rounds = ref.read(rallyRoundsProvider);
    final RoundRequest request = RoundRequest(
      cityId: route.cityId,
      puzzleVersionIds: route.puzzleVersionIds,
      startPoint: state.sharedStart!,
      duration: state.duration,
      teamCount: state.teamCount,
      name: RoundName.clean(state.name),
    );
    final RoundSnapshot? opened = await _sending.run((
      request.cityId,
      request.puzzleVersionIds.join(' '),
      request.startPoint,
      request.duration,
      request.teamCount,
      request.name,
    ), (String operationId) => rounds.open(request, operationId));
    // Nach einem Wechsel des Kontos gehört die Runde jemand anderem.
    if (opened == null ||
        !ref.mounted ||
        !identical(rounds, ref.read(rallyRoundsProvider))) {
      return false;
    }
    ref.read(currentRoundProvider.notifier).enter(opened);
    _startOver();
    return true;
  }

  void _startOver() {
    _chosenStart = null;
    state = _replanned(QuickStart(sending: _sending.phase));
  }

  /// Der Standort ist nur so lange der Startpunkt, bis eine Route steht:
  /// Springt er, springt sie nicht mit.
  void _planIfMissing() {
    if (_plannedFrom == null) {
      state = _planned(state);
    }
  }

  RoundPoint? get _here =>
      _chosenStart ??
      switch (ref.read(roundPositionProvider)) {
        PositionKnown(isGoodEnough: true, :final RoundPoint point) => point,
        _ => null,
      };

  QuickStart _replanned(QuickStart form) {
    _shown = <String>{};
    return _planned(form);
  }

  QuickStart _planned(QuickStart form) {
    final RoundRoutePlanner? planner = ref
        .read(roundRoutePlannerProvider)
        .value;
    final RoundPoint? start = _here;
    final RoundRoute? route = planner == null || start == null
        ? null
        : planner(
            RouteWish(
              start: start,
              duration: form.duration,
              teamCount: form.teamCount,
              shown: Set<String>.of(_shown),
              refused: Set<String>.of(_refused),
            ),
          );
    _plannedFrom = planner == null ? null : start;
    return QuickStart(
      duration: form.duration,
      teamCount: form.teamCount,
      name: form.name,
      hasChosenStart: _chosenStart != null,
      route: route,
      isTooThin: _plannedFrom != null && route == null,
      sending: form.sending,
    );
  }
}
