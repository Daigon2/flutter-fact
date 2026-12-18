/// Ein kleiner Lexer, der aus Dart-Quelltext die Zeichenketten-Literale holt
/// (P20).
///
/// Er gehört zu den Prüfern in `test/core/localization/i18n_scan_test.dart`.
/// `package:analyzer` liegt nur transitiv im Baum; ein direkter Import wäre
/// ein neues Paket. Für die Frage „welche Literale stehen außerhalb von
/// Kommentaren“ reicht ein Lexer, der Kommentare, rohe Strings, dreifache
/// Anführungszeichen und verschachtelte Interpolation kennt.
library;

/// Ein Zeichenketten-Literal, wie es im Quelltext steht.
class DartStringLiteral {
  /// Ein Literal ab [offset] in Zeile [line].
  const DartStringLiteral({
    required this.value,
    required this.offset,
    required this.line,
    required this.hasInterpolation,
    this.enclosingCall,
  });

  /// Der Inhalt ohne Anführungszeichen. Jede Interpolation steht als `{}`.
  final String value;

  /// Position des öffnenden Anführungszeichens im Quelltext.
  final int offset;

  /// Zeile, ab 1 gezählt.
  final int line;

  /// Ob `$name` oder `${…}` darin vorkommt.
  final bool hasInterpolation;

  /// Name des innersten offenen Aufrufs, etwa `assert`, `StateError` oder
  /// `Text`; `null` außerhalb jeder Klammer oder bei einer Klammer ohne Namen.
  final String? enclosingCall;
}

/// Alle Literale in [source], in Reihenfolge des Auftretens.
///
/// Literale in Interpolationen stehen als eigene Einträge in der Liste.
List<DartStringLiteral> dartStringLiterals(String source) =>
    _Lexer(source).run();

class _Lexer {
  _Lexer(this.s);

  final String s;
  final List<DartStringLiteral> _out = <DartStringLiteral>[];
  final List<String?> _calls = <String?>[];
  int i = 0;

  /// Der Bezeichner direkt vor der Klammer an [i], sonst `null`.
  String? _calleeBefore() {
    var end = i;
    while (end > 0 && s[end - 1] == ' ') {
      end--;
    }
    var start = end;
    while (start > 0 && _isIdent(s[start - 1])) {
      start--;
    }
    return start == end ? null : s.substring(start, end);
  }

  List<DartStringLiteral> run() {
    _code(untilBrace: false);
    _out.sort((a, b) => a.offset.compareTo(b.offset));
    return _out;
  }

  bool _at(String text) => s.startsWith(text, i);

  static bool _isIdent(String c) => RegExp(r'[A-Za-z0-9_$]').hasMatch(c);

  void _code({required bool untilBrace}) {
    var depth = 0;
    while (i < s.length) {
      final c = s[i];
      if (_at('//')) {
        final end = s.indexOf('\n', i);
        i = end < 0 ? s.length : end;
        continue;
      }
      if (_at('/*')) {
        _blockComment();
        continue;
      }
      final prevIsIdent = i > 0 && _isIdent(s[i - 1]);
      if (c == 'r' &&
          !prevIsIdent &&
          i + 1 < s.length &&
          (s[i + 1] == "'" || s[i + 1] == '"')) {
        i++;
        _string(raw: true);
        continue;
      }
      if (c == "'" || c == '"') {
        _string(raw: false);
        continue;
      }
      if (c == '(') {
        _calls.add(_calleeBefore());
      } else if (c == ')' && _calls.isNotEmpty) {
        _calls.removeLast();
      }
      if (untilBrace) {
        if (c == '{') {
          depth++;
        } else if (c == '}') {
          if (depth == 0) {
            i++;
            return;
          }
          depth--;
        }
      }
      i++;
    }
  }

  void _blockComment() {
    var depth = 0;
    while (i < s.length) {
      if (_at('/*')) {
        depth++;
        i += 2;
      } else if (_at('*/')) {
        depth--;
        i += 2;
        if (depth == 0) return;
      } else {
        i++;
      }
    }
  }

  void _string({required bool raw}) {
    final start = raw ? i - 1 : i;
    final call = _calls.isEmpty ? null : _calls.last;
    final quote = s[i];
    final triple = _at(quote * 3);
    final closer = triple ? quote * 3 : quote;
    i += closer.length;
    final buffer = StringBuffer();
    var interpolated = false;
    while (i < s.length) {
      if (_at(closer)) {
        i += closer.length;
        break;
      }
      final c = s[i];
      if (!triple && c == '\n') break;
      if (!raw && c == r'\' && i + 1 < s.length) {
        final next = s[i + 1];
        buffer.write(switch (next) {
          'n' => '\n',
          't' => '\t',
          _ => next,
        });
        i += 2;
        continue;
      }
      if (!raw && c == r'$' && i + 1 < s.length) {
        if (s[i + 1] == '{') {
          i += 2;
          _code(untilBrace: true);
          buffer.write('{}');
          interpolated = true;
          continue;
        }
        if (RegExp(r'[A-Za-z_]').hasMatch(s[i + 1])) {
          i++;
          while (i < s.length && RegExp(r'[A-Za-z0-9_]').hasMatch(s[i])) {
            i++;
          }
          buffer.write('{}');
          interpolated = true;
          continue;
        }
      }
      buffer.write(c);
      i++;
    }
    _out.add(
      DartStringLiteral(
        value: buffer.toString(),
        offset: start,
        line: '\n'.allMatches(s.substring(0, start)).length + 1,
        hasInterpolation: interpolated,
        enclosingCall: call,
      ),
    );
  }
}
