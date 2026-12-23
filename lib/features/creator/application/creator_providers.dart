/// Entwurf, Einreichen und „Meine Geschichten“ (P66).
///
/// Konto, Stadt und Server kommen über die App-Komposition herein
/// (`bootstrap.dart`, `lib/app/creator/`), damit `creator` weder `identity`
/// noch `city` kennen muss (Regel 8 und 10).
library;

import 'dart:async';
import 'dart:convert';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderListenable, ProviderOrFamily;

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

final FutureProvider<StoryTerms> _termsLoadProvider =
    FutureProvider.autoDispose<StoryTerms>((Ref ref) async {
      final String? account = ref.watch(creatorAccountProvider);
      return account == null
          ? StoryTerms.none
          : ref.watch(submissionRepositoryProvider).terms(account);
    }, retry: (int retryCount, Object error) => null);

/// Was der Server zu Name und Münzen sagt (P111). Bis zur Antwort, nach einem
/// Fehler und bei einem Server vor P108 [StoryTerms.none]: dann gibt es keinen
/// Schalter und keinen Betrag.
final storyTermsProvider = Provider.autoDispose<StoryTerms>(
  (ref) => switch (ref.watch(_termsLoadProvider)) {
    AsyncData<StoryTerms>(:final StoryTerms value) => value,
    _ => StoryTerms.none,
  },
);

/// Fragt noch einmal, wenn es beim letzten Mal nicht ging.
void retryStoryTerms(
  T Function<T>(ProviderListenable<T> provider) read,
  void Function(ProviderOrFamily provider) invalidate,
) {
  if (read(_termsLoadProvider).hasError) {
    invalidate(_termsLoadProvider);
  }
}

