// Prüft tool/compare_prototype_keys.dart an einem winzigen, erfundenen
// Prototyp. Das echte Lese-Repository liegt nur auf manchen Rechnern, der
// Abgleich selbst läuft deshalb nicht in der CI.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/compare_prototype_keys.dart';

void main() {
  KeyComparison compare({
    required Map<String, String> prototype,
    Map<String, String> app = const <String, String>{},
    String accepted = '',
  }) => comparePrototypeKeys(
    prototype: prototype,
    app: app,
    accepted: parseAcceptedKeys(accepted),
  );

  const String dictionary = '''
    'a.used': 'Eins', 'a.unused': 'Zwei',
    'b.one': 'x',
    'b.two': 'x',
    // 'c.comment': 'x',
''';

  List<String> open(KeyComparison result) => <String>[
    for (final MissingKey key in result.open) key.key,
  ];

  test('ein Text, den der Prototyp zeigt und die App nicht, ist eine Lücke, '
      'mit Fundstelle', () {
    final KeyComparison result = compare(
      prototype: <String, String>{
        'translations.jsx': dictionary,
        'app.jsx': "const x = 1;\nreturn t('a.used', lang);",
      },
    );
    expect(open(result), <String>['a.used']);
    expect(result.open.single.foundAt, 'app.jsx:2');
  });

  test('steht er in der App, ist es keine', () {
    final KeyComparison result = compare(
      prototype: <String, String>{
        'translations.jsx': dictionary,
        'app.jsx': "t('a.used', lang)",
      },
      app: <String, String>{'lib/x.dart': "strings.text('a.used')"},
    );
    expect(result.open, isEmpty);
    expect(result.usedInPrototype, 1);
  });

  test('ein Kommentar benutzt nichts, auf keiner Seite', () {
    expect(
      open(
        compare(
          prototype: <String, String>{
            'translations.jsx': dictionary,
            'app.jsx': "t('a.used'); // t('b.one')\n/* t('b.two') */",
          },
          app: <String, String>{
            'lib/x.dart': "/// Wie `t('a.used')` in der Quelle.\n// 'a.used'",
          },
        ),
      ),
      <String>['a.used'],
    );
  });

  test('zusammengesetzte Schlüssel zählen auf beiden Seiten', () {
    final Map<String, String> prototype = <String, String>{
      'translations.jsx': dictionary,
      'app.jsx': r"t('b.' + kind, lang)",
    };
    expect(open(compare(prototype: prototype)), <String>['b.one', 'b.two']);
    expect(
      compare(
        prototype: <String, String>{
          ...prototype,
          'app.jsx': r't(`b.${kind}`, lang)',
        },
        app: <String, String>{'lib/x.dart': r"strings.text('b.${kind.code}')"},
      ).open,
      isEmpty,
    );
  });

  test('ein Muster ohne festen Anfang trifft nicht alles', () {
    // `'${a}.${b}'` oder `'$x'` passte sonst auf jeden Schlüssel, und der
    // Abgleich wäre für immer grün.
    expect(
      open(
        compare(
          prototype: <String, String>{
            'translations.jsx': dictionary,
            'app.jsx': "t('a.used')",
          },
          app: <String, String>{'lib/x.dart': r"'$x' '${a}.${b}' '$a.used'"},
        ),
      ),
      <String>['a.used'],
    );
  });

  test('ein Aufruf mitten in einem Text zählt', () {
    expect(
      compare(
        prototype: <String, String>{
          'translations.jsx': dictionary,
          'app.jsx': "t('a.used')",
        },
        app: <String, String>{
          'lib/x.dart': r"Text('${strings.text('a.used', p)} →')",
        },
      ).open,
      isEmpty,
    );
  });

  test('auch ein Wort in doppelten Anführungszeichen und als Objektfeld', () {
    expect(
      open(
        compare(
          prototype: <String, String>{
            'daily-strings.jsx': dictionary,
            'app.jsx': '[{ key: "b.two" }]',
          },
        ),
      ),
      <String>['b.two'],
    );
  });

  group('bekannte Abweichungen', () {
    const Map<String, String> prototype = <String, String>{
      'translations.jsx': dictionary,
      'app.jsx': "t('a.used'); t('b.one'); t('b.two')",
    };

    test('mit Grund zählen nicht als offen', () {
      final KeyComparison result = compare(
        prototype: prototype,
        accepted: '# Kommentar\n\nb.* | kommt mit P126\n',
      );
      expect(open(result), <String>['a.used']);
      expect(result.known.map((MissingKey key) => key.key), <String>[
        'b.one',
        'b.two',
      ]);
    });

    test('ohne Grund gelten sie nicht', () {
      expect(() => parseAcceptedKeys('b.*'), throwsFormatException);
      expect(() => parseAcceptedKeys('b.* | '), throwsFormatException);
    });

    test('ein Eintrag, den niemand mehr braucht, fällt auf', () {
      final KeyComparison result = compare(
        prototype: prototype,
        app: <String, String>{'lib/x.dart': "'b.one' 'b.two'"},
        accepted: 'b.* | kommt mit P126\na.used | anders gelöst',
      );
      expect(result.open, isEmpty);
      expect(result.stale, <String>['b.*']);
    });

    test('die Liste im Projekt lässt sich lesen', () {
      expect(readAcceptedKeys(), isNotEmpty);
    });
  });
}
