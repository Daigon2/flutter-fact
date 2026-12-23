/// Ortsfragen: eine KI antwortet aus unseren geprüften Texten (P130).
library;

/// Was der Server zu einer Geschichte und einem Konto sagt.
final class PlaceQuestionStatus {
  /// Erzeugt den Stand.
  const PlaceQuestionStatus({
    required this.isAvailable,
    required this.isPaused,
    required this.consentVersion,
    required this.hasConsent,
    required this.isCollected,
    this.freeLeft = 0,
    this.extraLeft = 0,
    this.renewsAt,
    this.packsLeft = 0,
  });

  /// Ob es zu dieser Geschichte ein gültiges Ortsblatt gibt.
  final bool isAvailable;

  /// Ob gerade niemand fragen kann: abgeschaltet, Budget leer oder Anbieter
  /// gestört.
  final bool isPaused;

  /// Welche Fassung der Einwilligung gilt.
  final int consentVersion;

  /// Ob das Konto [consentVersion] zugestimmt hat.
  final bool hasConsent;

  /// Ob der Server die Geschichte in der Sammlung des Kontos kennt.
  final bool isCollected;

  /// Freie Fragen, die diese Woche übrig sind.
  final int freeLeft;

  /// Gekaufte Fragen, die übrig sind. Sie verfallen nicht.
  final int extraLeft;

  /// Wann es neue freie gibt. `null` für einen Gast.
  final DateTime? renewsAt;

  /// Wie viele Pakete das Konto diese Woche noch kaufen kann. Null auch, wenn
  /// der Kiosk keine verkauft.
  final int packsLeft;

  /// Alle übrigen Fragen.
  int get questionsLeft => freeLeft + extraLeft;
}

/// Frage und Antwort davor. Der Server nimmt sie als Text der Person, nicht
/// als etwas, das er selbst gesagt hat.
typedef PreviousPair = ({String question, String answer});

/// Was hinausgeht.
final class PlaceQuestion {
  /// Erzeugt die Frage.
  const PlaceQuestion({
    required this.factId,
    required this.text,
    required this.languageCode,
    required this.operationId,
    this.previous,
  });

  /// Zu welcher Geschichte.
  final int factId;

  /// Die Frage, schon aufgeräumt.
  final String text;

  /// In welcher Sprache die Antwort kommt.
  final String languageCode;

  /// Dieselbe Kennung holt eine verlorene Antwort noch einmal, ohne dass sie
  /// ein zweites Mal zählt.
  final String operationId;

  /// Bei einer Rückfrage das Paar davor.
  final PreviousPair? previous;
}

/// Eine Stelle unserer Texte, aus der die Antwort stammt.
final class AnswerSource {
  /// Erzeugt die Quelle.
  const AnswerSource({
    required this.isSheet,
    required this.heading,
    required this.languageCode,
    this.name,
    this.link,
  });

  /// Ob sie im Ortsblatt steht, sonst in der Geschichte selbst.
  final bool isSheet;

  /// Der Abschnitt, in seiner eigenen Sprache.
  final String heading;

  /// Die Sprache von [heading].
  final String languageCode;

  /// Woher der Abschnitt stammt, wenn wir es wissen.
  final String? name;

  /// Der Weg dorthin, immer `https`.
  final Uri? link;
}

/// Eine Antwort, Satz für Satz belegt.
final class PlaceAnswer {
  /// Erzeugt die Antwort.
  const PlaceAnswer({
    required this.factId,
    required this.questionId,
    required this.question,
    required this.text,
    required this.languageCode,
    required this.sources,
    this.isReported = false,
  });

  /// Zu welcher Geschichte.
  final int factId;

  /// Die Kennung der Frage. Mit ihr meldet man die Antwort.
  final String questionId;

  /// Die Frage dazu.
  final String question;

  /// Die Antwort.
  final String text;

  /// Ihre Sprache.
  final String languageCode;

  /// Jede Quelle einmal, in der Reihenfolge des Texts.
  final List<AnswerSource> sources;

  /// Ob sie von diesem Gerät aus schon gemeldet ist.
  final bool isReported;

  /// Dieselbe Antwort, gemeldet.
  PlaceAnswer reported() => PlaceAnswer(
    factId: factId,
    questionId: questionId,
    question: question,
    text: text,
    languageCode: languageCode,
    sources: sources,
    isReported: true,
  );
}

/// Wie eine Frage ausging.
final class PlaceQuestionResult {
  /// Erzeugt das Ergebnis.
  const PlaceQuestionResult({this.answer, this.status});

  /// `null`, wenn in unseren Texten nichts dazu steht. Das zählt nicht.
  final PlaceAnswer? answer;

  /// Der Stand danach. `null`, wenn der Server ihn nicht mitgab.
  final PlaceQuestionStatus? status;
}

/// Warum jemand eine Antwort meldet.
enum AnswerReportReason {
  /// Es stimmt nicht.
  untrue('untrue'),

  /// Es steht so nicht in der Quelle.
  notInSource('source_mismatch'),

  /// Beleidigend oder sonst unpassend.
  inappropriate('inappropriate'),

  /// Etwas anderes.
  other('other');

  const AnswerReportReason(this.wireName);

  /// Der Name im Vertrag.
  final String wireName;
}

/// Höchstlänge der Notiz zu einer Meldung, in Codepunkten.
const int answerReportDetailsMaxLength = 500;