/// Eine Geschichte dieses Kontos wartet nicht mehr auf die Redaktion. Mit einer
/// Freigabe kommen Münzen; gebucht hat der Server, die App liest nur den neuen
/// Stand. `lib/app/creator/` setzt das aus `progression` ein.
final storyDecidedProvider = Provider<void Function(String account)>(
  (ref) => (String account) {},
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

  /// Beginnt mit [draft] neu. Wer das ruft, hat vorher gefragt, falls schon
  /// etwas geschrieben war ([StoryDraft.hasStory]). War der alte schon auf dem
  /// Server gespeichert, zieht die App ihn dort zurück (E-295); [draft] wartet
  /// darauf nicht.
  Future<void> replace(StoryDraft draft) async {
    final String? left = state.attempt?.submissionId;
    final Future<void> written = edit((_) => draft);
    if (left != null && left != draft.attempt?.submissionId) {
      await ref.read(creatorDiscardsProvider.notifier).add(left);
    }
    await written;
  }

  /// Löscht die nie abgeschickte Geschichte [submissionId], am Gerät und auf dem
  /// Server. Wer das ruft, hat vorher gefragt. Ist gerade diese unterwegs,
  /// geschieht nichts.
  Future<void> discard(String submissionId) async {
    if (state.attempt?.submissionId != submissionId) {
      await ref.read(creatorDiscardsProvider.notifier).add(submissionId);
    } else if (ref.read(creatorSubmitProvider) != CreatorSubmitStatus.sending) {
      await replace(const StoryDraft());
    }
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

/// Verworfene Einreichungen, die „Meine Geschichten“ nicht mehr zeigt (P110).
final creatorDiscardsProvider = NotifierProvider<CreatorDiscards, Set<String>>(
  CreatorDiscards.new,
);

/// Besitzer von [creatorDiscardsProvider].
///
/// Verwerfen hält niemanden auf: die Kennung liegt am Gerät, bis der Server den
/// Entwurf zurückgezogen hat. Versucht wird es sofort und nach jedem Laden der
/// eigenen Geschichten, also beim Start und wenn die App wieder nach vorn kommt.
///
/// Der Zustand behält auch die zurückgezogenen: bis die Liste neu da ist, stünde
/// eine gelöschte Zeile sonst noch einmal kurz da.
class CreatorDiscards extends Notifier<Set<String>> {
  /// Was der Server noch nicht weiß. Das liegt am Gerät.
  Set<String> _open = const <String>{};

  ({String account, Future<void> run})? _running;

  @override
  Set<String> build() {
    final String? account = ref.watch(creatorAccountProvider);
    return _open = account == null
        ? const <String>{}
        : ref.watch(creatorDraftStoreProvider).readDiscarded(account);
  }

  /// Ob der Server noch etwas zurückziehen soll.
  bool get hasOpen => _open.isNotEmpty;

  /// Merkt [submissionId] vor und versucht es gleich.
  Future<void> add(String submissionId) async {
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return;
    }
    state = <String>{...state, submissionId};
    await _keep(account, <String>{..._open, submissionId});
    unawaited(flush());
  }

  /// Zieht alle vorgemerkten zurück. Ohne Netz bleiben sie bis zum nächsten Mal.
  Future<void> flush() {
    final String? account = ref.mounted
        ? ref.read(creatorAccountProvider)
        : null;
    if (account == null || _open.isEmpty) {
      return Future<void>.value();
    }
    if (_running case (
      account: final String of,
      :final Future<void> run,
    ) when of == account) {
      return run;
    }
    final Future<void> run = _flush(account);
    _running = (account: account, run: run);
    return run.whenComplete(() {
      if (identical(_running?.run, run)) {
        _running = null;
      }
    });
  }

  bool _isFor(String account) =>
      ref.mounted && ref.read(creatorAccountProvider) == account;

  Future<void> _flush(String account) async {
    final Set<String> tried = <String>{};
    bool hasChanged = false;
    while (_isFor(account)) {
      final String? id = _open.difference(tried).firstOrNull;
      if (id == null) {
        break;
      }
      tried.add(id);
      final bool isGone;
      try {
        isGone = await _withdraw(account, id);
      } on SubmissionFailure catch (failure) {
        if (failure.kind == SubmissionFailureKind.unavailable) {
          break;
        }
        // Bleibt vorgemerkt. Die Zeile ist aus der Liste, und im Weg ist sie
        // nur, wenn jemand dieselbe Geschichte noch einmal überarbeitet.
        continue;
      }
      if (_isFor(account)) {
        hasChanged = true;
        if (!isGone) {
          state = state.difference(<String>{id});
        }
        await _keep(account, _open.difference(<String>{id}));
      }
    }
    if (hasChanged && _isFor(account)) {
      refreshMyStories(ref.invalidate);
    }
  }

  /// Fragt zuerst nach dem Stand: vielleicht kam das Einreichen doch an, und eine
  /// Geschichte bei der Redaktion bleibt dort (`false`). Deshalb braucht die
  /// Wiederholung auch nicht dieselbe Operationskennung.
  Future<bool> _withdraw(String account, String id) async {
    final SubmissionRepository server = ref.read(submissionRepositoryProvider);
    final String operation = ref.read(creatorOperationIdProvider)();
    final SubmissionReceipt now = await server.status(
      account,
      submissionId: id,
    );
    if (now.state == SubmissionState.draft) {
      await server.withdraw(
        account,
        submissionId: id,
        expectedVersion: now.version,
        operation: operation,
      );
      return true;
    }
    return now.state == SubmissionState.withdrawn;
  }

  Future<void> _keep(String account, Set<String> ids) {
    _open = ids;
    return ref.read(creatorDraftStoreProvider).writeDiscarded(account, ids);
  }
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
    String payloadWith({required bool canShowName}) => jsonEncode(
      draft.payload(
        languageCode: languageCode,
        cityId: cityId,
        canShowName: canShowName,
      ),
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
    final String payload = payloadWith(
      canShowName: draft.showsAuthorName && (await _terms()).canShowName,
    );
    if (draft.revision != null) {
      // Ein verworfener Entwurf zu derselben Geschichte hielte diesen auf.
      await ref.read(creatorDiscardsProvider.notifier).flush();
    }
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
        // Mit Namen verschickt und jetzt nur die Auskunft nicht bekommen ist
        // keine Änderung.
        state =
            sent.payload == payload ||
                sent.payload == payloadWith(canShowName: true)
            ? CreatorSubmitStatus.done
            : CreatorSubmitStatus.doneEarlier;
      }
      await drafts._clear(account);
      if (ref.mounted) {
        refreshMyStories(ref.invalidate);
      }
      return null;
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.conflict) {
        // Der Stand auf dem Server passt nicht mehr: der nächste Tipp legt
        // eine neue Einreichung an, der Text bleibt.
        await drafts._attempt(account, null);
      } else if (failure.kind == SubmissionFailureKind.invalid ||
          failure.kind == SubmissionFailureKind.superseded) {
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
      if (!ref.mounted) {
        return failure.kind;
      }
      state = CreatorSubmitStatus.idle;
      if (failure.kind == SubmissionFailureKind.superseded) {
        refreshMyStories(ref.invalidate);
        if (ref.read(creatorDiscardsProvider.notifier).hasOpen) {
          // Im Weg ist wohl die verworfene; der nächste Tipp versucht es wieder.
          return SubmissionFailureKind.unavailable;
        }
      }
      return failure.kind;
    }
  }

  /// Die Auskunft von [storyTermsProvider], hier abgewartet: wer den Namen
  /// eingeschaltet hat, soll ihn nicht an ein langsames Netz verlieren. Ohne
  /// Antwort geht die Geschichte ohne Namen hinaus.
  Future<StoryTerms> _terms() async {
    retryStoryTerms(ref.read, ref.invalidate);
    final ProviderSubscription<Future<StoryTerms>> terms = ref.listen(
      _termsLoadProvider.future,
      (_, _) {},
    );
    try {
      return await terms.read();
    } on Object {
      return StoryTerms.none;
    } finally {
      terms.close();
    }
  }
}

