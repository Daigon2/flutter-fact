import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:flutter/material.dart';

/// Der Satz zu [kind] am Feld.
///
/// [now] ist die Uhr des Servers: nur damit stimmt „morgen“, wenn die des
/// Geräts falsch geht.
String commentFailureText(
  BuildContext context,
  AppStrings strings,
  CommentFailureKind kind, {
  DateTime? until,
  DateTime? now,
}) => switch (kind) {
  CommentFailureKind.dayLimit =>
    until == null || now == null
        ? strings.text('comments.failure.dayLimitLater')
        : strings.text(
            'comments.failure.dayLimit',
            params: <String, String>{
              'time': _momentText(context, strings, until, now),
            },
          ),
  CommentFailureKind.paused =>
    until == null
        ? strings.text('comments.failure.pausedLater')
        : strings.text(
            'comments.failure.paused',
            params: <String, String>{'date': commentDateText(context, until)},
          ),
  CommentFailureKind.notCollected ||
  CommentFailureKind.usernameRequired ||
  CommentFailureKind.factArchived ||
  CommentFailureKind.link ||
  CommentFailureKind.repeated ||
  CommentFailureKind.factLimit ||
  CommentFailureKind.offline ||
  CommentFailureKind.unclear ||
  CommentFailureKind.accountRequired ||
  CommentFailureKind.factUnavailable ||
  CommentFailureKind.disabled ||
  CommentFailureKind.badLength => strings.text('comments.failure.${kind.name}'),
  _ => strings.text('comments.failure.unexpected'),
};

/// „heute um 14:30“ oder „morgen um 8:05“, in der Zeit des Geräts.
String _momentText(
  BuildContext context,
  AppStrings strings,
  DateTime until,
  DateTime now,
) {
  // Aufgerundet: „ab 14:30“ darf nicht um 14:30:05 noch gesperrt sein.
  final DateTime shown = until.toLocal().add(const Duration(seconds: 59));
  final DateTime today = now.toLocal();
  final String time = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(shown),
    alwaysUse24HourFormat:
        MediaQuery.alwaysUse24HourFormatOf(context) ||
        strings.language.code == 'de',
  );
  return strings.text(
    DateUtils.isSameDay(shown, today) ? 'comments.today' : 'comments.tomorrow',
    params: <String, String>{'time': time},
  );
}

/// Ein Datum in der Schreibweise der App-Sprache.
String commentDateText(BuildContext context, DateTime moment) =>
    MaterialLocalizations.of(context).formatShortDate(moment.toLocal());

/// „vor 2 Stunden“, gerechnet mit der Uhr des Servers. Nach 30 Tagen das Datum.
String commentAgoText(
  BuildContext context,
  AppStrings strings,
  DateTime shownAt,
  DateTime serverTime,
) {
  final Duration age = serverTime.difference(shownAt);
  if (age.inMinutes < 1) {
    return strings.text('fact.now');
  }
  if (age.inHours < 1) {
    return strings.plural('comments.minutesAgo', age.inMinutes);
  }
  if (age.inDays < 1) {
    return strings.plural('comments.hoursAgo', age.inHours);
  }
  if (age.inDays <= 30) {
    return strings.plural('comments.daysAgo', age.inDays);
  }
  return commentDateText(context, shownAt);
}

/// „Nicht veröffentlicht: Werbung“. Einen Grund, den diese App nicht kennt,
/// lässt sie weg. `null` bei einem sichtbaren.
String? commentStateText(
  AppStrings strings,
  CommentState state,
  CommentReason? reason,
) {
  final String key = switch (state) {
    CommentState.pending => 'comments.pending',
    CommentState.rejected => 'comments.rejected',
    CommentState.removed => 'comments.removed',
    CommentState.visible || CommentState.deleted => '',
  };
  if (key.isEmpty) {
    return null;
  }
  return state == CommentState.pending || reason == null
      ? strings.text(key)
      : strings.text(
          state == CommentState.rejected
              ? 'comments.rejectedBecause'
              : 'comments.removedBecause',
          params: <String, String>{
            'reason': commentReasonText(strings, reason),
          },
        );
}

/// Der Grund als Text.
String commentReasonText(AppStrings strings, CommentReason reason) =>
    strings.text('comments.reason.${reason.wireName}');

/// „auf Deutsch“ für den Vorleser, `null` bei einer Sprache ohne Text.
String? commentLanguageText(AppStrings strings, String languageCode) =>
    switch (languageCode) {
      'de' => strings.text('comments.language.de'),
      'en' => strings.text('comments.language.en'),
      _ => null,
    };
