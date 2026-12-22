/// Entwurf, Einreichen und „Meine Geschichten“ (P66).
///
/// Konto, Stadt und Server kommen über die App-Komposition herein
/// (`bootstrap.dart`, `lib/app/creator/`), damit `creator` weder `identity`
/// noch `city` kennen muss (Regel 8 und 10).
library;

import 'dart:convert';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das angemeldete Konto, `null` für den Gast. `bootstrap.dart` setzt die
/// Sitzung ein.
final creatorAccountProvider = Provider<String?>((ref) => null);

/// Der Server. `bootstrap.dart` setzt den Supabase-Adapter ein.
final submissionRepositoryProvider = Provider<SubmissionRepository>(
  (ref) => unavailableSubmissionRepository,
);

/// Wo der Entwurf liegt. `bootstrap.dart` setzt den Gerätespeicher ein.
final creatorDraftStoreProvider = Provider<CreatorDraftStore>(
  (ref) => InMemoryCreatorDraftStore(),
);

/// Eine Stadt am Ort der Geschichte.
typedef CreatorPlace = ({String cityId, String name});

/// Die Stadt an einem Ort, `null` außerhalb jeder Stadt. `lib/app/creator/`
/// setzt sie aus `city` ein.
final creatorCityAtProvider =
    Provider<CreatorPlace? Function(double latitude, double longitude)>(
      (ref) =>
          (double latitude, double longitude) => null,
    );

/// Ob die Städteliste da ist. Ohne sie weiß die App nicht, ob an einem Ort
/// eine FACT-Stadt ist, und sagt dann auch nicht, dass dort keine sei (P99).
/// `lib/app/creator/` setzt sie aus `city` ein.
final creatorCitiesKnownProvider = Provider<bool>((ref) => true);

/// Der weite Blick, wenn die App weder den Standort noch eine Stadt kennt: die
/// bewohnte Welt, ohne eine Stadt zu raten.
const MapCameraView creatorWorldView = MapCameraView(
  center: MapPosition(latitude: 25, longitude: 10),
  zoom: 0.5,
  bearing: 0,
  pitch: 0,
);

/// Wo die Karte zum Wählen ohne eigenen Standort beginnt (P99): an der letzten
/// Ortung oder in der letzten Stadt, sonst weit. `lib/app/creator/` setzt den
/// Wert ein.
final creatorMapStartProvider = Provider<MapCameraView>(
  (ref) => creatorWorldView,
);

/// Neue Operationskennungen; Tests setzen eine feste Folge ein.
final creatorOperationIdProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Der Entwurf des angemeldeten Kontos.
final creatorDraftProvider = NotifierProvider<CreatorDraft, StoryDraft>(
  CreatorDraft.new,
);

/// Besitzer von [creatorDraftProvider].
///
/// Ein Kontowechsel liest den Entwurf des neuen Kontos; der Gast hat keinen.
/// Jede Änderung geht sofort an den Gerätespeicher, damit ein Wechsel des
/// Reiters oder ein Neustart nichts verliert (`screen-creator.jsx:8-9`).
class CreatorDraft extends Notifier<StoryDraft> {
  @override
  StoryDraft build() {
    final String? account = ref.watch(creatorAccountProvider);
    if (account == null) {
      return const StoryDraft();
    }
    final Map<String, Object?>? raw = ref
        .watch(creatorDraftStoreProvider)
        .read(account);
    return raw == null ? const StoryDraft() : StoryDraft.fromJson(raw);
  }

  /// Ändert den Entwurf über [change]. Für den Gast geschieht nichts.
  Future<void> edit(StoryDraft Function(StoryDraft draft) change) async {
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return;
    }
    final StoryDraft next = change(state);
    state = next;
    await _persist(account, next);
  }

  /// Setzt den Versuch von [account], solange es noch dessen Entwurf ist.
  Future<void> _attempt(String account, SubmissionAttempt? attempt) async {
    if (!ref.mounted || ref.read(creatorAccountProvider) != account) {
      return;
    }
    final StoryDraft next = attempt == null
        ? state.copyWith(clearAttempt: true)
        : state.copyWith(attempt: attempt);
    state = next;
    await _persist(account, next);
  }

  /// Nach dem Einreichen: der Entwurf ist weg.
  Future<void> _clear(String account) async {
    await ref.read(creatorDraftStoreProvider).write(account, null);
    if (ref.mounted && ref.read(creatorAccountProvider) == account) {
      state = const StoryDraft();
    }
  }

  Future<void> _persist(String account, StoryDraft draft) => ref
      .read(creatorDraftStoreProvider)
      .write(account, draft.isEmpty ? null : draft.toJson());
}

