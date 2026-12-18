import 'package:flutter_test/flutter_test.dart';

import '../../support/dart_string_literals.dart';

/// Der Lexer hinter dem i18n-Scan (P20). Jeder Fall hier ist eine Stelle, an
/// der ein naiver Regex falsch gezählt hätte.
void main() {
  List<String> values(String source) =>
      dartStringLiterals(source).map((l) => l.value).toList();

  test('Kommentare zählen nicht', () {
    expect(values("// 'a'\n/* 'b' /* 'c' */ */ x('d');"), <String>['d']);
  });

  test('Anführungszeichen im anderen Stil und Escapes', () {
    expect(values(r'''x("it's", 'a\'b');'''), <String>["it's", "a'b"]);
  });

  test('rohe und dreifache Strings', () {
    expect(values("r'\\d+' '''a\nb'''"), <String>[r'\d+', 'a\nb']);
  });

  test('Interpolation wird zu {}, Literale darin zählen einzeln', () {
    final lits = dartStringLiterals(r"'a.${f('b')}.$c'");
    expect(lits.map((l) => l.value), <String>['a.{}.{}', 'b']);
    expect(lits.first.hasInterpolation, isTrue);
    expect(lits.last.hasInterpolation, isFalse);
  });

  test('der innerste offene Aufruf und die Zeile', () {
    final lits = dartStringLiterals(
      "Text('a');\nassert(x, 'b');\nfoo(StateError('c' 'd'));\n'e';",
    );
    expect(lits.map((l) => l.enclosingCall), <String?>[
      'Text',
      'assert',
      'StateError',
      'StateError',
      null,
    ]);
    expect(lits.map((l) => l.line), <int>[1, 2, 3, 3, 4]);
  });
}
