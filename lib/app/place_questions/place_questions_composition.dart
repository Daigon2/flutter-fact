/// Ortsfragen in Akte, Reisebuch und Einstellungen (P130).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`:
/// `place_questions` kennt weder Konto noch Sammlung. Alles hier hängt am
/// Schalter [NewFeature.aiGuide]; ist er aus, entsteht kein Widget und geht
/// keine Anfrage hinaus.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_consent.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_switch.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_section.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Ob Ortsfragen in diesem Bau an sind.
final placeQuestionsAreOnProvider = Provider<bool>(
  (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.aiGuide),
);

/// Was `place_questions` von den anderen Features braucht. Der Weg zum Server
/// kommt mit P130e dazu; bis dahin zeigt die App auch mit Schalter nichts.
List<Override> placeQuestionsOverrides(KeyValueStore preferences) => <Override>[
  placeQuestionAccountProvider.overrideWith(
    (ref) => ref.watch(authSessionProvider).userId,
  ),
  placeQuestionStoreProvider.overrideWithValue(
    KeyValuePlaceQuestionStore(preferences),
  ),
  placeQuestionCollectedHereProvider.overrideWith(
    (ref, int factId) =>
        ref.watch(collectedFactsProvider).contains(FactId(factId)),
  ),
  placeQuestionCollectionSyncingProvider.overrideWith(
    (ref) => ref.watch(collectionSyncProvider).isLoading,
  ),
  placeQuestionResyncProvider.overrideWith(
    (ref) =>
        () => ref.invalidate(collectionSyncProvider),
  ),
];

/// Die Ortsfragen zu einer Geschichte. Der Aufrufer prüft vorher
/// [placeQuestionsAreOnProvider] in seinem eigenen Bau.
Widget placeQuestionsOf({
  required int factId,
  required Color accent,
  required VoidCallback onSignIn,
  required VoidCallback onOpenKiosk,
}) => PlaceQuestionSection(
  // Beim Umblättern ist es ein anderes Feld. Nicht die nackte Nummer: die
  // trägt in der Akte schon ein anderer Slot.
  key: ValueKey<String>('place-questions-$factId'),
  factId: factId,
  accent: accent,
  onSignIn: onSignIn,
  onOpenKiosk: onOpenKiosk,
);

/// Der Schalter der Einwilligung für die Einstellungen. `null` ohne Schalter,
/// für einen Gast, und solange der Server keine Ortsfragen kennt.
Widget? placeConsentSwitchOf(WidgetRef ref) {
  final String? account = ref.watch(placeQuestionAccountProvider);
  if (account == null || !ref.watch(placeQuestionsAreOnProvider)) {
    return null;
  }
  final PlaceQuestionConsent consent = ref.watch(
    placeQuestionConsentProvider(account),
  );
  // Ein erteiltes Ja bleibt widerrufbar, auch wenn es gerade nichts zu fragen
  // gibt.
  final bool isShown = consent.status == null
      ? consent.failure != null &&
            consent.failure != PlaceQuestionFailureKind.notAvailableYet
      : consent.status!.isAvailable || consent.isGiven;
  return isShown ? const PlaceConsentSwitch() : null;
}
