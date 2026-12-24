/// Aus einem Plan eine Verabredung machen, Frage für Frage (R16, J240).
library;

import 'dart:async';

import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/name_folding.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle eigenen Pläne, auch unfertige, der jüngste zuerst. Ohne Konto: keine.
final FutureProvider<List<SavedPlan>> allPlansProvider =
    FutureProvider<List<SavedPlan>>((Ref ref) async {
      try {
        return await ref.watch(rallyPlansProvider).list();
      } on AccountRequired {
        return const <SavedPlan>[];
      }
    }, retry: (_, _) => null);

/// Die eigenen Pläne, aus denen sich eine Runde machen lässt.
final FutureProvider<List<SavedPlan>> playablePlansProvider =
    FutureProvider<List<SavedPlan>>(
      (Ref ref) async => <SavedPlan>[
        for (final SavedPlan saved in await ref.watch(allPlansProvider.future))
          if (RallyPlanCheck(saved.plan, saved.factOf).isPlayable) saved,
      ],
      retry: (_, _) => null,
    );

/// Was an einem neuen Namen für die Gästeliste nicht geht.
enum GuestProblem {
  /// Nichts, was man lesen könnte.
  unreadable,

  /// Zu lang.
  tooLong,

  /// Steht schon da.
  twice,

  /// Die Liste ist voll.
  full,
}

/// Was an [name] nicht geht, wenn schon [guests] auf der Liste stehen.
GuestProblem? guestProblemOf(String name, List<String> guests) =>
    switch (RoundName.problemOf(name)) {
      RoundNameProblem.tooLong => GuestProblem.tooLong,
      RoundNameProblem() => GuestProblem.unreadable,
      null when guests.map(foldedName).contains(foldedName(name)) =>
        GuestProblem.twice,
      null when guests.length >= PlanRules.maxGuests => GuestProblem.full,
      null => null,
    };

/// Zerlegt, was jemand eintippt oder aus einem Chat einfügt: ein Name je Zeile
/// oder mit Komma getrennt.
List<String> guestNamesIn(String text) => <String>[
  for (final String part in text.split(RegExp(r'[,;\n]')))
    if (RoundName.clean(part) case final String name when name.isNotEmpty) name,
];

/// Die Antworten bisher.
final class RoundPlanning {
  /// Erzeugt sie.
  const RoundPlanning({
    this.plan,
    this.naming = RoundNaming.teams,
    this.appointment,
    this.guests = const <String>[],
    this.pickedTeams,
    this.title = '',
    this.name = '',
    this.phase = SendingPhase.idle,
    this.failure,
  });

  /// Der Plan.
  final SavedPlan? plan;

  /// Wer ein Handy braucht.
  final RoundNaming naming;

  /// Wann.
  final RoundAppointment? appointment;

  /// Wer kommt, freiwillig.
  final List<String> guests;

  /// Die Zahl der Teams, wenn die Person sie selbst gewählt hat.
  final int? pickedTeams;

  /// Der Name der Rallye.
  final String title;

  /// Der Name der Spielleitung.
  final String name;

  /// Wie weit das Anlegen ist.
  final SendingPhase phase;

  /// Warum es nicht ging.
  final RallyFailure? failure;

  /// Die Zahl der Teams: selbst gewählt, sonst passend zur Liste, sonst aus dem
  /// Plan.
  int get teamCount =>
      pickedTeams ??
      (guests.isEmpty
          ? plan?.plan.settings.teamCount ?? PlanRules.defaultTeams
          : teamsFor(guests.length));

  /// Stehen beide Namen so da, dass der Server sie lesen kann?
  bool get isReady =>
      plan != null &&
      RoundName.problemOf(title, maxLength: PlanRules.maxTitle) == null &&
      RoundName.problemOf(name) == null;

