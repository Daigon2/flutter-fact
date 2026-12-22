import 'dart:async';

import 'package:fact_app/features/moderation/domain/moderation.dart';

/// Merkt sich jede Anfrage und antwortet, wie der Test es einstellt.
class FakeModerationRepository implements ModerationRepository {
  /// Die Meldungen in Reihenfolge.
  final List<(ModerationTarget, ReportReason, String?)> reports =
      <(ModerationTarget, ReportReason, String?)>[];

  /// Die Blocks in Reihenfolge.
  final List<ModerationTarget> blocks = <ModerationTarget>[];

  /// Was [myBlocks] liefert. [unblock] nimmt den Eintrag heraus.
  List<BlockedEntry> blocked = <BlockedEntry>[];

  /// Wie oft die Liste geladen wurde.
  int listCalls = 0;

  /// Die Aufhebungen in Reihenfolge, als Block und Kennung.
  final List<(String, String)> unblocks = <(String, String)>[];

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

  @override
  Future<List<BlockedEntry>> myBlocks() async {
    listCalls++;
    await gate?.future;
    final ModerationFailure? failure = this.failure;
    if (failure != null) {
      throw failure;
    }
    return List<BlockedEntry>.of(blocked);
  }

  @override
  Future<void> unblock(String blockId, {required String operationId}) async {
    unblocks.add((blockId, operationId));
    await gate?.future;
    final ModerationFailure? failure = this.failure;
    if (failure != null) {
      throw failure;
    }
    blocked = blocked.where((BlockedEntry e) => e.blockId != blockId).toList();
  }
}
