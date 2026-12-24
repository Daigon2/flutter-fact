/// Entwurf, Einreichen und „Meine Geschichten“ (P66).
///
/// Konto, Stadt und Server kommen über die App-Komposition herein
/// (`bootstrap.dart`, `lib/app/creator/`), damit `creator` weder `identity`
/// noch `city` kennen muss (Regel 8 und 10).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_photo.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/photos/photo_files.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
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

/// Ob eigene Fotos an sind (P127). `bootstrap.dart` setzt den Schalter
/// `creator-photo` ein; ohne ihn sieht der Creator aus wie vorher.
final creatorPhotosAreOnProvider = Provider<bool>((ref) => false);

/// Der Server für Fotos. `bootstrap.dart` setzt den Supabase-Adapter ein, auch
/// bei ausgeschaltetem Schalter: ein schon hochgeladenes Foto muss sich weiter
/// entfernen lassen.
final submissionPhotoRepositoryProvider = Provider<SubmissionPhotoRepository>(
  (ref) => unavailableSubmissionPhotoRepository,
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

/// Holt die Städteliste, wenn sie noch fehlt, und sagt, ob sie jetzt da ist.
/// `lib/app/creator/` setzt das aus `city` ein.
final creatorCitiesLoadProvider = Provider<Future<bool> Function()>(
  (ref) =>
      () async => true,
);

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
          : loadWithRecovery(
              ref,
              () => ref.watch(submissionRepositoryProvider).terms(account),
            );
    }, retry: leaveToLoadRecovery);

/// Was der Server zu Name und Münzen sagt (P111). Bis zur Antwort, nach einem
/// Fehler und bei einem Server vor P108 [StoryTerms.none]: dann gibt es keinen
/// Schalter und keinen Betrag.
final storyTermsProvider = Provider.autoDispose<StoryTerms>(
  (ref) => switch (ref.watch(_termsLoadProvider)) {
    AsyncData<StoryTerms>(:final StoryTerms value) => value,
    _ => StoryTerms.none,
  },
);

