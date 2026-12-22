import 'dart:async';

import 'package:fact_app/features/moderation/domain/moderation.dart';

/// Merkt sich jede Anfrage und antwortet, wie der Test es einstellt.
class FakeModerationRepository implements ModerationRepository {
  /// Die Meldungen in Reihenfolge.
  final List<(ModerationTarget, ReportReason, String?)> reports =
      <(ModerationTarget, ReportReason, String?)>[];

  /// Die Blocks in Reihenfolge.
  final List<ModerationTarget> blocks = <ModerationTarget>[];

  /// Die Antwort auf eine Meldung.
  ReportOutcome outcome = ReportOutcome.reported;

  /// Wirft statt zu antworten, wenn gesetzt.
  ModerationFailure? failure;

  /// Hält die Antwort zurück, bis der Test sie freigibt.
  Completer<void>? gate;

  @override
  Future<ReportOutcome> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) async {
    reports.add((target, reason, details));
    await gate?.future;
    final ModerationFailure? failure = this.failure;
    if (failure != null) {
      throw failure;
    }
    return outcome;
  }

  @override
  Future<void> block(ModerationTarget target) async {
    blocks.add(target);
    await gate?.future;
    final ModerationFailure? failure = this.failure;
    if (failure != null) {
      throw failure;
    }
  }
}
