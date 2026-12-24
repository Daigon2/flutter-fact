/// Der Text für die eigene Übersetzer-App und der Weg zurück (J215).
///
/// Titel, Text und Quelle gehen in einem Stück hinaus, dazwischen je eine Zeile
/// mit einer Zahl in Klammern. Übersetzer lassen Zahlen stehen, Wörter nicht.
library;

/// Was in der Zwischenablage stand.
typedef PastedTranslation = ({
  String title,
  String body,
  String source,

  /// Ob die Zahlen noch da waren. Sonst steht alles in `body`.
  bool isSplit,
});

/// Titel, Text und Quelle mit ihren Trennzeilen.
String translationSheetOf({
  required String title,
  required String body,
  required String source,
}) => <String>[
  '[1]',
  title.trim(),
  '',
  '[2]',
  body.trim(),
  if (source.trim().isNotEmpty) ...<String>['', '[3]', source.trim()],
].join('\n');

final RegExp _mark = RegExp(
  r'^[ \t]*[\[(【][ \t]*([123])[ \t]*[\])】][ \t]*',
  multiLine: true,
);

/// Verteilt [raw] wieder auf die drei Felder.
PastedTranslation readTranslationSheet(String raw) {
  final String text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final Map<String, RegExpMatch> marks = <String, RegExpMatch>{};
  for (final RegExpMatch mark in _mark.allMatches(text)) {
    // Nur in der Reihenfolge 1, 2, 3: eine „(1)“ später gehört zum Text.
    if (mark[1] == '${marks.length + 1}') {
      marks[mark[1]!] = mark;
    }
  }
  final RegExpMatch? title = marks['1'];
  final RegExpMatch? body = marks['2'];
  final RegExpMatch? source = marks['3'];
  if (title == null || body == null) {
    return (title: '', body: text.trim(), source: '', isSplit: false);
  }
  return (
    title: text.substring(title.end, body.start).trim(),
    body: text.substring(body.end, source?.start).trim(),
    source: source == null ? '' : text.substring(source.end).trim(),
    isSplit: true,
  );
}
