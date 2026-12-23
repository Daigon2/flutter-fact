/// Der eigene Name an einer erschienenen Geschichte (P111).
library;

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show KeepAliveLink, NotifierProviderFamily, ProviderFamily;

/// Der eigene Benutzername. Geladen und `null` heißt, das Konto hat keinen, und
/// dann gibt es auch nichts zu zeigen. `lib/app/creator/` setzt ihn aus
/// `identity` ein.
final creatorUsernameProvider = Provider.autoDispose<AsyncValue<String?>>(
  (ref) => const AsyncLoading<String?>(),
);

/// Warum die letzte Änderung nicht durch ist.
enum StoryNameTrouble {
  /// Keine Antwort. Vielleicht kam sie trotzdem an.
  unsure,

  /// Der Server wollte nicht. Es gilt, was vorher galt.
  refused,
}

/// Wo der Schalter steht.
final class StoryNameChoice {
  /// Erzeugt den Stand.
  const StoryNameChoice({
    required this.isShown,
    this.isSaving = false,
    this.trouble,
  });

  /// Ob der Name dabeisteht oder dabeistehen soll.
  final bool isShown;

  /// Ob gerade ein Befehl unterwegs ist.
  final bool isSaving;

  /// Was schiefging, `null` wenn nichts.
  final StoryNameTrouble? trouble;

  @override
  bool operator ==(Object other) =>
      other is StoryNameChoice &&
      other.isShown == isShown &&
      other.isSaving == isSaving &&
      other.trouble == trouble;

  @override
  int get hashCode => Object.hash(isShown, isSaving, trouble);

  @override
  String toString() => 'StoryNameChoice($isShown, $isSaving, $trouble)';
}

/// Die Kennungen ohne Antwort, je Geschichte. Sie überleben die Seite, denn der
/// Befehl ist vielleicht noch unterwegs, wenn sie zugeht.
final _openNameOperationsProvider =
    Provider<Map<({String account, String id}), String>>(
      (ref) => <({String account, String id}), String>{},
    );

/// Der Schalter an der eigenen Geschichte.
final NotifierProviderFamily<
  StoryNameNotifier,
  StoryNameChoice,
  ({String account, String id})
>
storyNameProvider = NotifierProvider.autoDispose
    .family<StoryNameNotifier, StoryNameChoice, ({String account, String id})>(
      StoryNameNotifier.new,
    );

/// Ob an der erschienenen Geschichte kein Name steht, obwohl der Schalter an ist
/// (E-313): der Benutzername ist inzwischen gesperrt.
///
/// Gefragt wird der Fakt selbst, denn `get_my_submission` nennt nur die Wahl.
/// `public.facts.author_name` ist genau das, was andere lesen. Solange die
/// Antwort fehlt oder ein Befehl offen ist, gilt nein.
final ProviderFamily<bool, ({String account, String id})>
storyNameHiddenProvider = Provider.autoDispose
    .family<bool, ({String account, String id})>((ref, key) {
      final StoryNameChoice choice = ref.watch(storyNameProvider(key));
      final int? factId = ref.watch(myStoryProvider(key)).value?.factId;
      if (!choice.isShown ||
          choice.isSaving ||
          choice.trouble != null ||
          factId == null) {
        return false;
      }
      return switch (ref.watch(fetchedFactProvider(FactId(factId)))) {
        AsyncData<Fact?>(value: final Fact fact, isLoading: false) =>
          fact.authorName == null,
        _ => false,
      };
    });

/// Besitzer von [storyNameProvider].
///
/// Bleibt die Antwort aus, steht der Schalter weiter auf dem Wunsch, und noch
/// einmal schickt dieselbe Kennung: der Server antwortet dann aus seinem Beleg.
///
/// Auch wer sich inzwischen anders entscheidet, schickt zuerst die offene
/// Kennung. Der Server führt jede nur einmal aus und prüft keine Reihenfolge
/// (`set_story_author_name`): mit einer neuen Kennung könnte ein verspätetes
/// „an“ nach dem bestätigten „aus“ ankommen und den Namen wieder zeigen. So hat
/// entweder die neue Wahl die Kennung belegt, und das alte „an“ prallt ab, oder
/// der Server lehnt ab (`22023`), weil das alte schon da war. Dann folgt die neue
/// Wahl mit einer frischen.
class StoryNameNotifier extends Notifier<StoryNameChoice> {
  /// Für die Einreichung [_key].
  StoryNameNotifier(this._key);