/// Die Einreichungen eines Kontos. Je Konto ein eigener Eintrag: ein gemeinsamer
/// hielte nach einem Kontowechsel die Liste des vorigen fest, bis die neue da
/// ist.
final FutureProviderFamily<List<MySubmission>, String> _submissionsOfProvider =
    FutureProvider.autoDispose.family<List<MySubmission>, String>((
      Ref ref,
      String account,
    ) async {
      final List<MySubmission> stories = await ref
          .watch(submissionRepositoryProvider)
          .mine(account);
      _retryDiscards(ref);
      return stories;
    });

/// Nach einem geglückten Laden ist Netz da.
void _retryDiscards(Ref ref) {
  if (ref.mounted) {
    unawaited(ref.read(creatorDiscardsProvider.notifier).flush());
  }
}

/// „Meine Geschichten“: die eigenen Einreichungen, `null` für den Gast.
final mySubmissionsProvider = Provider<AsyncValue<List<MySubmission>?>>((ref) {
  final String? account = ref.watch(creatorAccountProvider);
  return account == null
      ? const AsyncData<List<MySubmission>?>(null)
      : ref.watch(_submissionsOfProvider(account));
});

/// Was davon in „Meine Geschichten“ steht, `null` ohne Konto und solange nichts
/// geladen ist. Verworfenes und Zurückgezogenes fehlt, denn das hat jemand
/// gelöscht; vor P108 bleibt alles, wie es war.
final myStoriesProvider = Provider<List<MySubmission>?>((ref) {
  final Set<String> discards = ref.watch(creatorDiscardsProvider);
  final List<MySubmission>? stories = ref.watch(mySubmissionsProvider).value;
  return stories == null
      ? null
      : <MySubmission>[
          for (final MySubmission story in stories)
            if (!story.isReadable ||
                (story.state != SubmissionState.withdrawn &&
                    !(story.isUnsent && discards.contains(story.id))))
              discards.contains(story.revisedBy?.id)
                  ? story.withoutSuccessor
                  : story,
        ];
});

final FutureProviderFamily<List<MySubmission>, String> _waitingOfProvider =
    FutureProvider.autoDispose.family<List<MySubmission>, String>((
      Ref ref,
      String account,
    ) async {
      final StoriesOnMapRefresh refresh = ref.read(storiesOnMapRefreshProvider)
        .._noteLoad();
      final List<MySubmission> stories = await ref
          .watch(submissionRepositoryProvider)
          .waiting(account);
      if (ref.mounted) {
        refresh._noteStories(account, stories);
      }
      _retryDiscards(ref);
      return stories;
    });

/// Die eigenen Geschichten, die als blasser Ballon auf der Karte stehen (P107).
/// Leer für den Gast, ohne Netz und solange der Server keinen Ort nennt;
/// gemeldet wird davon nichts, die Karte ist auch ohne sie vollständig.
final storiesOnMapProvider = Provider<List<MySubmission>>((ref) {
  final String? account = ref.watch(creatorAccountProvider);
  return account == null
      ? const <MySubmission>[]
      : ref.watch(_waitingOfProvider(account)).value ?? const <MySubmission>[];
});

/// Lädt nach dem Abschicken beide Listen neu.
void refreshMyStories(void Function(ProviderOrFamily provider) invalidate) {
  invalidate(_submissionsOfProvider);
  invalidate(_waitingOfProvider);
}

/// Die Uhr für [StoriesOnMapRefresh]; ein Test stellt sie.
final creatorClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Holt nach, was die Redaktion entschieden hat, während die App weg war.
final storiesOnMapRefreshProvider = Provider<StoriesOnMapRefresh>(
  StoriesOnMapRefresh._,
);

