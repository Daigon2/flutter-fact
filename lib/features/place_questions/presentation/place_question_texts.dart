import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:flutter/material.dart';

/// Warum eine Frage nicht ging.
///
/// Bei einer offenen Frage ([isOpen]) steht nie „nicht gezählt“: das weiß die
/// App dann nicht.
String placeQuestionFailureText(
  BuildContext context,
  AppStrings strings,
  PlaceQuestionFailureKind? kind, {
  required DateTime now,
  DateTime? resumesAt,
  bool isOpen = false,
}) => switch (kind) {
  PlaceQuestionFailureKind.offline => strings.text('placeQuestions.offline'),
  PlaceQuestionFailureKind.paused => strings.text('placeQuestions.paused'),
  PlaceQuestionFailureKind.stillRunning => strings.text('placeQuestions.wait'),
  PlaceQuestionFailureKind.signInRequired => strings.text(
    'placeQuestions.signedOut',
  ),
  PlaceQuestionFailureKind.limitReached when resumesAt == null => strings.text(
    'placeQuestions.limitLater',
  ),
  PlaceQuestionFailureKind.limitReached => strings.text(
    'placeQuestions.limit',
    params: <String, String>{
      'time': _momentText(context, strings, resumesAt!, now),
    },
  ),
  _ when isOpen => strings.text('placeQuestions.lost'),
  PlaceQuestionFailureKind.notCollected => strings.text(
    'placeQuestions.collectFirst',
  ),
  PlaceQuestionFailureKind.noSheet => strings.text('placeQuestions.revised'),
  PlaceQuestionFailureKind.alreadyAnswered => strings.text(
    'placeQuestions.alreadyAnswered',
  ),
  _ => strings.text('wallet.askFailed'),
};

/// „heute um 14:30“ oder „morgen um 8:05“.
String _momentText(
  BuildContext context,
  AppStrings strings,
  DateTime at,
  DateTime now,
) {
  // Aufgerundet: „ab 14:30“ darf nicht um 14:30:05 noch gesperrt sein.
  final DateTime shown = at.toLocal().add(const Duration(seconds: 59));
  final String time = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(shown),
    alwaysUse24HourFormat:
        MediaQuery.alwaysUse24HourFormatOf(context) ||
        strings.language.code == 'de',
  );
  return strings.text(
    DateUtils.isSameDay(shown, now.toLocal())
        ? 'placeQuestions.today'
        : 'placeQuestions.tomorrow',
    params: <String, String>{'time': time},
  );
}

/// „5 Fragen übrig, neue ab Montag“. Der Tag kommt vom Server, nie aus der Uhr
/// des Geräts. `null` ohne Tag.
///
/// [PlaceQuestionStatus.renewsAt] ist immer Mitternacht in Berlin, also 22 oder
/// 23 Uhr UTC. Zwei Stunden später ist dort in beiden Fällen der neue Tag. In
/// der Zeit des Geräts stünde in London „Sonntag“ (E-545).
String? placeQuestionStockText(AppStrings strings, PlaceQuestionStatus status) {
  final DateTime? renewsAt = status.renewsAt;
  if (renewsAt == null) {
    return null;
  }
  final Map<String, String> params = <String, String>{
    'day': strings.text(
      'placeQuestions.day.${renewsAt.toUtc().add(const Duration(hours: 2)).weekday}',
    ),
  };
  return status.questionsLeft == 0
      ? strings.text('placeQuestions.none', params: params)
      : strings.plural(
          'placeQuestions.left',
          status.questionsLeft,
          params: params,
        );
}
