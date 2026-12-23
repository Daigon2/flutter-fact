/// Warum etwas mit einer Ortsfrage nicht ging (P130).
library;

/// Der Grund. [wireName] ist das Kürzel von `ask-place`.
enum PlaceQuestionFailureKind {
  /// Ohne Konto geht es nicht, oder die Sitzung ist abgelaufen.
  signInRequired('sign_in_required'),

  /// Keine Einwilligung, oder nur zu einer alten Fassung.
  consentRequired('consent_required'),

  /// Der Server kennt die Geschichte nicht als gesammelt.
  notCollected('not_collected'),

  /// Es gibt kein gültiges Ortsblatt mehr.
  noSheet('no_sheet'),

  /// Der Vorrat ist leer.
  noQuestionsLeft('no_questions_left'),

  /// Der Server beantwortet genau diese Frage gerade noch.
  stillRunning('still_running'),

  /// Die Frage ist beantwortet und die Antwort schon zweimal geholt.
  alreadyAnswered('already_answered'),

  /// Zu viele Versuche.
  limitReached('limit_reached'),

  /// Gerade kann niemand fragen.
  paused('paused'),

  /// Der Anbieter ist gestört. Die Frage zählt nicht.
  upstreamDown('upstream_down'),

  /// So nimmt der Server die Anfrage nicht an.
  invalid('invalid_request'),

  /// Schon gemeldet.
  alreadyReported(''),

  /// Kein Netz. Es ist nichts angekommen.
  offline(''),

  /// Die Antwort fehlt. Vielleicht ist die Frage angekommen.
  unclear(''),

  /// Die Funktionen fehlen auf dem Server.
  notAvailableYet(''),

  /// Ein Grund, den diese App nicht kennt. Er kam vom Server, die Frage ist
  /// also nicht beantwortet.
  unexpected('');

  const PlaceQuestionFailureKind(this.wireName);

  /// Der Name im Vertrag, leer ohne.
  final String wireName;

  /// Der Grund zu [code], [unexpected] bei einem unbekannten.
  static PlaceQuestionFailureKind ofCode(Object? code) => values.firstWhere(
    (PlaceQuestionFailureKind kind) =>
        kind.wireName.isNotEmpty && kind.wireName == code,
    orElse: () => unexpected,
  );
}

/// Ein Aufruf ging nicht.
final class PlaceQuestionFailure implements Exception {
  /// Erzeugt den Fehler.
  const PlaceQuestionFailure(this.kind, {this.retryAfter, this.code = ''});

  /// Warum.
  final PlaceQuestionFailureKind kind;

  /// Nach welcher Zeit es wieder geht, bei
  /// [PlaceQuestionFailureKind.limitReached].
  final Duration? retryAfter;

  /// Ein kurzer Code für das Protokoll, nie die Frage.
  final String code;

  @override
  String toString() => 'PlaceQuestionFailure(${kind.name} $code)';
}
