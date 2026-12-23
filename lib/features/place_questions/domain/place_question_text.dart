/// Aufräumen und Zählen einer Ortsfrage (P130a).
///
/// `place_question.ts` in `supabase/functions/ask-place` rechnet verbindlich
/// dasselbe.
library;

/// Kürzer ist keine Frage.
const int placeQuestionMinLength = 3;

/// Höchstlänge in Codepunkten, nach dem Aufräumen.
const int placeQuestionMaxLength = 300;

/// Ab hier zeigt das Feld, wie viele Zeichen es schon sind.
const int placeQuestionCounterFrom = 250;

/// So viel nimmt der Server von der Antwort davor.
const int previousAnswerMaxLength = 1200;

/// Eine Zeile ohne unsichtbare Zeichen.
///
/// U+200D bleibt nur in einem zusammengesetzten Emoji stehen.
String cleanPlaceQuestion(String raw) => _wellFormed(raw)
    .replaceAll(RegExp(r'\s+', unicode: true), ' ')
    .replaceAll(_looseJoiner, '')
    .replaceAll(_invisible, '')
    .trim();

/// Die Länge, die der Server zählt.
int placeQuestionLength(String raw) => cleanPlaceQuestion(raw).runes.length;

/// Ob [raw] hinausgehen kann.
bool canAskPlaceQuestion(String raw) {
  final int length = placeQuestionLength(raw);
  return length >= placeQuestionMinLength && length <= placeQuestionMaxLength;
}

/// Ein halbes Zeichen, etwa aus einer kaputten Zwischenablage, lehnt der Server
/// ab. In JSON ginge es sonst durch (E-490).
String _wellFormed(String raw) => String.fromCharCodes(
  raw.runes.where((int rune) => rune < 0xd800 || rune > 0xdfff),
);

final RegExp _looseJoiner = RegExp(
  r'(?<!\p{Extended_Pictographic}\p{M}*|\p{Emoji_Modifier})\u200d'
  r'|\u200d(?!\p{Extended_Pictographic})',
  unicode: true,
);

final RegExp _invisible = RegExp(
  r'(?![\u200d\ufe0f])[\p{Cc}\p{Cf}\p{Co}\p{Cn}\p{Default_Ignorable_Code_Point}]',
  unicode: true,
);
