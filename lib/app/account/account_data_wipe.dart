/// Abmelden löscht kontobezogene Daten am Gerät, P40.
///
/// Quelle: `Storage.clearUserScope` (`storage.jsx:96-110`), aufgerufen bei
/// jedem Abmelden (`app.jsx:969-978`, `:1010-1015`) und bei jedem
/// `SIGNED_OUT` des Servers (`app.jsx:567-568`). Zweck laut Quelle: „damit
/// der nächste Nutzer am selben Gerät nichts vom Vorgänger sieht“.
///
/// Hier in der App-Komposition, weil nur sie die Schlüssel mehrerer Features
/// kennen darf (Regel 9 und 10 der `dependency-rules.md`). Welche Schlüssel
/// kontobezogen sind und welche dem Gerät gehören, steht mit Fundstelle in
/// `docs/rebuild/p40-anmeldung-profil.md`, Abschnitt 2.
library;

import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_city_count_store.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_read_store.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/creator/data/key_value_creator_draft_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_zone_version_store.dart';
import 'package:fact_app/features/daily/data/key_value_trip_wishlist_store.dart';
import 'package:fact_app/features/editorial/data/key_value_photo_work_store.dart';
import 'package:fact_app/features/editorial/data/key_value_story_work_store.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/data/key_value_read_days_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/progression/data/key_value_kiosk_nudge_store.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/data/key_value_level_up_seen_store.dart';
import 'package:fact_app/features/progression/data/key_value_medal_seen_store.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/data/key_value_tour_choice_store.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Schlüssel, die zum Konto [userId] gehören: [serverCopyKeys] und
/// [deviceOnlyKeys]. Wer einen neuen anlegt, entscheidet, in welche der beiden
/// Listen er gehört.
///
/// * `fact_collected.<Konto>`: die Sammlung des Kontos (P09b). Die Wahrheit
///   liegt auf dem Server, der Abgleich holt sie beim nächsten Anmelden.
/// * `fact_saved.<Konto>`: die Merkliste des Kontos (P09c). Am Gerät liegt davon
///   nur, was der Server bestätigt hat.
/// * `fact_active_challenge.<Konto>`: die laufende Jagd des Kontos, PWA
///   `active_challenge`, je Konto getrennt (P21b).
///
/// **Nicht** hier, mit Absicht: die Gast-Listen `fact_collected` und
/// `fact_saved` und die Jagd des Gastes `fact_active_challenge` (gehören dem
/// Gast), Sprache, Audio, Kartenausrichtung, Standort-Erklärkarte,
/// Tutorial- und Neulingsmerkung und Schriftgröße (alle Gerät, wie
/// `storage.jsx:97-98` und `:143`). Ebenso `fact_seen_city_intros` (P43): die
/// Quelle nennt „gesehene Intros“ unter dem, was bleibt, und die Einladung
/// hängt an der Neulingsmerkung, die auch dem Gerät gehört.
/// `fact_has_launched` nimmt nur der Knopf
/// „Abmelden“ zurück (`SignOutNotifier`), nicht ein Abmelden durch den
/// Server, wie in der PWA.
List<String> accountScopedKeys(String userId) => <String>[
  ...serverCopyKeys(userId),
  ...deviceOnlyKeys(userId),
];

/// Was der Server auch hat und nach dem nächsten Anmelden wieder da ist.
List<String> serverCopyKeys(String userId) => <String>[
  KeyValueCollectedFactsStore.storageKeyFor(userId),
  KeyValueCollectedFactsStore.storageKeyFor(
    userId,
    baseKey: KeyValueCollectedFactsStore.savedStorageKey,
  ),
  // P64: die zuletzt bestätigte Fassung der Daily-Zone des Kontos.
  KeyValueDailyZoneVersionStore.storageKeyFor(userId),
  // P117: der letzte bekannte Stand, den die App ohne Netz zeigt.
  KeyValueLastStandingStore.progressKeyFor(userId),
  KeyValueLastStandingStore.medalsKeyFor(userId),
  KeyValueLastStandingStore.outfitKeyFor(userId),
  KeyValueLastUsernameStore.storageKeyFor(userId),
  KeyValueLastCityCountStore.storageKeyFor(userId),
];

