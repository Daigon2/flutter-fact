/// Der eigene Name an einer erschienenen Geschichte (P111).
library;

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show KeepAliveLink, NotifierProviderFamily;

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

/// Besitzer von [storyNameProvider].
///
/// Bleibt die Antwort aus, steht der Schalter weiter auf dem Wunsch, und noch
/// einmal schickt dieselbe Kennung: der Server antwortet dann aus seinem Beleg.
/// Wer sich inzwischen anders entscheidet, bekommt eine neue. Die alte darf nie
/// wiederkommen, sonst bestätigte der Beleg etwas, das längst überholt ist.
class StoryNameNotifier extends Notifier<StoryNameChoice> {
  /// Für die Einreichung [_key].
  StoryNameNotifier(this._key);

  final ({String account, String id}) _key;

  late bool _confirmed;
  ({bool isShown, String operation})? _open;

  @override
  StoryNameChoice build() {
    _open = null;
    _confirmed =
        ref.watch(
          myStoryProvider(
            _key,
          ).select((AsyncValue<MyStory> story) => story.value?.showsAuthorName),
        ) ??
        false;
    return StoryNameChoice(isShown: _confirmed);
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
    final String operation = switch (_open) {
      (isShown: final bool wish, operation: final String same)
          when wish == isShown =>
        same,
      _ => ref.read(creatorOperationIdProvider)(),
    };
    _open = (isShown: isShown, operation: operation);
    state = StoryNameChoice(isShown: isShown, isSaving: true);
    try {
      final bool confirmed = await ref
          .read(submissionRepositoryProvider)
          .setAuthorName(
            _key.account,
            factId: factId,
            isShown: isShown,
            operation: operation,
          );
      if (!ref.mounted) {
        return;
      }
      _open = null;
      _confirmed = confirmed;
      state = StoryNameChoice(isShown: confirmed);
      ref
        ..invalidate(allFactsProvider)
        ..invalidate(fetchedFactProvider)
        ..invalidate(myArchivedFactsProvider);
    } on SubmissionFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      if (failure.kind == SubmissionFailureKind.unavailable) {
        state = StoryNameChoice(
          isShown: isShown,
          trouble: StoryNameTrouble.unsure,
        );
      } else {
        _open = null;
        state = StoryNameChoice(
          isShown: _confirmed,
          trouble: StoryNameTrouble.refused,
        );
      }
    } finally {
      link.close();
    }
  }
}
