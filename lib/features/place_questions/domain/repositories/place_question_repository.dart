import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';

/// Der Server-Vertrag für Ortsfragen (P130a).
///
/// Alle Methoden werfen [PlaceQuestionFailure]. Wer nach
/// [PlaceQuestionFailureKind.unclear] noch einmal sendet, nimmt dieselbe
/// Kennung.
abstract interface class PlaceQuestionRepository {
  /// Der Stand zu [factId], auch für Gäste.
  ///
  /// `null` fragt nur nach dem Konto, für die Einstellungen und den Kiosk.
  /// [PlaceQuestionStatus.isAvailable] heißt dann, dass es Ortsfragen
  /// überhaupt gibt.
  Future<PlaceQuestionStatus> status(int? factId);

  /// Stellt eine Frage. Dauert bis zu 40 Sekunden.
  Future<PlaceQuestionResult> ask(PlaceQuestion question);

  /// Gibt oder widerruft die Einwilligung zur Fassung [version]. Gilt für das
  /// Konto, also auf allen Geräten.
  ///
  /// Ist [version] überholt: [PlaceQuestionFailureKind.consentRequired].
  Future<void> setConsent(
    int version, {
    required bool given,
    required String operationId,
  });

  /// Meldet eine eigene Antwort. Frage und Antwort gehen dabei an uns.
  Future<void> report(
    PlaceAnswer answer,
    AnswerReportReason reason, {
    required String operationId,
    String? details,
  });
}

/// Der Standard, solange die Komposition keinen Adapter einsetzt: wie ein
/// Server ohne die Funktionen, und ohne eine einzige Anfrage.
const PlaceQuestionRepository unavailablePlaceQuestionRepository =
    _UnavailablePlaceQuestionRepository();

class _UnavailablePlaceQuestionRepository implements PlaceQuestionRepository {
  const _UnavailablePlaceQuestionRepository();

  static const PlaceQuestionFailure _failure = PlaceQuestionFailure(
    PlaceQuestionFailureKind.notAvailableYet,
    code: 'place_question_repository_not_configured',
  );

  @override
  Future<PlaceQuestionStatus> status(int? factId) async => throw _failure;

  @override
  Future<PlaceQuestionResult> ask(PlaceQuestion question) async =>
      throw _failure;

  @override
  Future<void> setConsent(
    int version, {
    required bool given,
    required String operationId,
  }) async => throw _failure;

  @override
  Future<void> report(
    PlaceAnswer answer,
    AnswerReportReason reason, {
    required String operationId,
    String? details,
  }) async => throw _failure;
}
