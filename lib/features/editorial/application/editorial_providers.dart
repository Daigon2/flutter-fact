/// Was die Redaktionsseite von außen braucht, was offen ist und was daran schon
/// getan ist (P141).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/story_work_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Server. Der Standard stellt keine Anfrage.
final editorialRepositoryProvider = Provider<EditorialRepository>(
  (ref) => unavailableEditorialRepository,
);

/// Das angemeldete Konto, `null` für einen Gast.
final editorialAccountProvider = Provider<String?>((ref) => null);

/// Die halbe Arbeit am Gerät.
final storyWorkStoreProvider = Provider<StoryWorkStore>(
  (ref) => InMemoryStoryWorkStore(),
);

/// Erzeugt die Kennungen der Entscheidungen.
final editorialOperationIdProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Die Uhr, für „wartet seit“.
final editorialClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Wie viel wartet, `null` ohne Rolle: dann steht im Profil nichts davon.
///
/// Der Server kennt keine Abfrage der eigenen Rolle (D92). Bis es sie gibt,
/// fragt die App je Konto und Start einmal nach der ältesten Geschichte. Das
/// Ausblenden ist Bequemlichkeit und kein Schutz.
// Der Typ der Familie liegt in `flutter_riverpod/misc.dart`.
// ignore: strict_top_level_inference
final editorialWaitingProvider =
    FutureProvider.family<EditorialWaiting?, String>((
      Ref ref,
      String account,
    ) async {
      final EditorialWaiting? waiting = await loadWithRecovery(
        ref,
        () => ref.watch(editorialRepositoryProvider).waiting(account),
      );
      if (waiting != null && ref.mounted) {
        refreshAfterAbsence(ref);
      }
      return waiting;
    }, retry: leaveToLoadRecovery);

/// Die offenen Geschichten, oder warum es keine zu sehen gibt.
final class OpenStories {
  /// Erzeugt sie.
  const OpenStories(this.stories, {this.refusal});

  /// Die älteste zuerst.
  final List<OpenStory> stories;

  /// Der Server lässt nicht, und daran ändert auch ein zweiter Versuch nichts.
  final EditorialFailureKind? refusal;
}

/// Alles, was für ein Konto offen ist.
// ignore: strict_top_level_inference
final openStoriesProvider = FutureProvider.autoDispose
    .family<OpenStories, String>((Ref ref, String account) async {
      refreshAfterAbsence(ref);
      final StoryWorks works = ref.read(storyWorksProvider.notifier);
      final OpenStories open = await loadWithRecovery(ref, () async {
        try {
          return OpenStories(
            await ref.watch(editorialRepositoryProvider).openStories(account),
          );
        } on EditorialFailure catch (failure) {
          if (failure.kind == EditorialFailureKind.notAllowed ||
              failure.kind == EditorialFailureKind.notAvailableYet) {
            return OpenStories(const <OpenStory>[], refusal: failure.kind);
          }
          rethrow;
        }
      });
      if (!ref.mounted) {
        return open;
      }
      if (open.refusal == null) {
        works.keepOnly(account, open.stories);
      }
      // Die Karte im Profil zählt sonst weiter, was hier schon weg ist, und
      // bliebe nach einer entzogenen Rolle stehen.
      ref.invalidate(editorialWaitingProvider(account));
      return open;
    }, retry: leaveToLoadRecovery);

/// Was an den offenen Geschichten schon getan ist, je Kennung.
final storyWorksProvider = NotifierProvider<StoryWorks, Map<String, StoryWork>>(
  StoryWorks.new,
);

/// Siehe [storyWorksProvider].
class StoryWorks extends Notifier<Map<String, StoryWork>> {
  @override
  Map<String, StoryWork> build() {
    final String? account = ref.watch(editorialAccountProvider);
    return account == null
        ? const <String, StoryWork>{}
        : ref.watch(storyWorkStoreProvider).read(account);
  }

  /// Die Arbeit an [story], leer wenn es keine gibt.
  StoryWork of(OpenStory story) => workOn(state, story);

  /// Ändert die Arbeit an [story] und legt sie ab.
  void update(OpenStory story, StoryWork Function(StoryWork work) change) =>
      _save(<String, StoryWork>{...state, story.id: change(of(story))});

  /// Vergisst die Arbeit an [storyId].
  void forget(String storyId) {
    if (state.containsKey(storyId)) {
      _save(<String, StoryWork>{...state}..remove(storyId));
    }
  }

  /// Behält nur, was zu einer der [stories] passt.
  void keepOnly(String account, List<OpenStory> stories) {
    if (ref.read(editorialAccountProvider) != account) {
      return;
    }
    final Map<String, StoryWork> kept = <String, StoryWork>{
      for (final OpenStory story in stories)
        if (state[story.id] case final StoryWork work
            when work.version == story.version)
          story.id: work,
    };
    if (kept.length != state.length) {
      _save(kept);
    }
  }

  void _save(Map<String, StoryWork> works) {
    final String? account = ref.read(editorialAccountProvider);
    if (account == null) {
      return;
    }
    state = works;
    reportDetached(
      ref.read(storyWorkStoreProvider).write(account, works),
      origin: 'editorial.work',
    );
  }
}

/// Die Arbeit an [story] aus [works], leer wenn es keine zu diesem Stand gibt.
StoryWork workOn(Map<String, StoryWork> works, OpenStory story) =>
    switch (works[story.id]) {
      final StoryWork work when work.version == story.version => work,
      _ => StoryWork(storyId: story.id, version: story.version),
    };
