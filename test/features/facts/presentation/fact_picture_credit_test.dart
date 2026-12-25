import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/picture_credit_labels.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/presentation/fact_picture_credit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Nachweis zum Bild eines Fakts aus dem, was die Pipeline schreibt (F1).
void main() {
  final AppStrings de = AppStrings.of(AppLanguage.de);

  test('Urheber, Lizenz mit Link und Fundstelle', () {
    final PictureCredit credit = factPictureCreditOf(
      const FactMedia(
        attribution: 'Erika Beispiel',
        license: 'CC BY-SA 4.0',
        sourceUrl: 'https://commons.wikimedia.org/wiki/File:X.jpg',
      ),
      de,
    )!;
    expect(credit.author, 'Erika Beispiel');
    expect(credit.licenseName, 'CC BY-SA 4.0');
    expect(
      credit.licenseUrl,
      Uri.parse('https://creativecommons.org/licenses/by-sa/4.0/'),
    );
    expect(credit.sourceLabel, 'Quelle: Wikimedia Commons');
    expect(credit.changes, 'Ausschnitt, verkleinert');
  });

  test('Titel und Lizenztext der Redaktion kommen mit', () {
    final PictureCredit credit = factPictureCreditOf(
      const FactMedia(
        title: 'Blick zum Turm',
        license: 'CC BY 3.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/3.0/deed.de',
      ),
      de,
    )!;
    expect(credit.title, 'Blick zum Turm');
    expect('${credit.licenseUrl}', endsWith('/deed.de'));
  });

  test('die Adresse der Lizenz kommt aus ihrem Namen', () {
    expect(
      <String, String?>{
        for (final String name in <String>[
          'CC BY 2.0',
          'CC BY-SA 2.0 de',
          'CC BY-NC-ND 3.0',
          'CC0',
          'CC BY-SA',
          'GFDL',
        ])
          name: licenseAddressOf(name)?.toString(),
      },
      <String, String?>{
        'CC BY 2.0': 'https://creativecommons.org/licenses/by/2.0/',
        'CC BY-SA 2.0 de': 'https://creativecommons.org/licenses/by-sa/2.0/de/',
        'CC BY-NC-ND 3.0': 'https://creativecommons.org/licenses/by-nc-nd/3.0/',
        'CC0': 'https://creativecommons.org/publicdomain/zero/1.0/',
        'CC BY-SA': null,
        'GFDL': null,
      },
    );
  });

  test('gemeinfrei steht in der Sprache der App', () {
    const FactMedia media = FactMedia(license: 'Public domain');
    expect(factPictureCreditOf(media, de)!.licenseName, 'gemeinfrei');
    expect(
      factPictureCreditOf(media, AppStrings.of(AppLanguage.en))!.licenseName,
      'public domain',
    );
  });

  test('„unknown“ und die Notlösung der Pipeline sind keine Angaben', () {
    // Die Pipeline schreibt ohne Urheber „Wikimedia Commons“ (`FactMedia`).
    final PictureCredit credit = factPictureCreditOf(
      const FactMedia(
        attribution: 'Wikimedia Commons',
        license: 'unknown',
        sourceUrl: 'https://de.wikipedia.org/wiki/X',
      ),
      de,
    )!;
    expect(credit.author, isNull);
    expect(credit.licenseName, isNull);
    expect(credit.sourceLabel, 'Quelle: Wikipedia');
  });

  test(
    'die Änderungen der Redaktion stehen in der Sprache der App (E-542)',
    () {
      const FactMedia media = FactMedia(
        license: 'CC BY-SA 4.0',
        texts: <String, PlacePictureText>{
          'de': PlacePictureText(changes: 'entzerrt'),
          'en': PlacePictureText(changes: 'straightened'),
        },
      );
      for (final (AppLanguage language, String note) in <(AppLanguage, String)>[
        (AppLanguage.de, 'entzerrt'),
        (AppLanguage.en, 'straightened'),
      ]) {
        final AppStrings strings = AppStrings.of(language);
        expect(
          factPictureCreditOf(media, strings)!.changes,
          '$note, ${strings.text('cityintro.credit.changes')}',
        );
      }
    },
  );

  test('ohne jede Angabe gibt es keinen Nachweis', () {
    expect(
      factPictureCreditOf(
        const FactMedia(thumbnailUrl: 'https://example.invalid/k.jpg'),
        de,
      ),
      isNull,
    );
  });

  test('eine Adresse, die keine Webseite ist, wird kein Link', () {
    expect(webAddressOf('javascript:alert(1)'), isNull);
    expect(webAddressOf('https:///ohne-host'), isNull);
    expect(webAddressOf('nur Text'), isNull);
    expect(
      webAddressOf(' https://example.org/a '),
      Uri.parse('https://example.org/a'),
    );
  });
}
