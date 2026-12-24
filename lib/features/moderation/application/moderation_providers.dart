import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag. `bootstrap()` setzt den Supabase-Adapter ein.
final moderationRepositoryProvider = Provider<ModerationRepository>(
  (ref) => unavailableModerationRepository,
);

/// Die Kennung des angemeldeten Kontos, `null` für einen Gast. `moderation`
/// darf `identity` nicht importieren (Regel 10); die Komposition reicht nur
/// diese Antwort hinein.
final moderationAccountProvider = Provider<String?>((ref) => null);

/// Ob ein Konto angemeldet ist.
final moderationSignedInProvider = Provider<bool>(
  (ref) => ref.watch(moderationAccountProvider) != null,
);

/// Ob ein Block auch Kommentare ausblendet, die App also welche zeigt (P129).
/// Nur dann nennen die Sätze sie.
final moderationCoversCommentsProvider = Provider<bool>((ref) => false);

/// Lädt neu, was ein Block ausblendet. Fakten und Rangliste gehören anderen
/// Features, `bootstrap()` setzt deshalb die Verdrahtung ein.
final moderationReloadProvider = Provider<void Function(BlockScope)>(
  (ref) => (BlockScope scope) {},
);

/// Nimmt ein Foto auf diesem Handy weg, sobald es ausgeblendet ist oder beim
/// Melden schon weg war (P127, F14). Wo es zu sehen ist, weiß nur `lib/app/`.
final moderationPhotoGoneProvider = Provider<void Function(String photoId)>(
  (ref) => (String photoId) {},
);

/// Erzeugt die Kennung für das Aufheben.
final moderationOperationIdProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Die eigenen Blocks des Kontos im Schlüssel, neueste zuerst (P98).
///
/// Das Konto ist der Schlüssel und kein `ref.watch`: sonst zeigte Riverpod
/// nach einem Kontowechsel die Liste des vorigen Kontos, bis die neue da ist
/// (E-100).
final myBlocksProvider = FutureProvider.autoDispose
    .family<List<BlockedEntry>, String>(
      (ref, account) => loadWithRecovery(
        ref,
        () => ref.watch(moderationRepositoryProvider).myBlocks(),
      ),
      retry: leaveToLoadRecovery,
    );

/// Wie eine Meldung oder ein Block ausging.
sealed class ModerationResult {
  const ModerationResult();
}

/// Gemeldet, neu oder schon offen.
final class ReportDone extends ModerationResult {
  /// Erzeugt das Ergebnis.
  const ReportDone(this.outcome);

  /// Neu oder schon gemeldet.
  final ReportOutcome outcome;
}

/// Blockiert.
final class BlockDone extends ModerationResult {
  /// Erzeugt das Ergebnis.
  const BlockDone();
}

/// Der Block ist aufgehoben.
final class UnblockDone extends ModerationResult {
  /// Erzeugt das Ergebnis.
  const UnblockDone();
}

/// Nicht geklappt, mit dem Grund für den Nutzer.
final class ModerationFailed extends ModerationResult {
  /// Erzeugt das Ergebnis.
  const ModerationFailed(this.kind);

  /// Was schiefging.
  final ModerationFailureKind kind;
}

/// Meldet, blockiert und hebt auf, eine Anfrage zur Zeit.
///
/// Der Zustand sagt, ob gerade eine läuft; der Knopf ist dann gesperrt. Ein
/// zweiter Aufruf in dieser Zeit tut nichts und liefert `null`, damit ein
/// doppelter Tipp keine zweite Meldung schickt. Ohne Konto geht keine Anfrage
/// ins Netz.
///
/// Nicht `autoDispose`: der Bestätigungsdialog hält ihn nicht, und eine
/// laufende Anfrage darf ihren Zustand nicht verlieren.
final moderationProvider = NotifierProvider<ModerationNotifier, bool>(
  ModerationNotifier.new,
);

/// Siehe [moderationProvider].
class ModerationNotifier extends Notifier<bool> {
  /// Die Kennungen begonnener Aufhebungen je Block, bis der Server antwortet.
  final Map<String, String> _unblockOperations = <String, String>{};

  @override
  bool build() => false;

  /// Meldet [target] mit [reason] und optionaler Begründung [details].
  ///
  /// Ein ausgeblendetes Foto nimmt schon dieser Aufruf weg und nicht das Blatt:
  /// das kann jemand wegwischen, während die Meldung noch läuft.
  Future<ModerationResult?> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) => _run(() async {
    try {
      final ReportOutcome outcome = await ref
          .read(moderationRepositoryProvider)
          .report(target, reason, details: details);
      if (outcome == ReportOutcome.hidden) {
        _photoIsGone(target);
      }
      return ReportDone(outcome);
    } on ModerationFailure catch (failure) {
      if (failure.kind == ModerationFailureKind.targetGone) {
        _photoIsGone(target);
      }
      rethrow;
    }
  });

  void _photoIsGone(ModerationTarget target) {
    if (target case PhotoTarget(:final String photoId)) {
      ref.read(moderationPhotoGoneProvider)(photoId);
    }
  }

  /// Blockiert, wer hinter [target] steht.
  Future<ModerationResult?> block(ModerationTarget target) => _run(() async {
    await ref.read(moderationRepositoryProvider).block(target);
    // Die Liste kann in einem anderen Reiter noch offen sein.
    ref.invalidate(myBlocksProvider);
    return const BlockDone();
  });

  /// Hebt [entry] auf und lädt neu, was er ausgeblendet hat.
  ///
  /// Das Neuladen steht hier und nicht an der Seite: wer sie während der
  /// Anfrage verlässt, soll das Ausgeblendete trotzdem wieder sehen.
  Future<ModerationResult?> unblock(BlockedEntry entry) => _run(() async {
    final String operationId = _unblockOperations.putIfAbsent(
      entry.blockId,
      ref.read(moderationOperationIdProvider),
    );
    await ref
        .read(moderationRepositoryProvider)
        .unblock(entry.blockId, operationId: operationId);
    _unblockOperations.remove(entry.blockId);
    ref.invalidate(myBlocksProvider);
    ref.read(moderationReloadProvider)(entry.scope);
    return const UnblockDone();
  });

  Future<ModerationResult?> _run(
    Future<ModerationResult> Function() request,
  ) async {
    if (state) {
      return null;
    }
    if (!ref.read(moderationSignedInProvider)) {
      return const ModerationFailed(ModerationFailureKind.accountRequired);
    }
    state = true;
    try {
      return await request();
    } on ModerationFailure catch (failure) {
      return ModerationFailed(failure.kind);
    } catch (_) {
      return const ModerationFailed(ModerationFailureKind.unavailable);
    } finally {
      if (ref.mounted) {
        state = false;
      }
    }
  }
}
