/// Was die Ortsfragen von außen brauchen (P130).
///
/// `place_questions` kennt weder `identity` noch `collection`; die Komposition
/// in `lib/app/place_questions/` setzt die Antworten ein.
library;

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/place_questions/domain/place_question_store.dart';
import 'package:fact_app/features/place_questions/domain/repositories/place_question_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Fassung der Einwilligung, deren Text in dieser App steht. Zu einer
/// anderen kann niemand zustimmen, denn er hätte sie nicht gelesen.
const int knownConsentVersion = 1;

/// Rechnet der Server noch, fragt die App nach dieser Zeit einmal selbst nach.
const Duration placeQuestionWait = Duration(seconds: 5);

/// Wer länger weg war, bekommt den Stand neu.
const Duration placeQuestionsStaleAfter = Duration(minutes: 5);

/// Der Weg zum Server. Der untätige Standard stellt keine einzige Anfrage.
final placeQuestionRepositoryProvider = Provider<PlaceQuestionRepository>(
  (ref) => unavailablePlaceQuestionRepository,
);

/// Das angemeldete Konto, `null` für einen Gast.
final placeQuestionAccountProvider = Provider<String?>((ref) => null);

/// Fragen und Antworten am Gerät.
final placeQuestionStoreProvider = Provider<PlaceQuestionStore>(
  (ref) => InMemoryPlaceQuestionStore(),
);

/// Ob die Geschichte in der Sammlung am Gerät steht. Der Server erfährt davon
/// erst beim Abgleich.
final placeQuestionCollectedHereProvider = Provider.family<bool, int>(
  (ref, int factId) => false,
);

/// Ob die Sammlung gerade abgeglichen wird.
final placeQuestionCollectionSyncingProvider = Provider<bool>((ref) => false);

/// Stößt den Abgleich der Sammlung noch einmal an.
final placeQuestionResyncProvider = Provider<void Function()>((ref) => () {});

/// Erzeugt die Kennungen.
final placeQuestionOperationIdProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Die Uhr des Geräts, für die Dauer im Hintergrund und das Ende einer
/// Wartezeit. Neue Fragen richten sich nie nach ihr.
final placeQuestionClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Zählt hoch, wenn jeder offene Stand neu laden soll.
final placeQuestionReloadsProvider =
    NotifierProvider<PlaceQuestionReloads, int>(PlaceQuestionReloads.new);

/// Siehe [placeQuestionReloadsProvider].
class PlaceQuestionReloads extends Notifier<int> {
  @override
  int build() => 0;

  /// Jeder offene Stand lädt im Hintergrund neu.
  void request() => state++;
}

/// Wessen Fragen zu welcher Geschichte. Das Konto gehört in den Schlüssel:
/// sonst sähe B nach einem Wechsel kurz, was A gefragt hat (E-100).
typedef PlaceQuestionKey = ({String? account, int factId});

/// Zu welcher Geschichte ein Gast gerade die Anmeldung geöffnet hat. Nur dessen
/// Entwurf geht ans Konto, wie bei den Kommentaren.
final placeQuestionSignInProvider = NotifierProvider<PlaceQuestionSignIn, int?>(
  PlaceQuestionSignIn.new,
);

/// Siehe [placeQuestionSignInProvider].
class PlaceQuestionSignIn extends Notifier<int?> {
  @override
  int? build() => null;

  /// Die Anmeldung geht von [factId] aus auf.
  void leaveFrom(int factId) => state = factId;

  /// Der Entwurf ist übergeben, oder die Person kam als Gast zurück.
  void done() => state = null;
}