/// Wo das Einreichen steht.
enum CreatorSubmitStatus {
  /// Nichts unterwegs.
  idle,

  /// Unterwegs; ein zweiter Tipp schickt nichts.
  sending,

  /// Eingereicht.
  done,
}

/// Das Einreichen.
final creatorSubmitProvider =
    NotifierProvider<CreatorSubmitter, CreatorSubmitStatus>(
      CreatorSubmitter.new,
    );

/// Besitzer von [creatorSubmitProvider].
///
/// Erst `save_submission`, dann `transition_submission` mit `submit`. Beide
/// Kennungen hängen am Entwurf und überstehen einen Neustart: nach einem
/// Netzfehler schickt der nächste Tipp dieselben, und der Server antwortet aus
/// seinem Beleg, statt eine zweite Einreichung anzulegen. Die Quelle
/// schickte ohne Kennung, löschte den Entwurf vor der Antwort und meldete
/// Erfolg, auch wenn nichts ankam (E-175).
class CreatorSubmitter extends Notifier<CreatorSubmitStatus> {
  @override
  CreatorSubmitStatus build() {
    ref.watch(creatorAccountProvider);
    return CreatorSubmitStatus.idle;
  }

  /// Reicht den Entwurf ein: am gewählten Ort, sonst am eigenen Standort
  /// [ownPlace] (P99). Liefert `null` bei Erfolg und auch bei einem zweiten
  /// Tipp, während der erste unterwegs ist.
  Future<SubmissionFailureKind?> submit({
    required StoryPlace? ownPlace,
    required String languageCode,
  }) async {
    if (state == CreatorSubmitStatus.sending) {
      return null;
    }
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return SubmissionFailureKind.account;
    }
    final StoryDraft draft = ref.read(creatorDraftProvider);
    final StoryPlace? at = draft.placeOr(ownPlace);
    if (at == null) {
      return SubmissionFailureKind.invalid;
    }
    final StoryPlace(:double latitude, :double longitude) = at;
    // Außerhalb jeder Stadt fehlt `city_id`; eingereicht wird trotzdem, die
    // Redaktion entscheidet (Janek, 22.12.2026; D36).
    final CreatorPlace? place = ref.read(creatorCityAtProvider)(
      latitude,
      longitude,
    );
    if (draft.problemAt(
          languageCode: languageCode,
          latitude: latitude,
          longitude: longitude,
          cityId: place?.cityId,
        ) !=
        null) {
      return SubmissionFailureKind.invalid;
    }
    final CreatorDraft drafts = ref.read(creatorDraftProvider.notifier);
    final SubmissionRepository server = ref.read(submissionRepositoryProvider);
    SubmissionAttempt attempt = SubmissionAttempt.forPayload(
      jsonEncode(
        draft.payload(
          languageCode: languageCode,
          latitude: latitude,
          longitude: longitude,
          cityId: place?.cityId,
        ),
      ),
      previous: draft.attempt,
      newId: ref.read(creatorOperationIdProvider),
    );
    state = CreatorSubmitStatus.sending;
    try {
      await drafts._attempt(account, attempt);
      if (!attempt.isSaved) {
        final SubmissionReceipt saved = await server.save(
          account,
          submissionId: attempt.submissionId,
          expectedVersion: attempt.version ?? 0,
          payload: attempt.payload,
          operation: attempt.saveOperation,
        );
        attempt = attempt.saved(
          submissionId: saved.submissionId,
          version: saved.version,
        );
        await drafts._attempt(account, attempt);
      }
      await server.submit(
        account,
        submissionId: attempt.submissionId!,
        expectedVersion: attempt.version!,
        operation: attempt.submitOperation,
      );
      await drafts._clear(account);
      ref.invalidate(mySubmissionsProvider);
      if (ref.mounted) {
        state = CreatorSubmitStatus.done;
      }
      return null;
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.conflict) {
        // Der Stand auf dem Server passt nicht mehr: der nächste Tipp legt
        // eine neue Einreichung an, der Text bleibt.
        await drafts._attempt(account, null);
      }
      if (ref.mounted) {
        state = CreatorSubmitStatus.idle;
      }
      return failure.kind;
    }
  }

  /// Zurück auf Anfang, wenn der Creator wieder geöffnet wird.
  void reset() => state = CreatorSubmitStatus.idle;
}

/// „Meine Geschichten“: die eigenen Einreichungen, `null` für den Gast.
final mySubmissionsProvider = FutureProvider<List<MySubmission>?>((ref) async {
  final String? account = ref.watch(creatorAccountProvider);
  if (account == null) {
    return null;
  }
  return ref.watch(submissionRepositoryProvider).mine(account);
});
