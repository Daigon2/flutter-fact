import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die eigenen Blocks, wie die App sie kennt (P98).
void main() {
  group('Titel einer blockierten Geschichte', () {
    String? title(Map<String, String> titles, String language) =>
        BlockedStoryAuthor(blockId: 'b', titles: titles).titleIn(language);

    test('zuerst die Sprache der App', () {
      const Map<String, String> both = <String, String>{
        'de': 'Der Mönch',
        'en': 'The monk',
      };
      expect(title(both, 'de'), 'Der Mönch');
      expect(title(both, 'en'), 'The monk');
    });

    test('fehlt sie, dann Deutsch, dann Englisch, dann was da ist', () {
      expect(
        title(const <String, String>{
          'en': 'The monk',
          'de': 'Der Mönch',
        }, 'fr'),
        'Der Mönch',
      );
      expect(
        title(const <String, String>{
          'it': 'Il monaco',
          'en': 'The monk',
        }, 'fr'),
        'The monk',
      );
      expect(
        title(const <String, String>{'it': 'Il monaco'}, 'de'),
        'Il monaco',
      );
    });

    test('ein leerer Titel zählt nicht', () {
      expect(
        title(const <String, String>{'de': '  ', 'en': 'The monk'}, 'de'),
        'The monk',
      );
      expect(title(const <String, String>{'de': ''}, 'de'), isNull);
      expect(title(const <String, String>{}, 'de'), isNull);
    });
  });

  test('Ziel und Eintrag nennen denselben Bereich', () {
    expect(const StoryTarget(1).scope, BlockScope.stories);
    expect(const PlayerTarget('h').scope, BlockScope.player);
    expect(const BlockedStoryAuthor(blockId: 'b').scope, BlockScope.stories);
    expect(const BlockedPlayer(blockId: 'b').scope, BlockScope.player);
  });
}
