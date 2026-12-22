import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die geteilten Adressen (P94). Sie stehen nach dem ersten Teilen in fremden
/// Chats und lassen sich nie mehr ändern, deshalb ist jede Form hier fest.
void main() {
  group('Adressen', () {
    test('ein Fakt zeigt auf /fact/<Kennung> der eigenen Website', () {
      expect(factShareUri(42).toString(), 'https://www.fact-guide.com/fact/42');
    });

    test('eine Tagesgeschichte zeigt auf /daily/<Kennung>', () {
      expect(
        dailyShareUri('0b8f6c2e-1d3a-4c55-9a0e-6f1e2d3c4b5a').toString(),
        'https://www.fact-guide.com/daily/0b8f6c2e-1d3a-4c55-9a0e-6f1e2d3c4b5a',
      );
    });

    test('keine Abfrage, kein Fragment: nichts über die Person', () {
      // Keine Nutzerkennung, keine Sprache, kein Werbe-Parameter. Die
      // Adresse sagt, was geteilt wird, und nicht, wer teilt.
      for (final Uri uri in <Uri>[factShareUri(7), dailyShareUri('abc-1')]) {
        expect(uri.hasQuery, isFalse, reason: '$uri');
        expect(uri.hasFragment, isFalse, reason: '$uri');
        expect(uri.userInfo, isEmpty, reason: '$uri');
        expect(uri.scheme, 'https');
        expect(uri.host, shareHost);
        expect(uri.pathSegments, hasLength(2));
      }
    });

    test('eine fremde Kennung bricht nicht aus ihrem Pfadstück aus', () {
      // Die Kennung kommt vom Server. Käme dort je etwas mit `/`, `?` oder
      // `#` an, darf es den Pfad nicht verlängern und keine Abfrage öffnen.
      final Uri uri = dailyShareUri('a/../b?x=1#y');
      expect(uri.pathSegments, <String>['daily', 'a/../b?x=1#y']);
      expect(uri.hasQuery, isFalse);
      expect(uri.hasFragment, isFalse);
    });

    test('eine unmögliche Kennung ist ein Programmfehler', () {
      expect(() => factShareUri(0), throwsArgumentError);
      expect(() => factShareUri(-3), throwsArgumentError);
      expect(() => dailyShareUri(''), throwsArgumentError);
      expect(() => dailyShareUri('  '), throwsArgumentError);
    });
  });

  group('Nachricht', () {
    test('Text und Link stehen in zwei Zeilen', () {
      final ShareMessage message = ShareMessage(
        text: 'FACT · Die Glyptothek',
        link: factShareUri(1),
      );
      expect(
        message.body,
        'FACT · Die Glyptothek\nhttps://www.fact-guide.com/fact/1',
      );
    });
  });

  test('ohne Adapter geht nichts auf, und das wird gesagt', () async {
    expect(
      await unavailableLinkSharer.share(
        ShareMessage(text: 'x', link: factShareUri(1)),
      ),
      ShareOutcome.failed,
    );
  });
}