  RoundPlanning _with({
    SavedPlan? plan,
    RoundNaming? naming,
    RoundAppointment? Function()? appointment,
    List<String>? guests,
    int? pickedTeams,
    String? title,
    String? name,
    SendingPhase? phase,
    RallyFailure? failure,
  }) => RoundPlanning(
    plan: plan ?? this.plan,
    naming: naming ?? this.naming,
    appointment: appointment == null ? this.appointment : appointment(),
    guests: guests ?? this.guests,
    pickedTeams: pickedTeams ?? this.pickedTeams,
    title: title ?? this.title,
    name: name ?? this.name,
    phase: phase ?? this.phase,
    failure: failure,
  );
}

/// Die Antworten beim Anlegen. Sie sind weg, sobald die Seite zugeht.
final NotifierProvider<RoundPlanningNotifier, RoundPlanning>
roundPlanningProvider =
    NotifierProvider.autoDispose<RoundPlanningNotifier, RoundPlanning>(
      RoundPlanningNotifier.new,
    );

/// Führt [roundPlanningProvider].
class RoundPlanningNotifier extends Notifier<RoundPlanning> {
  late RoundSending _sending;

  @override
  RoundPlanning build() {
    _sending = RoundSending(
      () => state = state._with(phase: _sending.phase, failure: state.failure),
    );
    ref.onDispose(_sending.dispose);
    return const RoundPlanning();
  }

  /// Aus welchem Plan. Sein Titel ist der Vorschlag für die Runde. Was der
  /// Planer schon gefragt hat, gilt gleich mit (R14).
  void choosePlan(SavedPlan plan) {
    final PlanSettings settings = plan.plan.settings;
    state = settings.people == null
        ? state._with(plan: plan, title: plan.plan.title)
        : state._with(
            plan: plan,
            title: plan.plan.title,
            naming: settings.naming,
            appointment: () => settings.appointment,
            pickedTeams: settings.teamCount,
          );
  }

  /// Wer ein Handy braucht.
  void chooseNaming(RoundNaming naming) => state = state._with(naming: naming);

  /// Wann, `null` heißt: steht noch nicht fest.
  void chooseAppointment(RoundAppointment? appointment) =>
      state = state._with(appointment: () => appointment);

  /// Wer kommt.
  void setGuests(List<String> guests) =>
      state = state._with(guests: List<String>.unmodifiable(guests));

  /// Wie viele Teams.
  void chooseTeams(int count) => state = state._with(pickedTeams: count);

  /// Wie die Rallye heißt.
  void retitle(String title) => state = state._with(title: title);

  /// Wie die Spielleitung heißt.
  void rename(String name) => state = state._with(name: name);

  /// Legt die Runde an. `null`, wenn es nicht ging.
  Future<RoundSnapshot?> create() async {
    final SavedPlan? plan = state.plan;
    if (plan == null || !state.isReady) {
      return null;
    }
    final RallyRounds rounds = ref.read(rallyRoundsProvider);
    final PlannedRoundRequest request = PlannedRoundRequest(
      plan: plan.id,
      planVersion: plan.version,
      settings: RoundSettings(
        title: RoundName.clean(state.title),
        teamCount: state.teamCount,
        appointment: state.appointment,
        limit: plan.plan.settings.limit,
        naming: state.naming,
      ),
      guests: state.guests,
      name: RoundName.clean(state.name),
    );
    state = state._with();
    try {
      final RoundSnapshot? opened = await _sending.run((
        request.plan,
        request.planVersion,
        request.settings,
        request.guests.join('\n'),
        request.name,
      ), (String operationId) => rounds.openPlanned(request, operationId));
      if (opened == null || !ref.mounted) {
        return null;
      }
      ref.read(openAppointmentProvider.notifier).enter(opened);
      return opened;
    } on RallyFailure catch (failure) {
      if (ref.mounted) {
        state = state._with(failure: failure);
        if (failure is PlanConflict || failure is PlanNotFound) {
          // Ein anderes Gerät hat den Plan geändert.
          ref.invalidate(allPlansProvider);
        }
      }
      return null;
    }
  }
}