/// Siehe [storiesOnMapRefreshProvider].
class StoriesOnMapRefresh {
  StoriesOnMapRefresh._(this._ref);

  static const Duration _pause = Duration(minutes: 1);

  final Ref _ref;
  DateTime? _loadedAt;

  /// Was je Konto zuletzt auf der Karte stand.
  final Map<String, Set<String>> _ids = <String, Set<String>>{};
  bool _isCatchingUp = false;

  void _noteLoad() => _loadedAt = _ref.read(creatorClockProvider)();

  /// Die App ist wieder vorn. Lädt nur die Ballons der Karte, ein Aufruf, und
  /// höchstens einmal in der Minute: wer zwischen zwei Apps wechselt, fragt
  /// sonst jedes Mal. „Meine Geschichten“ lädt erst nach, wenn sich dort etwas
  /// geändert hat, denn vor P108 kostet sie einen Aufruf je Eintrag.
  void onResume() {
    final String? account = _ref.read(creatorAccountProvider);
    final DateTime? loadedAt = _loadedAt;
    if (account == null ||
        (loadedAt != null &&
            _ref.read(creatorClockProvider)().difference(loadedAt).abs() <
                _pause)) {
      return;
    }
    _isCatchingUp = true;
    _ref.invalidate(_waitingOfProvider(account));
  }

  void _noteStories(String account, List<MySubmission> stories) {
    final Set<String> ids = <String>{
      for (final MySubmission story in stories) story.id,
    };
    final Set<String>? before = _ids[account];
    _ids[account] = ids;
    final bool isSame =
        before != null &&
        before.length == ids.length &&
        before.containsAll(ids);
    if (_isCatchingUp && before != null && !isSame) {
      _ref.invalidate(_submissionsOfProvider(account));
    }
    _isCatchingUp = false;
    if (before != null && !ids.containsAll(before)) {
      _ref.read(storyDecidedProvider)(account);
    }
  }
}

/// Eine eigene Geschichte zum Lesen. Mit dem Konto im Schlüssel, aus demselben
/// Grund wie oben.
final FutureProviderFamily<MyStory, ({String account, String id})>
myStoryProvider = FutureProvider.autoDispose
    .family<MyStory, ({String account, String id})>(
      (Ref ref, ({String account, String id}) key) =>
          ref.watch(submissionRepositoryProvider).story(key.account, key.id),
      // Wer wartet, bekommt nach dem ersten Fehlschlag „Nochmal versuchen“.
      retry: (int retryCount, Object error) => null,
    );

/// Womit der Creator aufgeht, wenn er nicht einfach den Entwurf zeigt.
sealed class CreatorEntry {
  const CreatorEntry();
}

/// Mit einer Stelle von der Hauptkarte.
final class CreatorSpotEntry extends CreatorEntry {
  /// An [place]. Aus der Ferne gedrückt ([isExact] falsch) trifft der Finger
  /// kein Haus, dann beginnt es bei „Wo ist es passiert?“.
  const CreatorSpotEntry(this.place, {required this.isExact});

  /// Die Stelle.
  final StoryPlace place;

  /// Ob die Karte nah genug war.
  final bool isExact;
}

/// Mit einer zurückgegebenen Geschichte.
final class CreatorRevisionEntry extends CreatorEntry {
  /// Zu [submissionId].
  const CreatorRevisionEntry(this.submissionId);

  /// Die alte Einreichung.
  final String submissionId;
}

/// Mit einer gespeicherten, nie abgeschickten Geschichte (P110).
final class CreatorContinueEntry extends CreatorEntry {
  /// Zu [submissionId].
  const CreatorContinueEntry(this.submissionId);

  /// Die Einreichung.
  final String submissionId;
}

/// Womit der Creator als Nächstes aufgeht. Nur im Arbeitsspeicher: eine Stelle,
/// die ein Gast gedrückt hat, gehört nicht auf das Gerät.
final creatorEntryProvider = NotifierProvider<CreatorEntries, CreatorEntry?>(
  CreatorEntries.new,
);

/// Besitzer von [creatorEntryProvider].
class CreatorEntries extends Notifier<CreatorEntry?> {
  @override
  CreatorEntry? build() => null;

  /// Vor dem Öffnen des Creators.
  void set(CreatorEntry entry) => state = entry;

  /// Verbraucht, oder der Creator ist wieder zu.
  void clear() => state = null;
}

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
