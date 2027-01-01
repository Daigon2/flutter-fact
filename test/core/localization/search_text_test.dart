import 'package:fact_app/core/localization/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie Getipptes mit Namen verglichen wird (P174 S1, Regeln in
/// `docs/rebuild/p174-ortssuche.md`, Abschnitt 2.2).
void main() {
  SearchFit? fit(String typed, String name) =>
      SearchText(typed).fitOf(SearchText(name));

  group('Schreibweisen', () {
    for (final (String typed, String name) in <(String, String)>[
      ('münchen', 'München'),
      ('MÜNCHEN', 'München'),
      ('Muenchen', 'München'),
      ('Munchen', 'München'),
      ('Giessen', 'Gießen'),
      ('Gießen', 'Giessen'),
      ('baden baden', 'Baden-Baden'),
      ('badenbaden', 'Baden-Baden'),
      ('Cafe', 'Café'),
      ('peters', 'Peter’s'),
      ("peter's", 'Peter’s'),
      // So fügen Apple-Geräte Kopiertes ein: u und die Punkte getrennt.
      ('Mu\u0308nchen', 'München'),
    ]) {
      test('„$typed“ ist „$name“', () {
        expect(fit(typed, name), SearchFit.whole);
      });
    }

    test('„St“ und „Sankt“ sind dasselbe', () {
      expect(fit('St Pauli', 'Sankt Pauli'), SearchFit.word);
      expect(fit('Sankt Pauli', 'St. Pauli'), SearchFit.word);
      expect(fit('st', 'Stachus'), SearchFit.start);
    });

    test('andere Schriften bleiben stehen', () {
      expect(fit('мюн', 'Мюнхен'), SearchFit.start);
    });
  });

  group('Wörter', () {
    test('der Anfang des Namens zählt mehr als ein späteres Wort', () {
      expect(fit('marien', 'Marienplatz'), SearchFit.start);
      expect(fit('garten', 'Englischer Garten'), SearchFit.word);
    });

    test('die Reihenfolge ist egal, aber jedes Wort muss vorkommen', () {
      expect(fit('oder frankfurt', 'Frankfurt (Oder)'), SearchFit.word);
      expect(
        fit('neustadt weinstraße', 'Neustadt an der Weinstraße'),
        SearchFit.word,
      );
      expect(fit('frankfurt oder', 'Frankfurt am Main'), isNull);
    });

    test('mitten im Wort zählt erst ab drei Zeichen', () {
      expect(fit('tor', 'Isartor'), SearchFit.inside);
      expect(fit('or', 'Isartor'), isNull);
    });
  });

  group('Tippfehler', () {
    for (final (String typed, String name) in <(String, String)>[
      ('Isarthor', 'Isartor'),
      ('Regensbrug', 'Regensburg'),
      ('Nürmberg', 'Nürnberg'),
      ('Marenplatz', 'Marienplatz'),
      // Noch nicht fertig getippt.
      ('Regenbu', 'Regensburg'),
      ('Englicher Garten', 'Englischer Garten'),
    ]) {
      test('„$typed“ findet „$name“', () {
        expect(fit(typed, name), SearchFit.typo);
      });
    }

    for (final (String typed, String name) in <(String, String)>[
      // Zu kurz zum Raten, auch wenn „ö“ zwei Buchstaben wert ist.
      ('Ulm', 'Elm'),
      ('Kölm', 'Köln'),
      // Ein anderer Anfang ist ein anderer Ort.
      ('Hamberg', 'Bamberg'),
      // Zwei Fehler sind bei sieben Zeichen zu viel.
      ('Nümrbrg', 'Nürnberg'),
    ]) {
      test('„$typed“ findet nicht „$name“', () {
        expect(fit(typed, name), isNull);
      });
    }
  });

  group('eine Liste', () {
    List<String> found(String typed, List<String> names) =>
        searchByName(names, typed, nameOf: (String name) => name);

    test('ohne Text bleibt alles, in seiner Reihenfolge', () {
      expect(found('', <String>['B', 'A']), <String>['B', 'A']);
      expect(found('  ', <String>['B', 'A']), <String>['B', 'A']);
    });

    test('nur Satzzeichen finden nichts', () {
      expect(found('?!', <String>['B', 'A']), isEmpty);
    });

    test(
      'der bessere Treffer steht vorn, gleich gute bleiben, wie sie sind',
      () {
        expect(
          found('tor', <String>[
            'Isartor',
            'Altes Tor',
            'Torplatz',
            'Karlstor',
          ]),
          <String>['Torplatz', 'Altes Tor', 'Isartor', 'Karlstor'],
        );
      },
    );

    test('geraten wird nur, wenn nichts passt', () {
      const List<String> names = <String>['Marburg', 'Warburg', 'Harburg'];
      expect(found('Marburg', names), <String>['Marburg']);
      expect(found('Marbrug', names), <String>['Marburg']);
    });
  });
}
