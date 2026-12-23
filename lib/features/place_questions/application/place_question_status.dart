import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die App über den Stand weiß.
final class PlaceQuestionStatusView {
  /// Erzeugt die Sicht.
  const PlaceQuestionStatusView({this.status, this.failure});

  /// Der letzte bekannte Stand. Bleibt stehen, wenn ein Neuladen scheitert.
  final PlaceQuestionStatus? status;

  /// Warum es keinen gibt. `null` auch, solange der erste lädt.
  final PlaceQuestionFailureKind? failure;
}

/// Der Stand zu einer Geschichte, wie ihn der Server zuletzt nannte. Ohne
/// Geschichte nur der des Kontos.
final placeQuestionStatusProvider = NotifierProvider.autoDispose
    .family<
      PlaceQuestionStatusNotifier,
      PlaceQuestionStatusView,
      ({String? account, int? factId})
    >(PlaceQuestionStatusNotifier.new);

/// Siehe [placeQuestionStatusProvider].
class PlaceQuestionStatusNotifier extends Notifier<PlaceQuestionStatusView> {
  /// Erzeugt den Notifier.
  PlaceQuestionStatusNotifier(this.key);

  /// Konto und Geschichte.
  final ({String? account, int? factId}) key;

  /// Der wievielte Stand kommt. Nur der letzte zählt.
  int _turn = 0;

  DateTime? _hiddenSince;

  @override
  PlaceQuestionStatusView build() {
    ref
      ..listen(placeQuestionReloadsProvider, (_, _) => unawaited(reload()))
      ..listen(placeQuestionCollectionSyncingProvider, (
        bool? before,
        bool now,
      ) {
        if ((before ?? false) && !now && state.status?.isCollected == false) {
          unawaited(reload());
        }
      })
      ..listen(appForegroundProvider, (_, bool isShown) {
        final DateTime now = ref.read(placeQuestionClockProvider)();
        final DateTime? since = _hiddenSince;
        _hiddenSince = isShown ? null : now;
        if (isShown &&
            since != null &&
            now.difference(since) > placeQuestionsStaleAfter) {
          unawaited(reload());
        }
      });
    unawaited(Future<void>.microtask(reload));
    return const PlaceQuestionStatusView();
  }

  /// Fragt den Server.
  Future<void> reload() async {
    // Nach einem Kontowechsel spräche der Port schon für das neue Konto.
    if (!ref.mounted || ref.read(placeQuestionAccountProvider) != key.account) {
      return;
    }
    final int turn = ++_turn;
    try {
      final PlaceQuestionStatus status = await ref
          .read(placeQuestionRepositoryProvider)
          .status(key.factId);
      if (ref.mounted && turn == _turn) {
        state = PlaceQuestionStatusView(status: status);
      }
    } on PlaceQuestionFailure catch (failure) {
      if (ref.mounted &&
          turn == _turn &&
          (state.status == null ||
              failure.kind == PlaceQuestionFailureKind.notAvailableYet)) {
        state = PlaceQuestionStatusView(failure: failure.kind);
      }
    }
  }

  /// Übernimmt den Stand aus einer Antwort. Was noch lädt, ist älter.
  void apply(PlaceQuestionStatus status) {
    _turn++;
    state = PlaceQuestionStatusView(status: status);
  }
}
