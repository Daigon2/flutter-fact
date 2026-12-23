/// Was zu Ortsfragen am Gerät liegt (P130a). Auf dem Server liegt weder Frage
/// noch Antwort.
library;

import 'package:fact_app/features/place_questions/domain/place_question.dart';

/// So viele Entwürfe und so viele Antworten hebt das Gerät je Konto auf.
const int placeQuestionsKept = 20;

/// Eine angefangene oder offene Frage.
final class StoredPlaceQuestion {
  /// Erzeugt den Eintrag.
  const StoredPlaceQuestion({
    required this.factId,
    required this.text,
    this.sent,
  });

  /// Zu welcher Geschichte.
  final int factId;

  /// Was im Feld steht.
  final String text;

  /// Gesetzt, sobald sie hinausging und keine klare Antwort da ist. Dann wird
  /// genau das noch einmal geholt.
  final PlaceQuestion? sent;
}

/// Fragen und Antworten je Konto. `null` ist der Gast, er hat nur Entwürfe.
abstract interface class PlaceQuestionStore {
  /// Alle Entwürfe und offenen Fragen, der älteste zuerst.
  List<StoredPlaceQuestion> readQuestions(String? account);

  /// Ersetzt sie; leer entfernt sie.
  Future<void> writeQuestions(
    String? account,
    List<StoredPlaceQuestion> questions,
  );

  /// Die letzte Antwort je Geschichte, die älteste zuerst.
  List<PlaceAnswer> readAnswers(String account);

  /// Ersetzt sie.
  Future<void> writeAnswers(String account, List<PlaceAnswer> answers);
}

/// [questions] mit [question] am Ende, oder ohne sie, wenn sie leer ist.
///
/// Eine offene Frage fällt zuletzt weg: nur mit ihrer Kennung kommt die Antwort
/// noch.
List<StoredPlaceQuestion> withPlaceQuestion(
  List<StoredPlaceQuestion> questions,
  StoredPlaceQuestion question,
) {
  final List<StoredPlaceQuestion> next = <StoredPlaceQuestion>[
    for (final StoredPlaceQuestion other in questions)
      if (other.factId != question.factId) other,
    if (question.text.trim().isNotEmpty || question.sent != null) question,
  ];
  while (next.length > placeQuestionsKept) {
    final int oldest = next.indexWhere(
      (StoredPlaceQuestion q) => q.sent == null,
    );
    next.removeAt(oldest < 0 ? 0 : oldest);
  }
  return next;
}

/// [answers] mit [answer] am Ende, je Geschichte eine.
List<PlaceAnswer> withPlaceAnswer(
  List<PlaceAnswer> answers,
  PlaceAnswer answer,
) {
  final List<PlaceAnswer> next = <PlaceAnswer>[
    for (final PlaceAnswer other in answers)
      if (other.factId != answer.factId) other,
    answer,
  ];
  return next.length <= placeQuestionsKept
      ? next
      : next.sublist(next.length - placeQuestionsKept);
}

/// Im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryPlaceQuestionStore implements PlaceQuestionStore {
  final Map<String?, List<StoredPlaceQuestion>> _questions =
      <String?, List<StoredPlaceQuestion>>{};
  final Map<String, List<PlaceAnswer>> _answers = <String, List<PlaceAnswer>>{};

  @override
  List<StoredPlaceQuestion> readQuestions(String? account) =>
      _questions[account] ?? const <StoredPlaceQuestion>[];

  @override
  Future<void> writeQuestions(
    String? account,
    List<StoredPlaceQuestion> questions,
  ) async => _questions[account] = questions;

  @override
  List<PlaceAnswer> readAnswers(String account) =>
      _answers[account] ?? const <PlaceAnswer>[];

  @override
  Future<void> writeAnswers(String account, List<PlaceAnswer> answers) async =>
      _answers[account] = answers;
}
