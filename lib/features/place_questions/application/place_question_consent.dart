import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_status.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Schalter „Ortsfragen an die KI erlauben“ und was damit geschieht.
final class PlaceQuestionConsent {
  /// Erzeugt den Stand.
  const PlaceQuestionConsent({
    this.status,
    this.isSaving = false,
    this.failure,
  });

  /// Der Stand des Kontos. `null`, solange er unbekannt ist.
  final PlaceQuestionStatus? status;

  /// Ob gerade gespeichert wird.
  final bool isSaving;

  /// Warum es keinen Stand gibt oder das Speichern nicht ging.
  final PlaceQuestionFailureKind? failure;

  /// Ob die Einwilligung gilt.
  bool get isGiven => status?.hasConsent ?? false;

  /// Ob diese App den Text zur geltenden Fassung kennt.
  bool get isKnownVersion => status?.consentVersion == knownConsentVersion;
}

/// Die Einwilligung eines Kontos, für die Einstellungen.
final placeQuestionConsentProvider = NotifierProvider.autoDispose
    .family<PlaceQuestionConsentNotifier, PlaceQuestionConsent, String>(
      PlaceQuestionConsentNotifier.new,
    );

/// Siehe [placeQuestionConsentProvider].
class PlaceQuestionConsentNotifier extends Notifier<PlaceQuestionConsent> {
  /// Erzeugt den Notifier.
  PlaceQuestionConsentNotifier(this.account);

  /// Das Konto.
  final String account;

  @override
  PlaceQuestionConsent build() {
    final provider = placeQuestionStatusProvider((
      account: account,
      factId: null,
    ));
    ref.listen(provider, (_, PlaceQuestionStatusView view) {
      state = PlaceQuestionConsent(
        status: view.status,
        failure: view.failure,
        isSaving: state.isSaving,
      );
    });
    final PlaceQuestionStatusView view = ref.read(provider);
    return PlaceQuestionConsent(status: view.status, failure: view.failure);
  }

  /// Erteilt oder widerruft sie.
  Future<void> change({required bool given}) async {
    final PlaceQuestionStatus? status = state.status;
    if (status == null ||
        state.isSaving ||
        (given && !state.isKnownVersion) ||
        ref.read(placeQuestionAccountProvider) != account) {
      return;
    }
    state = PlaceQuestionConsent(status: status, isSaving: true);
    PlaceQuestionFailureKind? failed;
    try {
      await savePlaceQuestionConsent(ref, status.consentVersion, given: given);
      if (ref.mounted) {
        await ref
            .read(
              placeQuestionStatusProvider((
                account: account,
                factId: null,
              )).notifier,
            )
            .reload();
      }
    } on PlaceQuestionFailure catch (failure) {
      failed = failure.kind;
    }
    if (ref.mounted) {
      state = PlaceQuestionConsent(status: state.status, failure: failed);
    }
  }
}

/// Speichert die Einwilligung und lässt jeden offenen Stand neu laden.
///
/// Geht die Antwort verloren, setzt der nächste Versuch einfach dasselbe noch
/// einmal, die Kennung darf also jedes Mal neu sein.
Future<void> savePlaceQuestionConsent(
  Ref ref,
  int version, {
  required bool given,
}) async {
  await ref
      .read(placeQuestionRepositoryProvider)
      .setConsent(
        version,
        given: given,
        operationId: ref.read(placeQuestionOperationIdProvider)(),
      );
  if (ref.mounted) {
    ref.read(placeQuestionReloadsProvider.notifier).request();
  }
}