  final ({String account, String id}) _key;

  late bool _confirmed;

  @override
  StoryNameChoice build() {
    ref.listen(myStoryProvider(_key), (_, AsyncValue<MyStory> story) {
      // Beim Nachladen steht hier noch einmal der alte Wert.
      if (story case AsyncData<MyStory>(
        :final MyStory value,
        isLoading: false,
      )) {
        _adopt(isShown: value.showsAuthorName);
      }
    });
    _confirmed =
        ref.read(myStoryProvider(_key)).value?.showsAuthorName ?? false;
    return StoryNameChoice(isShown: _confirmed);
  }

  /// Der Server sagt, was gilt. Was gerade unterwegs ist, geht vor.
  void _adopt({required bool isShown}) {
    if (state.isSaving) {
      return;
    }
    _confirmed = isShown;
    if (state.isShown != isShown) {
      state = StoryNameChoice(isShown: isShown);
    }
  }

  /// Stellt den Namen am Fakt [factId] auf [isShown].
  Future<void> choose({required int factId, required bool isShown}) async {
    if (state.isSaving ||
        (isShown == state.isShown &&
            state.trouble != StoryNameTrouble.unsure)) {
      return;
    }
    // Wer die Seite gleich wieder verlässt, soll den Namen trotzdem überall
    // richtig sehen.
    final KeepAliveLink link = ref.keepAlive();
    final Map<({String account, String id}), String> open = ref.read(
      _openNameOperationsProvider,
    );
    final String? unanswered = open[_key];
    state = StoryNameChoice(isShown: isShown, isSaving: true);
    try {
      bool confirmed;
      try {
        confirmed = await _send(
          factId,
          open[_key] ??= ref.read(creatorOperationIdProvider)(),
          isShown: isShown,
        );
      } on SubmissionFailure catch (failure) {
        if (unanswered == null ||
            failure.kind != SubmissionFailureKind.invalid) {
          rethrow;
        }
        // Die offene Kennung gehört schon der früheren Wahl.
        confirmed = await _send(
          factId,
          open[_key] = ref.read(creatorOperationIdProvider)(),
          isShown: isShown,
        );
      }
      open.remove(_key);
      if (!ref.mounted) {
        return;
      }
      _confirmed = confirmed;
      state = StoryNameChoice(isShown: confirmed);
      ref
        ..invalidate(allFactsProvider)
        ..invalidate(fetchedFactProvider)
        ..invalidate(myArchivedFactsProvider);
      if (unanswered != null) {
        // Vielleicht war das nur der Beleg von vorhin.
        ref.invalidate(myStoryProvider(_key));
      }
    } on SubmissionFailure catch (failure) {
      // Eine Ablehnung verbraucht die Kennung nicht. War mit ihr noch etwas
      // unterwegs, kann es weiterhin ankommen, und die App weiß so wenig wie
      // vorher.
      final bool isUnsure =
          failure.kind == SubmissionFailureKind.unavailable ||
          (unanswered != null && open[_key] == unanswered);
      if (!isUnsure) {
        open.remove(_key);
      }
      if (!ref.mounted) {
        return;
      }
      if (isUnsure) {
        state = StoryNameChoice(
          isShown: isShown,
          trouble: StoryNameTrouble.unsure,
        );
      } else {
        state = StoryNameChoice(
          isShown: _confirmed,
          trouble: StoryNameTrouble.refused,
        );
        // Was zuletzt galt, muss nicht mehr stimmen, siehe [_adopt].
        ref.invalidate(myStoryProvider(_key));
      }
    } finally {
      link.close();
    }
  }

  Future<bool> _send(int factId, String operation, {required bool isShown}) =>
      ref
          .read(submissionRepositoryProvider)
          .setAuthorName(
            _key.account,
            factId: factId,
            isShown: isShown,
            operation: operation,
          );
}