/// Was es nur auf diesem Handy gibt. Beim Abmelden von Hand geht es verloren,
/// und die Rückfrage sagt es (E-634). Endet die Sitzung von außen, bleibt es
/// unter dem Schlüssel des Kontos liegen (E-690); ein anderes Konto und der
/// Gast lesen diese Schlüssel nie.
List<String> deviceOnlyKeys(String userId) => <String>[
  KeyValueActiveHuntStore.storageKeyFor(userId),
  // P60: die gelesenen Tage gehören wie `read_history` der PWA zum Konto
  // (`storage.jsx:100`).
  KeyValueReadDaysStore.storageKeyFor(userId),
  // P62: welche Medaillenstufen schon gemeldet sind, wie `seen_medals` in
  // `clearUserScope` (`storage.jsx:102`).
  KeyValueMedalSeenStore.storageKeyFor(userId),
  // P44b: das höchste gemeldete Level. Die PWA merkt `level_paid` je
  // Browser und nimmt es beim Abmelden nicht mit (E-179).
  KeyValueLevelUpSeenStore.storageKeyFor(userId),
  // P131e: ob der Hinweis auf den Kiosk schon da war.
  KeyValueKioskNudgeStore.storageKeyFor(userId),
  // P64: die Reiseliste des Kontos. Die PWA löscht `fact_trip_wishlist`
  // beim Abmelden nicht, der Nächste sah die Reiseziele des Vorgängers
  // (E-168). Die Liste des Gastes bleibt.
  KeyValueTripWishlistStore.storageKeyFor(userId),
  // P66: der Creator-Entwurf des Kontos. Die PWA nimmt
  // `fact_creator_draft` beim Abmelden nicht mit (E-174).
  KeyValueCreatorDraftStore.storageKeyFor(userId),
  // P123: wo zuletzt im Reisebuch gelesen wurde.
  KeyValueLastReadStore.storageKeyFor(userId),
  // P110: verworfene Einreichungen, die noch zurückzuziehen sind.
  KeyValueCreatorDraftStore.discardedKeyFor(userId),
  // P118: verworfene Entwürfe ohne Nummer, mit ihrem Text.
  KeyValueCreatorDraftStore.lostSavesKeyFor(userId),
  // P129: angefangene Kommentare des Kontos. Die des Gastes bleiben.
  KeyValueCommentDraftStore.storageKeyFor(userId),
  // P130: Fragen und Antworten des Kontos. Der Entwurf des Gastes bleibt.
  KeyValuePlaceQuestionStore.questionsKeyFor(userId),
  KeyValuePlaceQuestionStore.answersKeyFor(userId),
  // P125, E-434: Vorschlag oder Rundgang, darin steht ein Startpunkt.
  KeyValueActiveTourStore.storageKeyFor(userId),
  // P133: die letzte Wahl von Highlights und Themen. Die des Gastes bleibt.
  KeyValueTourChoiceStore.storageKeyFor(userId),
  // P126: was in der Rallye noch nicht gesendet ist.
  KeyValueRoundQueueStore.storageKeyFor(userId),
  // P126: angefangene und noch nicht gesendete Rallye-Pläne.
  KeyValuePlanDraftStore.storageKeyFor(userId),
  // P141: halbe Übersetzungen und angefangene Sätze der Redaktion.
  KeyValueStoryWorkStore.storageKeyFor(userId),
  // P127, F11: Urteile und halbe Beschreibungen zu Fotos.
  KeyValuePhotoWorkStore.storageKeyFor(userId),
];

/// Entfernt alle [accountScopedKeys] von [userId] aus [store].
///
/// Funde, die nicht in [confirmed] stehen, kennt der Server vielleicht noch
/// nicht. Sie bleiben unter dem Schlüssel des Kontos liegen und gehen beim
/// nächsten Anmelden hoch; ein anderes Konto liest diesen Schlüssel nie. Sonst
/// wären sie ohne Netz verloren, obwohl der Dialog das Gegenteil verspricht.
///
/// Nach dem Löschen des Kontos (P14) ist [keepUnconfirmed] `false`: dann bleibt
/// nichts liegen.
Future<void> wipeAccountData(
  KeyValueStore store,
  String userId, {
  required Set<int> confirmed,
  bool keepUnconfirmed = true,
}) => _remove(
  store,
  userId,
  accountScopedKeys(userId),
  confirmed: confirmed,
  keepUnconfirmed: keepUnconfirmed,
);

