/// Der Satz, wenn etwas nicht geladen oder gespeichert wurde, mit der richtigen
/// Ursache dahinter (P121, E-681).
///
/// „Hast du gerade Netz?“ stand auch da, wenn das Netz ging und der Server
/// Fehler lieferte. Wer das liest, sucht am eigenen Handy. Deshalb fragt die App
/// einmal, ob der Server zu erreichen ist, sobald so ein Satz zu sehen ist.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle Texte, die [failedTextProvider] ergänzt. Sie selbst nennen keine
/// Ursache.
const Set<String> failedTextKeys = <String>{
  'daily.loadFailed',
  'daily.sendFailed',
  'editorial.loadFailed',
  'fact.loadFailed',
  'kiosk.equipFailed',
  'kiosk.loadFailed',
  'library.loadFailed',
  'map.cities.failed',
  'map.stories.failed',
  'medal.loadFailed',
  'puzzle.loadFailed',
  'ranking.failed',
  'showcase.saveFailed',
  'standing.unknown',
  'walk.loadFailed',
  'wallet.myStoriesFailed',
};

/// `null` heißt: noch keine Antwort.
final _serverAnswersProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(loadRecoveryProbeProvider)(),
);

/// Der Text zu einem Schlüssel aus [failedTextKeys]: erst was nicht ging, dann
/// woran es liegt. Bis das klar ist, steht nur der erste Satz da.
final failedTextProvider = Provider.autoDispose.family<String, String>((
  ref,
  String key,
) {
  assert(failedTextKeys.contains(key), '$key fehlt in failedTextKeys');
  final AppStrings strings = ref.watch(appStringsProvider);
  final String what = strings.text(key);
  return switch (ref.watch(_serverAnswersProvider).value) {
    null => what,
    true => '$what ${strings.text('failed.ourSide')}',
    false => '$what ${strings.text('failed.offline')}',
  };
});
