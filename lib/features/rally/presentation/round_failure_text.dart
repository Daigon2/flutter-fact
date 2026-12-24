import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter/material.dart';

/// Was die App zu [failure] sagt, solange noch niemand spielt
/// (`nv1-rallye-faelle.md` 1.9).
String roundFailureText(
  BuildContext context,
  RallyFailure failure,
  AppStrings strings,
) => switch (failure) {
  RallyOffline() => strings.text('round.fail.offline'),
  RallySwitchedOff() => strings.text('rally.sync.off'),
  RallyUpdateRequired() => strings.text('round.fail.update'),
  AccountRequired() => strings.text('round.fail.account'),
  AlreadyInRound() => strings.text('round.fail.already'),
  PlanNotFound() || PlanConflict() => strings.text('rally.meet.fail.plan'),
  PlanHasErrors() => strings.text('rally.meet.fail.errors'),
  RoundLimit() => strings.text(
    'rally.meet.fail.limit',
    params: <String, String>{'n': '${PlanRules.maxAppointments}'},
  ),
  AppointmentPast() => strings.text('rally.meet.fail.past'),
  NotOnGuestList() => strings.text('rally.meet.fail.notListed'),
  TeamTaken() => strings.text('rally.meet.fail.taken'),
  LeadRequired() => strings.text('rally.lead.fail.notLead'),
  LeadNeedsAccount() => strings.text('rally.lead.fail.account'),
  LeadLimit() => strings.text('rally.lead.fail.leads'),
  EntryLimit() => strings.text('rally.lead.fail.entries'),
  TextNotAllowed() => strings.text('rally.lead.fail.text'),
  ResultIsFinal() || RoundOver() => strings.text('rally.lead.fail.final'),
  RoundNotFound() => strings.text('round.fail.notFound'),
  RoundFull(:final int most) => strings.text(
    'round.fail.full',
    params: <String, String>{'n': '$most'},
  ),
  RoundHalfOver() => strings.text('round.fail.halfOver'),
  RemovedFromRound() => strings.text('round.fail.removed'),
  StationsNotEligible() => strings.text('round.fail.noStations'),
  TooManyAttempts(:final DateTime until) => strings.text(
    'round.fail.tooMany',
    params: <String, String>{
      'time': MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(until.toLocal()),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
    },
  ),
  // Alles andere wäre ein Programmfehler oder ein Ausfall des Servers.
  _ => strings.text('round.fail.unavailable'),
};

/// Was am Namensfeld steht, `null`, wenn nichts zu beanstanden ist.
String? roundNameErrorText(
  AppStrings strings, {
  RoundNameProblem? problem,
  RallyFailure? failure,
}) => switch (problem) {
  RoundNameProblem.empty => strings.text('rally.quick.err.name'),
  RoundNameProblem.tooLong => strings.text(
    'round.name.tooLong',
    params: <String, String>{'n': '${RoundRules.maxNameLength}'},
  ),
  RoundNameProblem.noLetterOrDigit => strings.text('round.name.noLetter'),
  RoundNameProblem.hiddenCharacter => strings.text('round.name.hidden'),
  null =>
    failure is NameNotAllowed ? strings.text('round.name.notAllowed') : null,
};