/// Entfernt nur [serverCopyKeys] von [userId], für ein Ende der Sitzung von
/// außen (P121, E-690). Unbestätigte Funde bleiben wie bei [wipeAccountData].
Future<void> wipeServerCopies(
  KeyValueStore store,
  String userId, {
  required Set<int> confirmed,
}) => _remove(
  store,
  userId,
  serverCopyKeys(userId),
  confirmed: confirmed,
  keepUnconfirmed: true,
);

Future<void> _remove(
  KeyValueStore store,
  String userId,
  List<String> keys, {
  required Set<int> confirmed,
  required bool keepUnconfirmed,
}) async {
  final KeyValueCollectedFactsStore collection = KeyValueCollectedFactsStore(
    store,
    account: userId,
  );
  final List<FactId> unconfirmed = <FactId>[
    for (final FactId id in collection.readCollectedFacts())
      if (keepUnconfirmed && !confirmed.contains(id.value)) id,
  ];
  for (final String key in keys) {
    await store.remove(key);
  }
  if (unconfirmed.isNotEmpty) {
    await collection.replaceCollectedFacts(unconfirmed);
  }
}

/// Löscht die Kontodaten eines Kontos, siehe [wipeAccountData].
typedef AccountDataWipe =
    Future<void> Function(
      String userId, {
      required Set<int> confirmed,
      bool keepUnconfirmed,
    });

/// Der Standard tut nichts; `bootstrap()` setzt [wipeAccountData] über dem
/// Gerätespeicher ein.
final accountDataWipeProvider = Provider<AccountDataWipe>(
  (ref) =>
      (_, {required Set<int> confirmed, bool keepUnconfirmed = true}) async {},
);

/// Räumt nach einem Ende der Sitzung von außen auf, siehe [wipeServerCopies].
typedef ServerCopiesWipe =
    Future<void> Function(String userId, {required Set<int> confirmed});

/// Der Standard tut nichts; `bootstrap()` setzt [wipeServerCopies] über dem
/// Gerätespeicher ein.
final serverCopiesWipeProvider = Provider<ServerCopiesWipe>(
  (ref) => (_, {required Set<int> confirmed}) async {},
);

/// Wacht über den Wechsel weg von einem Konto und räumt dann dessen Daten auf.
///
/// Ein Wechsel ist jede neue Sitzung, deren Kennung nicht mehr die alte ist.
/// Hat jemand selbst auf Abmelden getippt, geht alles. Hat der Server die
/// Sitzung beendet oder ein Link ein anderes Konto angemeldet, hat niemand
/// zugestimmt und keiner gefragt: dann bleibt liegen, was es nur auf diesem
/// Handy gibt ([deviceOnlyKeys]). Den Unterschied kennt
/// `signedInAccountStoreProvider`. Die App-Wurzel hält den Provider wach
/// (`lib/app/app.dart`).
///
/// Neben dem Speicher wird auch der Zustand im Speicher zurückgesetzt, der
/// sonst stehen bliebe: die laufende Jagd (`huntRunProvider`) und die
/// gelesene Jagd aus dem Speicher (`activeHuntProvider`). Münzen, Level und
/// Sammlung hängen schon am Kontoschlüssel der Sitzung und lesen von selbst
/// neu.
final accountDataWipeGuardProvider = Provider<void>((ref) {
  // Hält den Merker aktuell, an dem sich beides unterscheidet.
  ref.listen(endedSessionProvider, (_, _) {});
  if (ref.read(endedSessionProvider) case final String userId) {
    // Sie endete, bevor hier jemand zuhörte.
    reportDetached(
      _setAside(ref, userId),
      origin: 'app.account.wipe_on_sign_out',
    );
  }
  ref.listen<AuthSession>(authSessionProvider, (
    AuthSession? previous,
    AuthSession next,
  ) {
    final String? leaving = previous?.userId;
    if (leaving == null || leaving == next.userId) {
      return;
    }
    final bool isByHand = ref.read(signedInAccountStoreProvider).read() == null;
    reportDetached(
      isByHand ? _wipe(ref, leaving) : _setAside(ref, leaving),
      origin: 'app.account.wipe_on_sign_out',
    );
  });
});

