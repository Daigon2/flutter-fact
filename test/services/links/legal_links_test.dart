import 'dart:io';

import 'package:fact_app/services/links/legal_links.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Mail „Konto löschen“ (P73) und die Support-Mail (P83): Adresse, Betreff
/// und Text kommen so beim Mailprogramm an, wie sie geschrieben sind. Dazu der
/// Kartennachweis (P83).
void main() {
  group('accountDeletionMailUri', () {
    test('geht an die Löschadresse, als mailto', () {
      final Uri uri = accountDeletionMailUri(subject: 'x', body: 'y');

      expect(uri.scheme, 'mailto');
      expect(uri.path, accountDeletionEmailAddress);
    });

    test('kodiert Leerzeichen als %20 statt +, Umlaute und Zeilenumbrüche '
        'als UTF-8', () {
      final Uri uri = accountDeletionMailUri(
        subject: 'Konto löschen',
        body: 'Bitte löscht mein Konto.\n\nMein Username: ',
      );
      final String text = uri.toString();

      // Ein `+` zeigen viele Mailprogramme wörtlich an (RFC 6068, 5.).
      expect(text, isNot(contains('+')));
      expect(text, contains('subject=Konto%20l%C3%B6schen'));
      expect(text, contains('%0A%0AMein%20Username%3A%20'));
      expect(uri.queryParameters['subject'], 'Konto löschen');
      expect(
        uri.queryParameters['body'],
        'Bitte löscht mein Konto.\n\nMein Username: ',
      );
    });

    test('ein & oder = im Text bricht die Felder nicht auf', () {
      final Uri uri = accountDeletionMailUri(
        subject: 'A & B',
        body: 'x=1&cc=fremd@example.com',
      );

      expect(uri.queryParameters.keys, <String>['subject', 'body']);
      expect(uri.queryParameters['body'], 'x=1&cc=fremd@example.com');
    });

    test(
      'die Adresse ist die Support-Adresse auf fact-guide.com (J71, J72)',
      () {
        expect(accountDeletionEmailAddress, 'support@fact-guide.com');
        expect(accountDeletionEmailAddress, supportEmailAddress);
      },
    );
  });

  group('supportMailUri (P83)', () {
    test('geht an support@fact-guide.com, als mailto', () {
      final Uri uri = supportMailUri(subject: 'x', body: 'y');

      expect(supportEmailAddress, 'support@fact-guide.com');
      expect(uri.scheme, 'mailto');
      expect(uri.path, supportEmailAddress);
    });

    test('kodiert wie die Löschmail: %20 statt +, Felder bleiben getrennt', () {
      final Uri uri = supportMailUri(
        subject: 'FACT: Frage oder Problem',
        body: 'Worum geht es?\n\nFACT-Version: 1.0.0 (1) & mehr',
      );

      expect(uri.toString(), isNot(contains('+')));
      expect(uri.queryParameters.keys, <String>['subject', 'body']);
      expect(uri.queryParameters['subject'], 'FACT: Frage oder Problem');
      expect(
        uri.queryParameters['body'],
        'Worum geht es?\n\nFACT-Version: 1.0.0 (1) & mehr',
      );
    });
  });

  group('Kartennachweis (P83)', () {
    test('führt auf die Urheberrechtsseite von OpenStreetMap, über https', () {
      // Die Seite, auf die die Lizenz der Kartendaten (ODbL) verweist. Keine
      // Adresse auf www.fact-guide.com: die wartet auf J81.
      expect(
        openStreetMapCopyrightUri,
        Uri.parse('https://www.openstreetmap.org/copyright'),
      );
      expect(
        openStreetMapCopyrightUri.toString(),
        'https://$openStreetMapCopyrightAddress',
      );
    });
  });

  test('P83 legt keine Adresse auf www.fact-guide.com fest (J81 offen)', () {
    // Die Pfade der Rechtstexte auf der eigenen Website entscheidet Janek
    // (J81). Bis dahin zeigt die App Impressum und Hilfe selbst an und
    // verlinkt keine Seite, deren Adresse sich nach dem ersten Upload nicht
    // mehr ändern lässt.
    final String source = File(
      'lib/services/links/legal_links.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('www.fact-guide.com')));
    expect(source, isNot(contains('https://fact-guide.com')));
  });
}
