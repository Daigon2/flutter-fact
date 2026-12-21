import 'package:fact_app/services/links/legal_links.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Mail „Konto löschen“ (P73): Adresse, Betreff und Text kommen so beim
/// Mailprogramm an, wie sie geschrieben sind.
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
      },
    );
  });
}
