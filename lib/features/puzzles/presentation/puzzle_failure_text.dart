import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';

/// Warum eine Antwort nicht ausgewertet wurde. [button] ist die Aufschrift des
/// Knopfs, der sie noch einmal schickt, [openRoute] der Weg, der bei einer
/// Bildstelle offen ist.
String puzzleFailureText(
  PuzzleFailure failure,
  AppStrings strings, {
  String? button,
  SpotRoute? openRoute,
}) => strings.text(
  switch (failure) {
    PuzzleSignInRequired() => 'puzzle.signInHint',
    PuzzleNotAvailable() => 'puzzle.gone',
    PuzzleOutdated() => 'puzzle.outdated',
    PuzzleAnswerUnreadable() => 'puzzle.unreadable',
    PuzzleAttemptsExhausted() => 'puzzle.lockedUnknown',
    PuzzleOtherRouteChosen() =>
      openRoute == SpotRoute.list
          ? 'puzzle.spot.useListAgain'
          : 'puzzle.spot.usePictureAgain',
    PuzzleHintPriceChanged() ||
    PuzzleHintTooExpensive() ||
    PuzzleUnavailable() => 'puzzle.noReply',
  },
  params: <String, String>{'button': button ?? strings.text('puzzle.answer')},
);

/// Warum ein Tipp nicht aufgedeckt wurde.
String puzzleHintFailureText(PuzzleFailure failure, AppStrings strings) =>
    switch (failure) {
      PuzzleHintPriceChanged() => strings.text('puzzle.hint.priceChanged'),
      PuzzleHintTooExpensive() => strings.text('puzzle.hint.tooExpensive'),
      PuzzleUnavailable() => strings.text('collect.reject.offline'),
      _ => puzzleFailureText(failure, strings),
    };

/// Ab wann wieder geantwortet werden darf, in der Zeit des Geräts.
String puzzleLockText(
  DateTime? lockedUntilUtc,
  AppStrings strings, {
  required DateTime now,
}) {
  if (lockedUntilUtc == null) {
    return strings.text('puzzle.lockedUnknown');
  }
  final DateTime until = lockedUntilUtc.toLocal();
  final DateTime today = now.toLocal();
  // Aufgerundet: „ab 14:30“ darf nicht um 14:30:05 noch gesperrt sein.
  final DateTime shown = until.second == 0 && until.millisecond == 0
      ? until
      : until.add(const Duration(minutes: 1));
  final String time =
      '${shown.hour}:${shown.minute.toString().padLeft(2, '0')}';
  final bool isToday =
      shown.year == today.year &&
      shown.month == today.month &&
      shown.day == today.day;
  return strings.text(
    isToday ? 'puzzle.lockedToday' : 'puzzle.lockedTomorrow',
    params: <String, String>{'time': time},
  );
}
