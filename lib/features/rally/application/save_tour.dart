/// „Tour speichern“ (T143): aus der beendeten schnellen Runde ein eigener Plan.
library;

import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;

/// Wie weit das Speichern ist.
final class SaveTour {
  /// Erzeugt den Stand.
  const SaveTour({this.phase = SendingPhase.idle, this.saved, this.failure});

  /// Ist gerade etwas unterwegs?
  final SendingPhase phase;

  /// Der neue Plan.
  final PlanId? saved;

  /// Warum es nicht ging.
  final RallyFailure? failure;
}

/// Das Speichern je Runde. Es bleibt, solange die App läuft: Wer zwischendurch
/// eine Station ansieht, soll danach keine zweite Kopie anlegen.
final NotifierProviderFamily<SaveTourNotifier, SaveTour, RoundId>
saveTourProvider = NotifierProvider.family<SaveTourNotifier, SaveTour, RoundId>(
  SaveTourNotifier.new,
);

/// Führt [saveTourProvider].
class SaveTourNotifier extends Notifier<SaveTour> {
  /// Für [round].
  SaveTourNotifier(this.round);

  /// Die beendete Runde.
  final RoundId round;

  late RoundSending _sending;

  @override
  SaveTour build() {
    // Ein anderes Konto hat andere Pläne.
    ref.watch(roundAccountProvider);
    _sending = RoundSending(
      () => state = SaveTour(phase: _sending.phase, failure: state.failure),
    );
    ref.onDispose(_sending.dispose);
    return const SaveTour();
  }

  /// Speichert als [title].
  Future<void> save({
    required String title,
    required String languageCode,
  }) async {
    if (state.saved != null || state.phase == SendingPhase.sending) {
      return;
    }
    final RallyPlans plans = ref.read(rallyPlansProvider);
    final RoundSending sending = _sending;
    state = SaveTour(phase: state.phase);
    try {
      final SavedPlan? saved = await sending.run(
        round,
        (String operationId) => plans.createFromRound(
          round,
          operationId,
          title: title,
          languageCode: languageCode,
        ),
      );
      if (saved != null && ref.mounted && identical(sending, _sending)) {
        state = SaveTour(saved: saved.id);
        ref.invalidate(allPlansProvider);
      }
    } on RallyFailure catch (failure) {
      if (ref.mounted && identical(sending, _sending)) {
        state = SaveTour(failure: failure);
      }
    }
  }
}