/// Die Sitzung von [userId] hat von außen geendet.
///
/// Den Zustand im Speicher setzt hier nichts zurück: Jagd, Rundgang, Rallye
/// und Lese-Serie hängen am Kontoschlüssel und lesen von selbst neu.
Future<void> _setAside(Ref ref, String userId) async {
  if (ref.read(accountDeletionMarkerProvider).read() == userId) {
    // P14: das Konto wird gerade gelöscht, sein Besitzer weiß Bescheid.
    ref.read(endedSessionProvider.notifier).dismiss();
    return purgeAccountData(ref, userId);
  }
  await ref.read(serverCopiesWipeProvider)(
    userId,
    confirmed: ref.read(confirmedCollectionProvider)[userId] ?? const <int>{},
  );
}

Future<void> _wipe(Ref ref, String userId) async {
  if (ref.read(accountDeletionMarkerProvider).read() == userId) {
    // P14: das Löschen dieses Kontos ist unterwegs oder durch.
    return purgeAccountData(ref, userId);
  }
  await ref.read(huntRunProvider.notifier).forgetAccount(userId);
  await _forgetTour(ref, userId);
  await _forgetRallyWork(ref, userId);
  await ref.read(accountDataWipeProvider)(
    userId,
    confirmed: ref.read(confirmedCollectionProvider)[userId] ?? const <int>{},
  );
  ref
    ..invalidate(activeHuntProvider)
    ..invalidate(readDaysProvider);
  // P127: der Entwurf ist weg, sein Foto geht mit. Zuletzt, denn hakt der
  // Ordner, darf davon nichts anderes liegen bleiben. Den Rest räumt dann der
  // nächste Start (`creatorPhotoStartProvider`).
  await ref.read(photoFilesProvider).deleteAll(userId);
}

/// Nimmt den Rundgang von [userId] aus dem Zustand und wartet noch laufende
/// Schreibaufträge ab, die sonst nach dem Löschen ankämen.
///
/// Hat in dieser Sitzung niemand den Rundgang geöffnet, etwa bei
/// ausgeschaltetem Schalter, gibt es beides nicht. Dann reicht das Löschen des
/// Schlüssels, und das Abmelden lädt nicht extra die Fakten.
Future<void> _forgetTour(Ref ref, String userId) async {
  if (ref.exists(activeTourProvider)) {
    await ref.read(activeTourProvider.notifier).forgetAccount(userId);
  }
}

/// Dasselbe für die wartenden Aktionen der Rallye und ihre Entwürfe.
Future<void> _forgetRallyWork(Ref ref, String userId) async {
  if (ref.exists(roundActionsProvider)) {
    await ref.read(roundActionsProvider.notifier).forgetAccount(userId);
  }
  if (ref.exists(planDraftsProvider)) {
    await ref.read(planDraftsProvider.notifier).forgetAccount(userId);
  }
}

/// Entfernt alles, was am Gerät zu einem gelöschten Konto gehört, auch
/// unbestätigte Funde, und danach die Merkung (P14). Zweimal aufrufen schadet
/// nicht. Die Daten des Gastes und anderer Konten bleiben.
Future<void> purgeAccountData(Ref ref, String userId) async {
  await ref.read(huntRunProvider.notifier).forgetAccount(userId);
  await _forgetTour(ref, userId);
  await _forgetRallyWork(ref, userId);
  await ref.read(accountDataWipeProvider)(
    userId,
    confirmed: const <int>{},
    keepUnconfirmed: false,
  );
  ref
    ..invalidate(activeHuntProvider)
    ..invalidate(readDaysProvider);
  // Vor der Merkung: scheitert es, versucht der nächste Start es noch einmal.
  await ref.read(photoFilesProvider).deleteAll(userId);
  await ref.read(accountDeletionMarkerProvider).clear();
}
