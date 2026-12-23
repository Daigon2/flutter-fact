/// Aufräumen und Prüfen eines Kommentartexts (P129b).
///
/// Der Server rechnet verbindlich dasselbe und dazu NFC. Beide laufen gegen
/// `test/features/comments/domain/comment_text_examples.json`.
library;

/// Höchstlänge in Codepunkten, nach dem Aufräumen.
const int commentMaxLength = 500;

/// Ab hier zeigt das Feld, wie viele Zeichen es schon sind.
const int commentCounterFrom = 400;

/// Warum ein Text nicht hinausgeht.
enum CommentTextIssue {
  /// Es bleibt kein sichtbares Zeichen übrig.
  empty,

  /// Mehr als [commentMaxLength] Codepunkte.
  tooLong,

  /// Ein Link steht darin.
  link,
}

/// Zeilenenden vereinheitlicht, Steuerzeichen und unsichtbare Zeichen weg,
/// höchstens eine Leerzeile am Stück, Ränder ab.
///
/// U+200D bleibt stehen, sonst zerfallen zusammengesetzte Emojis.
String cleanCommentText(String raw) => raw
    .replaceAll(RegExp('\r\n|\r|\u2028|\u2029'), '\n')
    .replaceAll('\t', ' ')
    .replaceAll(_dropped, '')
    .replaceAll(_blankLines, '\n\n')
    .trim();

/// Die Länge, die der Server zählt: Codepunkte nach dem Aufräumen.
int commentLength(String raw) => cleanCommentText(raw).runes.length;

/// Was gegen [raw] spricht, `null`, wenn nichts.
CommentTextIssue? checkCommentText(String raw) {
  final String text = cleanCommentText(raw);
  if (text.replaceAll(_invisible, '').isEmpty) {
    return CommentTextIssue.empty;
  }
  if (text.runes.length > commentMaxLength) {
    return CommentTextIssue.tooLong;
  }
  return _hasLink(text) ? CommentTextIssue.link : null;
}

/// Nur, was sicher ein Link ist. „St.Peter“ und „fertig.Da“ gehen durch, und
/// eine Mailadresse geht in die Prüfung statt zurück.
bool _hasLink(String text) =>
    _scheme.hasMatch(text) ||
    _domain.hasMatch(text.replaceAll(RegExp(r'\S+@\S+'), ' '));

final RegExp _dropped = RegExp(
  '[\u0000-\u0009\u000b-\u001f\u007f-\u009f'
  '\u200b\u2060\ufeff\u202a-\u202e\u2066-\u2069]',
);

final RegExp _blankLines = RegExp(r'\n[^\S\n]*\n\s*\n|\n[^\S\n]+\n');

/// Zeichen, die für sich allein nichts zeigen.
final RegExp _invisible = RegExp(
  '[\\s\u00ad\u034f\u115f\u1160\u17b4\u17b5\u200c-\u200f'
  '\u3164\uffa0\ufe00-\ufe0f]',
);

final RegExp _scheme = RegExp(r'https?://|(?<!\w)www\.', caseSensitive: false);

final RegExp _domain = RegExp(
  r'(?<![\p{L}\p{N}])[a-zäöüß0-9][a-zäöüß0-9.-]*'
  r'\.(?:com|net|org|info|eu|de|app|shop|io)(?![\p{L}\p{N}-])',
  unicode: true,
);
