import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:flutter_test/flutter_test.dart';

/// Welche Sprache das Titelbild spricht (E-542). Der Rückfall ist der von
/// `Fact.contentFor`: gewünschte Sprache, Rückfallsprache, Deutsch, je Feld.
void main() {
  const FactMedia media = FactMedia(
    imageUrl: 'https://bilder.test/tor.jpg',
    texts: <String, PlacePictureText>{
      'de': PlacePictureText(
        altText: 'Ein Tor',
        caption: 'Das Tor',
        changes: 'beschnitten',
      ),
      'en': PlacePictureText(altText: 'A gate', caption: ' '),
    },
  );

  test('jedes Feld nimmt die beste Sprache, die es hat', () {
    expect(media.textFor('de').altText, 'Ein Tor');
    expect(media.textFor('en').altText, 'A gate');
    expect(
      media.textFor('it', fallbackLanguageCode: 'en'),
      const PlacePictureText(
        altText: 'A gate',
        caption: 'Das Tor',
        changes: 'beschnitten',
      ),
    );
    expect(media.textFor('it').altText, 'Ein Tor');
  });

  test('ein Bild der alten Pipeline hat nur seine eine Unterschrift', () {
    expect(
      const FactMedia(caption: 'Der Turm').textFor('en'),
      const PlacePictureText(caption: 'Der Turm'),
    );
    expect(const FactMedia().textFor('en'), const PlacePictureText());
  });

  test('zwei Bilder mit anderem Titel oder Lizenztext auch nicht', () {
    expect(media, isNot(media.copyWith(title: 'x')));
    expect(media, isNot(media.copyWith(licenseUrl: 'https://x.test')));
  });

  test('zwei Bilder mit anderen Texten sind nicht gleich', () {
    expect(media, isNot(media.copyWith(texts: const {})));
    expect(media, media.copyWith());
    expect(media.hashCode, media.copyWith().hashCode);
    expect(
      const FactMedia(texts: {'de': PlacePictureText(altText: 'x')}).isEmpty,
      isFalse,
    );
  });
}