/// Ob der Server den Namen kennt, `null` solange es darauf keine Antwort gibt.
/// Wer ihn schon eingeschaltet hat, behält dann den Schalter.
final storyNameKnownProvider = Provider.autoDispose<bool?>(
  (ref) => switch (ref.watch(_termsLoadProvider)) {
    AsyncData<StoryTerms>(:final StoryTerms value) => value.canShowName,
    _ => null,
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
    final StoryPhoto? before = state.photo;
    final StoryDraft next = change(state);
    state = next;
    await _persist(account, next);
    if (before != null && before.file != next.photo?.file) {
      // Erst wenn kein Entwurf mehr darauf zeigt.
      await ref.read(photoFilesProvider).delete(account, before.file);
    }
  }

  /// Beginnt mit [draft] neu. Wer das ruft, hat vorher gefragt, falls schon
  /// etwas geschrieben war ([StoryDraft.hasStory]). War der alte schon auf dem
  /// Server gespeichert, zieht die App ihn dort zurück (E-295), auch wenn die
  /// Antwort darauf nie ankam (E-345); [draft] wartet darauf nicht.
  Future<void> replace(StoryDraft draft) async {
    final SubmissionAttempt? left = state.attempt;
    final Future<void> written = edit((_) => draft);
    final CreatorDiscards discards = ref.read(creatorDiscardsProvider.notifier);
    if (left?.submissionId case final String id) {
      if (id != draft.attempt?.submissionId) {
        await discards.add(id);
      }
    } else if (left != null &&
        left.saveOperation != draft.attempt?.saveOperation) {
      await discards._addLost((
        operation: left.saveOperation,
        payload: left.payload,
      ));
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

  /// Setzt den Versuch von [account].
  Future<void> _attempt(String account, SubmissionAttempt? attempt) => _editOf(
    account,
    (StoryDraft draft) => attempt == null
        ? draft.copyWith(clearAttempt: true)
        : draft.copyWith(attempt: attempt),
  );

  /// Wie [edit], aber nur, solange es noch der Entwurf von [account] ist.
  Future<void> _editOf(
    String account,
    StoryDraft Function(StoryDraft draft) change,
  ) async {
    if (ref.mounted && ref.read(creatorAccountProvider) == account) {
      await edit(change);
    }
  }

  /// Nach dem Einreichen: der Entwurf ist weg.
  Future<void> _clear(String account) async {
    final CreatorDraftStore store = ref.read(creatorDraftStoreProvider);
    final PhotoFiles files = ref.read(photoFilesProvider);
    final String? photo = creatorPhotoFileOf(store, account);
    await store.write(account, null);
    if (ref.mounted && ref.read(creatorAccountProvider) == account) {
      state = const StoryDraft();
    }
    if (photo != null) {
      await files.delete(account, photo);
    }
  }

  Future<void> _persist(String account, StoryDraft draft) => ref
      .read(creatorDraftStoreProvider)
      .write(account, draft.isEmpty ? null : draft.toJson());
}

/// Auf welche Fotodatei der Entwurf von [account] zeigt. Auch eine, deren
/// Versand noch offen ist: bis zum Schluss bleibt der Entwurf liegen.
String? creatorPhotoFileOf(CreatorDraftStore store, String account) =>
    switch (store.read(account)) {
      final Map<String, Object?> json => StoryPhoto.fromJson(
        json['photo'],
      )?.file,
      null => null,
    };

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

  /// Verworfene Entwürfe, deren Nummer die App nicht kennt. Auch die liegen am
  /// Gerät.
  List<LostSave> _lost = const <LostSave>[];

  ({String account, Future<void> run})? _running;

  @override
  Set<String> build() {
    final String? account = ref.watch(creatorAccountProvider);
    final CreatorDraftStore store = ref.watch(creatorDraftStoreProvider);
    _lost = account == null ? const <LostSave>[] : store.readLostSaves(account);
    return _open = account == null
        ? const <String>{}
        : store.readDiscarded(account);
  }

  /// Ob der Server noch etwas zurückziehen soll.
  bool get hasOpen => _open.isNotEmpty || _lost.isNotEmpty;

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

  /// Merkt ein Speichern ohne Antwort vor und versucht es gleich.
  Future<void> _addLost(LostSave save) async {
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return;
    }
    await _keepLost(account, <LostSave>[..._lost, save]);
    unawaited(flush());
  }

  /// Zieht alle vorgemerkten zurück. Ohne Netz bleiben sie bis zum nächsten Mal.
  Future<void> flush() {
    final String? account = ref.mounted
        ? ref.read(creatorAccountProvider)
        : null;
    if (account == null || !hasOpen) {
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
    for (final LostSave save in _lost) {
      if (!_isFor(account)) {
        return;
      }
      final String? gone;
      try {
        gone = await _withdrawLost(account, save);
      } on SubmissionFailure catch (failure) {
        if (failure.kind == SubmissionFailureKind.unavailable ||
            failure.kind == SubmissionFailureKind.account) {
          break;
        }
        // Abgelehnt, also liegt dort nichts, oder jemand schreibt gerade daran.
        // Dann steht er in „Meine Geschichten“ und lässt sich dort löschen.
        await _forgetLost(account, save);
        continue;
      }
      if (gone != null && _isFor(account)) {
        hasChanged = true;
        state = <String>{...state, gone};
      }
      await _forgetLost(account, save);
    }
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

  /// Erfährt die Nummer eines verlorenen Speicherns und zieht den Entwurf zurück.
  /// Liefert die Nummer, `null` wenn er bleiben soll.
  ///
  /// Dieselbe Kennung legt beim Server nichts Zweites an. Kam das Speichern nie
  /// an, entsteht der Entwurf jetzt und geht gleich wieder weg; anders ist nicht
  /// zu erfahren, ob dort einer liegt. Wer ihn inzwischen aus „Meine
  /// Geschichten“ weiterschreibt, hier oder anderswo, behält ihn.
  Future<String?> _withdrawLost(String account, LostSave save) async {
    final SubmissionReceipt saved = await ref
        .read(submissionRepositoryProvider)
        .save(
          account,
          submissionId: null,
          expectedVersion: 0,
          payload: save.payload,
          operation: save.operation,
        );
    final String id = saved.submissionId;
    return _isFor(account) &&
            ref.read(creatorDraftProvider).attempt?.submissionId != id &&
            await _withdraw(account, id, onlyVersion: saved.version)
        ? id
        : null;
  }

  /// Fragt zuerst nach dem Stand: vielleicht kam das Einreichen doch an, und eine
  /// Geschichte bei der Redaktion bleibt dort (`false`). Deshalb braucht die
  /// Wiederholung auch nicht dieselbe Operationskennung. Mit [onlyVersion]
  /// bleibt auch ein Entwurf, der inzwischen einen anderen Stand hat.
  Future<bool> _withdraw(String account, String id, {int? onlyVersion}) async {
    final SubmissionRepository server = ref.read(submissionRepositoryProvider);
    final String operation = ref.read(creatorOperationIdProvider)();
    final SubmissionReceipt now = await server.status(
      account,
      submissionId: id,
    );
    if (now.state == SubmissionState.draft) {
      if (onlyVersion != null && now.version != onlyVersion) {
        return false;
      }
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

  Future<void> _keepLost(String account, List<LostSave> saves) {
    _lost = saves;
    return ref.read(creatorDraftStoreProvider).writeLostSaves(account, saves);
  }

  /// Nach einem Kontowechsel bleibt der Eintrag beim alten Konto liegen und
  /// klärt sich beim nächsten Anmelden, ohne etwas anzulegen.
  Future<void> _forgetLost(String account, LostSave save) async {
    if (_isFor(account)) {
      await _keepLost(account, <LostSave>[
        for (final LostSave open in _lost)
          if (open != save) open,
      ]);
    }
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

  /// Erschienen ist schon eine frühere Fassung. Die Antwort auf das Einreichen
  /// war verloren gegangen, und inzwischen wurde etwas geändert.
  doneEarlier,

  /// Dasselbe, und der eigene Name steht dabei.
  doneEarlierNamed;

  /// Ob eine Geschichte bei der Redaktion liegt.
  bool get isDone => this == done || isEarlier;

  /// Ob die letzte Änderung fehlt.
  bool get isEarlier => this == doneEarlier || this == doneEarlierNamed;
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
/// dazwischen etwas geändert, fragt der nächste Tipp zuerst, was aus der alten
/// Fassung wurde ([_Sending]): einen Entwurf ändert er, eine eingereichte zieht
/// er zurück und schickt die heutige als neue (P111). Die Quelle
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
  ///
  /// [showsName] sagt, ob der Namensschalter in der Vorschau zu sehen und an
  /// war. Nur dann geht der Name mit (P111).
  Future<SubmissionFailureKind?> submit({
    required String languageCode,
    bool showsName = false,
  }) async {
    if (state == CreatorSubmitStatus.sending) {
      return null;
    }
    final String? account = ref.read(creatorAccountProvider);
    if (account == null) {
      return SubmissionFailureKind.account;
    }
    final StoryDraft draft = ref.read(creatorDraftProvider);
    if (draft.problemIn(
          languageCode: languageCode,
          cityId: ref.read(creatorCityOfDraftProvider)?.cityId,
        ) !=
        null) {
      return SubmissionFailureKind.invalid;
    }
    if (draft.photo != null && !ref.read(creatorPhotosAreOnProvider)) {
      // Aufgenommen, als Fotos noch an waren. Gefragt wird, bevor etwas
      // hinausgeht (E-406).
      return SubmissionFailureKind.photoOff;
    }
    state = CreatorSubmitStatus.sending;
    final bool knowsCity = await _knowsCity(draft);
    if (!ref.mounted || ref.read(creatorAccountProvider) != account) {
      return SubmissionFailureKind.account;
    }
    if (!knowsCity) {
      state = CreatorSubmitStatus.idle;
      return SubmissionFailureKind.unavailable;
    }
    // Außerhalb jeder Stadt fehlt `city_id`; eingereicht wird trotzdem, die
    // Redaktion entscheidet (Janek, 22.12.2026; D36).
    final String? cityId = ref.read(creatorCityOfDraftProvider)?.cityId;
    if (draft.revision != null) {
      // Ein verworfener Entwurf zu derselben Geschichte hielte diesen auf.
      await ref.read(creatorDiscardsProvider.notifier).flush();
    }
    final _Sending sending = _Sending(
      account: account,
      draft: draft,
      languageCode: languageCode,
      cityId: cityId,
      showsName: showsName,
      namesPlace: ref.read(storyTermsProvider).takesPlaceName,
      drafts: ref.read(creatorDraftProvider.notifier),
      server: ref.read(submissionRepositoryProvider),
      newId: ref.read(creatorOperationIdProvider),
      photos: ref.read(submissionPhotoRepositoryProvider),
      files: ref.read(photoFilesProvider),
      clock: ref.read(creatorClockProvider),
    );
    try {
      final CreatorSubmitStatus sent = await sending.run();
      // Erst melden, dann leeren: mit leerem Entwurf stünde die Seite sonst
      // kurz wieder beim Ort und fragte nach dem Standort.
      if (ref.mounted) {
        state = sent;
      }
      if (!sent.isEarlier) {
        await sending.drafts._clear(account);
      }
      // Sonst liegt der geänderte Text nur noch hier, siehe [leaveEarlier].
      if (ref.mounted) {
        refreshMyStories(ref.invalidate);
      }
      return null;
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.invalid ||
          failure.kind == SubmissionFailureKind.tooShort ||
          failure.kind == SubmissionFailureKind.limitReached ||
          failure.kind == SubmissionFailureKind.superseded) {
        // Abgelehnt, also sicher nicht eingereicht: Änderungen gehen wieder.
        // Schon beim ersten Speichern abgelehnt heißt, der Server hat nichts;
        // der nächste Tipp darf den abgelehnten Text nicht wiederholen. Kennt
        // er die Einreichung schon, fragt der nächste zuerst nach ihr: ein
        // verlorenes Einreichen der alten Fassung kann noch ankommen.
        final SubmissionAttempt? rejected = sending.attempt;
        await sending.drafts._attempt(
          account,
          rejected?.submissionId == null
              ? null
              : rejected!.submitting(isOpen: !rejected.isSaved),
        );
      }
      if (!ref.mounted) {
        return failure.kind;
      }
      state = CreatorSubmitStatus.idle;
      // Bis hierher kann schon etwas durch sein, zum Beispiel das Zurückziehen.
      refreshMyStories(ref.invalidate);
      if (failure.kind == SubmissionFailureKind.superseded &&
          ref.read(creatorDiscardsProvider.notifier).hasOpen) {
        // Im Weg ist wohl die verworfene; der nächste Tipp versucht es wieder.
        return SubmissionFailureKind.unavailable;
      }
      return failure.kind;
    }
  }

  /// Ob feststeht, in welcher Stadt die Geschichte liegt oder dass sie in keiner
  /// liegt. Ohne Städteliste sähe auch München aus wie „keine Stadt“, und
  /// freigeben könnte sie dann niemand (E-279). War sie an diesem Ort schon
  /// einmal unterwegs, gilt, was damals hinausging.
  Future<bool> _knowsCity(StoryDraft draft) async =>
      draft.attempt?.sentAt(draft.place!) != null ||
      ref.read(creatorCitiesKnownProvider) ||
      await ref.read(creatorCitiesLoadProvider)();

  /// Verlässt die Seite, die sagt, dass schon die frühere Fassung erschienen ist.
  /// Erst jetzt ist der geänderte Text weg (E-315). Bis dahin behält er seinen
  /// Versuch, und der kennt die erschienene: noch einmal abgeschickt führt er
  /// wieder auf diese Seite, nicht zu einer zweiten Geschichte.
  Future<void> leaveEarlier() async {
    final String? account = ref.read(creatorAccountProvider);
    if (account != null && state.isEarlier) {
      await ref.read(creatorDraftProvider.notifier)._clear(account);
    }
  }
}

/// Ein Tipp auf „Abschicken“.
class _Sending {
  _Sending({
    required this.account,
    required this.draft,
    required this.languageCode,
    required this.cityId,
    required this.showsName,
    required this.namesPlace,
    required this.drafts,
    required this.server,
    required this.newId,
    required this.photos,
    required this.files,
    required this.clock,
  }) : attempt = draft.attempt,
       photo = draft.photo;

  /// So oft klärt ein Tipp, warum der Stand auf dem Server ein anderer ist.
  static const int _maxConflicts = 2;

  final String account;
  final String languageCode;
  final String? cityId;
  final bool showsName;

  /// Ob der Server den Namen der Stelle annimmt (P121).
  final bool namesPlace;
  final CreatorDraft drafts;
  final SubmissionRepository server;
  final String Function() newId;
  final SubmissionPhotoRepository photos;
  final PhotoFiles files;
  final DateTime Function() clock;

  final StoryDraft draft;
  SubmissionAttempt? attempt;
  StoryPhoto? photo;

  late final String _payload = jsonEncode(
    draft.payload(
      languageCode: languageCode,
      cityId: cityId,
      canShowName: showsName,
      canNamePlace: namesPlace,
    ),
  );

  /// Bringt den Entwurf zur Redaktion und sagt, was dort liegt.
  Future<CreatorSubmitStatus> run() async {
    final SubmissionAttempt? before = attempt;
    // Vielleicht liegt die Fassung von vorhin schon bei der Redaktion. Sie noch
    // einmal zu schicken hieße, die Änderung zu übergehen.
    bool isUnclear =
        before != null && before.isSubmitOpen && before.payload != _payload;
    for (int conflicts = 0; ; conflicts++) {
      try {
        if (isUnclear) {
          final CreatorSubmitStatus? earlier = await _clarify();
          if (earlier != null) {
            return earlier;
          }
        }
        await _send();
        return CreatorSubmitStatus.done;
      } on SubmissionFailure catch (failure) {
        if (failure.kind != SubmissionFailureKind.conflict ||
            conflicts == _maxConflicts ||
            attempt?.submissionId == null) {
          rethrow;
        }
        isUnclear = true;
      }
    }
  }

  Future<void> _send() async {
    final SubmissionAttempt? open = attempt;
    if (open != null && open.payload != _payload && !open.isSaved) {
      // Auch hier kann nur die Antwort fehlen. Ohne diesen Schritt bliebe ein
      // verwaister Entwurf in „Meine Geschichten“ stehen.
      await _save();
    }
    attempt = SubmissionAttempt.forPayload(
      _payload,
      previous: attempt,
      newId: newId,
    );
    if (!attempt!.isSaved) {
      await _save();
    }
    await _sendPhoto();
    // Vor dem Senden: auch wer die App jetzt beendet, fragt später nach.
    await _keep(attempt!.submitting(isOpen: true));
    await server.submit(
      account,
      submissionId: attempt!.submissionId!,
      expectedVersion: attempt!.version!,
      operation: attempt!.submitOperation,
    );
  }

  /// Bringt das Foto an die gespeicherte Geschichte, oder nimmt eines weg, das
  /// jemand inzwischen nicht mehr will. Ohne Foto geschieht nichts, auch keine
  /// Anfrage.
  Future<void> _sendPhoto() async {
    final String submission = attempt!.submissionId!;
    final StoryPhoto? now = photo;
    if (now == null) {
      if (attempt!.mayHavePhoto) {
        await photos.remove(account, submissionId: submission);
        await _keep(attempt!.withPhoto(mayHavePhoto: false));
      }
      return;
    }
    StoryPhotoSending? sending = now.sending;
    if (sending != null && !sending.isUsableFor(submission, clock())) {
      sending = null;
    }
    if (sending?.isDone ?? false) {
      return;
    }
    final Uint8List? jpeg = await files.read(account, now.file);
    if (jpeg == null) {
      throw const SubmissionFailure(SubmissionFailureKind.photoMissing);
    }
    for (bool isLast = sending == null; ; isLast = true) {
      sending ??= StoryPhotoSending(
        operation: newId(),
        submissionId: submission,
        startedAt: clock(),
      );
      // Beides vor der Anfrage: ihre Antwort kann verloren gehen.
      await _keepPhoto(now.withSending(sending));
      await _keep(attempt!.withPhoto(mayHavePhoto: true));
      try {
        await photos.upload(
          account,
          submissionId: submission,
          jpeg: jpeg,
          sha256: now.sha256,
          rightsVersion: now.rightsVersion,
          operation: sending.operation,
        );
        break;
      } on SubmissionFailure catch (failure) {
        if (failure.kind != SubmissionFailureKind.photoExpired) {
          rethrow;
        }
        if (isLast) {
          // Auch der neue Platz gilt nicht. Das liegt nicht am Foto.
          throw const SubmissionFailure(SubmissionFailureKind.unavailable);
        }
        // Der Platz ist verfallen. Nur das Foto beginnt neu.
        sending = null;
      }
    }
    await _keepPhoto(
      now.withSending(
        StoryPhotoSending(
          operation: sending.operation,
          submissionId: submission,
          startedAt: sending.startedAt,
          isDone: true,
        ),
      ),
    );
  }

  Future<void> _keepPhoto(StoryPhoto now) {
    photo = now;
    return drafts._editOf(
      account,
      (StoryDraft draft) =>
          draft.photo?.file == now.file ? draft.copyWith(photo: now) : draft,
    );
  }

  Future<void> _save() async {
    final SubmissionAttempt now = attempt!;
    await drafts._attempt(account, now);
    final SubmissionReceipt saved = await server.save(
      account,
      submissionId: now.submissionId,
      expectedVersion: now.version ?? 0,
      payload: now.payload,
      operation: now.saveOperation,
    );
    await _keep(
      now.saved(submissionId: saved.submissionId, version: saved.version),
    );
  }

  Future<void> _keep(SubmissionAttempt? now) {
    attempt = now;
    return drafts._attempt(account, now);
  }

  /// Fragt, was aus der Einreichung geworden ist, und räumt den Weg für die
  /// heutige Fassung frei. Liefert nur etwas, wenn das nicht mehr geht: dann ist
  /// die Geschichte schon erschienen.
  Future<CreatorSubmitStatus?> _clarify() async {
    final SubmissionAttempt open = attempt!;
    final String id = open.submissionId!;
    final SubmissionReceipt now = await server.status(
      account,
      submissionId: id,
    );
    if (now.state == SubmissionState.draft && now.version != open.version) {
      // An ihr hat jemand anderswo weitergeschrieben. Das überschreibt die App
      // nicht. Eine neue Geschichte legt der nächste Tipp daneben an. Bei einer
      // Überarbeitung geht das nicht: der Server zählt den anderen Entwurf schon
      // als die eine neue Fassung (`23505`, `require_single_revision`).
      await _keep(null);
      throw SubmissionFailure(
        draft.revision == null
            ? SubmissionFailureKind.conflict
            : SubmissionFailureKind.superseded,
      );
    }
    // Vor jedem weiteren Schritt: geht dessen Antwort verloren, darf niemand die
    // alte Kennung noch einmal schicken. Ihr Beleg sagte „eingereicht“, auch
    // wenn sie längst zurückgezogen ist.
    await _keep(open.renewed(_payload, newId));
    switch (now.state) {
      case SubmissionState.draft:
        // Das Speichern hebt den Stand; ein verspätetes Einreichen der alten
        // Fassung lehnt der Server danach ab.
        return null;
      case SubmissionState.submitted:
        await server.withdraw(
          account,
          submissionId: id,
          expectedVersion: now.version,
          operation: newId(),
        );
        attempt = null;
        return null;
      case SubmissionState.withdrawn:
        attempt = null;
        return null;
      case SubmissionState.rejected:
        // Erst soll der Mensch lesen, warum (E-316).
        final MyStory story = await server.story(account, id);
        attempt = null;
        await drafts._editOf(account, (StoryDraft d) => d.returned(story));
        throw const SubmissionFailure(SubmissionFailureKind.returned);
      case SubmissionState.approved:
        return await _isPublishedWithName(id)
            ? CreatorSubmitStatus.doneEarlierNamed
            : CreatorSubmitStatus.doneEarlier;
    }
  }

  /// Ob an der erschienenen Geschichte der Name steht. Zeigt der Schalter ihn
  /// nicht mehr, nimmt die App ihn weg. Umgekehrt trägt sie ihn nicht nach:
  /// einen Namen an einer schon öffentlichen Geschichte schaltet man dort ein.
  Future<bool> _isPublishedWithName(String id) async {
    final MyStory story = await server.story(account, id);
    final int? factId = story.factId;
    return story.showsAuthorName && !showsName && factId != null
        ? server.setAuthorName(
            account,
            factId: factId,
            isShown: false,
            operation: newId(),
          )
        : story.showsAuthorName;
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
      ref.read(myStoriesRefreshProvider)._noteLoad();
      final List<MySubmission> stories = await loadWithRecovery(
        ref,
        () => ref.watch(submissionRepositoryProvider).mine(account),
      );
      if (ref.mounted) {
        ref.read(storiesOnMapRefreshProvider)._noteList(account, stories);
      }
      _retryDiscards(ref);
      return stories;
    }, retry: leaveToLoadRecovery);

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
///
/// Von jeder Geschichte steht nur die neueste Fassung da (E-334): eine
/// zurückgegebene fehlt, sobald ihre Überarbeitung in derselben Liste steht,
/// auch als Entwurf. Ist die weg, kommt die alte wieder. Nennt der Server eine
/// neue, die noch nicht in der Liste ist, bleibt die alte: lieber kurz die alte
/// als gar keine.
final myStoriesProvider = Provider<List<MySubmission>?>((ref) {
  final Set<String> discards = ref.watch(creatorDiscardsProvider);
  final List<MySubmission>? all = ref.watch(mySubmissionsProvider).value;
  if (all == null) {
    return null;
  }
  final List<MySubmission> stories = <MySubmission>[
    for (final MySubmission story in all)
      if (!story.isReadable ||
          (story.state != SubmissionState.withdrawn &&
              !(story.isUnsent && discards.contains(story.id))))
        story,
  ];
  final Set<String> ids = <String>{
    for (final MySubmission story in stories) story.id,
  };
  return <MySubmission>[
    for (final MySubmission story in stories)
      if (!ids.contains(story.revisedBy?.id))
        discards.contains(story.revisedBy?.id) ? story.withoutSuccessor : story,
  ];
});

/// Wie viele davon heute auf der Karte stehen, für „Erstellt“ im Pass (E-664).
/// `null`, solange niemand die Geschichten kennt.
int? publishedCount(List<MySubmission>? stories) =>
    stories?.where((MySubmission story) => story.isPublished).length;

/// Lädt „Meine Geschichten“ neu, wenn das Reisebuch aufgeht (E-333).
final myStoriesRefreshProvider = Provider<MyStoriesRefresh>(MyStoriesRefresh._);

/// Siehe [myStoriesRefreshProvider].
class MyStoriesRefresh {
  MyStoriesRefresh._(this._ref);

  /// So lange gilt eine geladene Liste als frisch. Wer zwischen den Reitern hin
  /// und her tippt, fragt sonst jedes Mal.
  static const Duration pause = Duration(seconds: 15);

  final Ref _ref;
  DateTime? _loadedAt;

  void _noteLoad() => _loadedAt = _ref.read(creatorClockProvider)();

  /// „Meine Geschichten“ ist zu sehen. Die alte Liste bleibt stehen, bis die
  /// neue da ist, auch wenn die scheitert.
  void onOpen() {
    final String? account = _ref.read(creatorAccountProvider);
    final DateTime? loadedAt = _loadedAt;
    if (account == null ||
        // Lädt schon oder zum ersten Mal.
        _ref.read(_submissionsOfProvider(account)).isLoading ||
        (loadedAt != null &&
            _ref.read(creatorClockProvider)().difference(loadedAt).abs() <
                pause)) {
      return;
    }
    _ref.invalidate(_submissionsOfProvider(account));
  }

  /// Jemand hat [story] geöffnet und weiß damit mehr als die Liste. Verglichen
  /// wird nur nach dem Laden der Geschichte, also höchstens eine Abfrage je
  /// geöffneter Seite, auch wenn die Liste danach noch immer alt ist.
  void _noteStory(String account, MyStory story) {
    if (!_ref.exists(_submissionsOfProvider(account))) {
      return;
    }
    final AsyncValue<List<MySubmission>> list = _ref.read(
      _submissionsOfProvider(account),
    );
    final List<MySubmission>? stories = list.value;
    if (list.isLoading || stories == null) {
      return;
    }
    for (final MySubmission known in stories) {
      if (known.id == story.id &&
          known.state == story.state &&
          known.takenDown == story.takenDown &&
          known.revisedBy == story.revisedBy) {
        return;
      }
    }
    _ref.invalidate(_submissionsOfProvider(account));
  }
}

final FutureProviderFamily<List<MySubmission>, String> _waitingOfProvider =
    FutureProvider.autoDispose.family<List<MySubmission>, String>((
      Ref ref,
      String account,
    ) async {
      final StoriesOnMapRefresh refresh = ref.read(storiesOnMapRefreshProvider)
        .._noteLoad();
      final List<MySubmission> stories = await loadWithRecovery(
        ref,
        () => ref.watch(submissionRepositoryProvider).waiting(account),
      );
      if (ref.mounted) {
        refresh._noteStories(account, stories);
      }
      _retryDiscards(ref);
      return stories;
    }, retry: leaveToLoadRecovery);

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

  /// „Meine Geschichten“ kam neu vom Server. Ist dort entschieden, was die
  /// Karte noch als wartend zeigt, lädt sie einmal nach, und der Kontostand
  /// auch.
  void _noteList(String account, List<MySubmission> stories) {
    final Set<String>? waiting = _ids[account];
    if (waiting == null ||
        !_ref.exists(_waitingOfProvider(account)) ||
        _ref.read(_waitingOfProvider(account)).isLoading) {
      return;
    }
    final Set<String> decided = <String>{
      for (final MySubmission story in stories)
        if (story.state != SubmissionState.submitted &&
            waiting.contains(story.id))
          story.id,
    };
    if (decided.isEmpty) {
      return;
    }
    // Schon gemeldet, die Karte meldet sie nicht noch einmal.
    _ids[account] = waiting.difference(decided);
    _ref
      ..read(storyDecidedProvider)(account)
      ..invalidate(_waitingOfProvider(account));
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
      (Ref ref, ({String account, String id}) key) async {
        final MyStory story = await loadWithRecovery(
          ref,
          () => ref
              .watch(submissionRepositoryProvider)
              .story(key.account, key.id),
        );
        if (ref.mounted) {
          ref.read(myStoriesRefreshProvider)._noteStory(key.account, story);
        }
        return story;
      },
      // Wer wartet, bekommt nach dem ersten Fehlschlag „Nochmal versuchen“.
      retry: leaveToLoadRecovery,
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
