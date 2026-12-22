import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag. `bootstrap()` setzt den Supabase-Adapter ein.
final moderationRepositoryProvider = Provider<ModerationRepository>(
  (ref) => unavailableModerationRepository,
);

/// Ob ein Konto angemeldet ist. `moderation` darf `identity` nicht
/// importieren (Regel 10); die Komposition reicht nur diese Antwort hinein.
final moderationSignedInProvider = Provider<bool>((ref) => false);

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

/// Nicht geklappt, mit dem Grund für den Nutzer.
final class ModerationFailed extends ModerationResult {
  /// Erzeugt das Ergebnis.
  const ModerationFailed(this.kind);

  /// Was schiefging.
  final ModerationFailureKind kind;
}

/// Meldet und blockiert, eine Anfrage zur Zeit.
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
  @override
  bool build() => false;

  /// Meldet [target] mit [reason] und optionaler Begründung [details].
  Future<ModerationResult?> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) => _run(() async {
    final ReportOutcome outcome = await ref
        .read(moderationRepositoryProvider)
        .report(target, reason, details: details);
    return ReportDone(outcome);
  });

  /// Blockiert, wer hinter [target] steht.
  Future<ModerationResult?> block(ModerationTarget target) => _run(() async {
    await ref.read(moderationRepositoryProvider).block(target);
    return const BlockDone();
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
