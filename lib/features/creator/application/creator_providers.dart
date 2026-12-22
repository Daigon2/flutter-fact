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

/// Die Stadt am Ort des Entwurfs, `null` ohne Ort oder außerhalb jeder Stadt.
final creatorCityOfDraftProvider = Provider<CreatorPlace?>((ref) {
  final StoryPlace? place = ref.watch(
    creatorDraftProvider.select((StoryDraft draft) => draft.place),
  );
  return place == null
      ? null
      : ref.watch(creatorCityAtProvider)(place.latitude, place.longitude);
});

/// Wo das Einreichen steht.
enum CreatorSubmitStatus {
  /// Nichts unterwegs.
  idle,

  /// Unterwegs; ein zweiter Tipp schickt nichts.
  sending,

  /// Eingereicht.
  done,

  /// Eingereicht ist eine frühere Fassung. Die Antwort darauf war verloren
  /// gegangen, und inzwischen wurde etwas geändert.
  doneEarlier;

  /// Ob eine Geschichte bei der Redaktion liegt.
  bool get isDone => this == done || this == doneEarlier;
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
/// seinem Beleg, statt eine zweite Einreichung anzulegen. Hat jemand
/// dazwischen etwas geändert, klärt der nächste Tipp zuerst den alten Befehl:
/// eine eingereichte Geschichte lässt sich nicht mehr ändern, und eine neue
/// daneben wäre doppelt. Die Quelle
/// schickte ohne Kennung, löschte den Entwurf vor der Antwort und meldete
/// Erfolg, auch wenn nichts ankam (E-175).
class CreatorSubmitter extends Notifier<CreatorSubmitStatus> {
  @override
  CreatorSubmitStatus build() {
    ref.watch(creatorAccountProvider);
    return CreatorSubmitStatus.idle;
  }

  /// Reicht den Entwurf ein. Liefert `null` bei Erfolg und auch bei einem
  /// zweiten Tipp, während der erste unterwegs ist.
  Future<SubmissionFailureKind?> submit({required String languageCode}) async {
    if (state == CreatorSubmitStatus.sending) {
      return null;
    }
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return SubmissionFailureKind.account;
    }
    final StoryDraft draft = ref.read(creatorDraftProvider);
    // Außerhalb jeder Stadt fehlt `city_id`; eingereicht wird trotzdem, die
    // Redaktion entscheidet (Janek, 22.12.2026; D36).
    final String? cityId = ref.read(creatorCityOfDraftProvider)?.cityId;
    if (draft.problemIn(languageCode: languageCode, cityId: cityId) != null) {
      return SubmissionFailureKind.invalid;
    }
    final CreatorDraft drafts = ref.read(creatorDraftProvider.notifier);
    final SubmissionRepository server = ref.read(submissionRepositoryProvider);
    final String payload = jsonEncode(
      draft.payload(languageCode: languageCode, cityId: cityId),
    );
    SubmissionAttempt? attempt = draft.attempt;

    Future<void> save() async {
      final SubmissionAttempt now = attempt!;
      await drafts._attempt(account, now);
      final SubmissionReceipt saved = await server.save(
        account,
        submissionId: now.submissionId,
        expectedVersion: now.version ?? 0,
        payload: now.payload,
        operation: now.saveOperation,
      );
      attempt = now.saved(
        submissionId: saved.submissionId,
        version: saved.version,
      );
      await drafts._attempt(account, attempt);
    }

    state = CreatorSubmitStatus.sending;
    try {
      if (attempt != null && attempt!.payload != payload && !attempt!.isSaved) {
        // Auch hier kann nur die Antwort fehlen. Ohne diesen Schritt bliebe ein
        // verwaister Entwurf in „Meine Geschichten“ stehen.
        await save();
      }
      if (attempt == null || !attempt!.isSubmitOpen) {
        attempt = SubmissionAttempt.forPayload(
          payload,
          previous: attempt,
          newId: ref.read(creatorOperationIdProvider),
        );
        if (!attempt!.isSaved) {
          await save();
        }
        // Vor dem Senden: auch wer die App jetzt beendet, fragt später nach.
        attempt = attempt!.submitting(isOpen: true);
        await drafts._attempt(account, attempt);
      }
      final SubmissionAttempt sent = attempt!;
      await server.submit(
        account,
        submissionId: sent.submissionId!,
        expectedVersion: sent.version!,
        operation: sent.submitOperation,
      );
      // Erst melden, dann leeren: mit leerem Entwurf stünde die Seite sonst
      // kurz wieder beim Ort und fragte nach dem Standort.
      if (ref.mounted) {
        state = sent.payload == payload
            ? CreatorSubmitStatus.done
            : CreatorSubmitStatus.doneEarlier;
      }
      await drafts._clear(account);
      if (ref.mounted) {
        ref.invalidate(mySubmissionsProvider);
      }
      return null;
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.conflict) {
        // Der Stand auf dem Server passt nicht mehr: der nächste Tipp legt
        // eine neue Einreichung an, der Text bleibt.
        await drafts._attempt(account, null);
      } else if (failure.kind == SubmissionFailureKind.invalid) {
        // Abgelehnt, also sicher nicht eingereicht: Änderungen gehen wieder.
        // Schon beim Speichern abgelehnt heißt, der Server hat nichts; der
        // nächste Tipp darf den abgelehnten Text nicht wiederholen.
        final SubmissionAttempt? rejected = attempt;
        await drafts._attempt(
          account,
          rejected == null || !rejected.isSaved
              ? null
              : rejected.submitting(isOpen: false),
        );
      }
      if (ref.mounted) {
        state = CreatorSubmitStatus.idle;
      }
      return failure.kind;
    }
  }
}

/// „Meine Geschichten“: die eigenen Einreichungen, `null` für den Gast.
final mySubmissionsProvider = FutureProvider<List<MySubmission>?>((ref) async {
  final String? account = ref.watch(creatorAccountProvider);
  if (account == null) {
    return null;
  }
  return ref.watch(submissionRepositoryProvider).mine(account);
});

/// Ob das Reisebuch zu „Meine Geschichten“ springen soll. Der Abschnitt steht
/// weit unten; wer nach dem Abschicken dorthin will, soll ihn nicht suchen.
final creatorStoriesRequestProvider =
    NotifierProvider<CreatorStoriesRequest, bool>(CreatorStoriesRequest.new);

/// Besitzer von [creatorStoriesRequestProvider]. Ein Zustand und kein Ereignis:
/// das Reisebuch ist vielleicht noch gar nicht aufgebaut.
class CreatorStoriesRequest extends Notifier<bool> {
  @override
  bool build() => false;

  /// Die letzte Seite des Creators bittet darum.
  void request() => state = true;

  /// Der Abschnitt ist zu sehen.
  void done() => state = false;
}
