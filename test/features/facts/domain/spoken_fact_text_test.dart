import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/spoken_fact_text.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Vorlesefassung eines Fakts, `buildFullText` in
/// `02_Frontend/app/audio-player.jsx:63-70`.
void main() {
  FactText content({
    String? title,
    String? body,
    String? bodyExtra,
    String? bodyBackground,
    String? bodyToday,
  }) => FactText(
    title: title,
    body: body,
    bodyExtra: bodyExtra,
    bodyBackground: bodyBackground,
    bodyToday: bodyToday,
  );

  group('die Reihenfolge und die Trennung', () {
    test('Titel, dann die vier Textfelder in ihrer Nummerierung', () {
      expect(
        spokenFactText(
          content(
            title: 'Die Glyptothek',
            body: 'Eins',
            bodyExtra: 'Zwei',
            bodyBackground: 'Drei',
            bodyToday: 'Vier',
          ),
        ),
        'Die Glyptothek. Eins. Zwei. Drei. Vier',
      );
    });

    test('getrennt wird mit Punkt und Leerzeichen', () {
      // `parts.join('. ')`. Der Punkt setzt beim Sprecher die Satzpause; ohne
      // ihn liest die Sprachausgabe die Überschrift in den ersten Satz.
      expect(spokenFactTextSeparator, '. ');
      expect(
        spokenFactText(content(title: 'Titel', body: 'Text')),
        'Titel. Text',
      );
    });

    test('leere Felder fallen heraus', () {
      expect(
        spokenFactText(content(title: 'Titel', bodyBackground: 'Hintergrund')),
        'Titel. Hintergrund',
      );
    });

    test('eine leere Zeichenkette zählt wie ein fehlendes Feld', () {
      expect(spokenFactText(content(title: 'Titel', body: '')), 'Titel');
    });

    test('ein Fakt ohne jeden Text ergibt nichts', () {
      expect(spokenFactText(content()), isEmpty);
    });
  });

  group('Abweichung 1: ein fehlender Titel wird nicht mitgesprochen', () {
    test('ohne Titel beginnt der Vortrag beim ersten Text', () {
      // Die Quelle legt `fact.titel` **bedingungslos** in die Liste
      // (`const parts = [fact.titel]`), und bei einem Fakt ohne Titel liest
      // die Sprachausgabe dort wörtlich „undefined" vor, danach einen Punkt.
      expect(spokenFactText(content(body: 'Nur Text')), 'Nur Text');
    });

    test('und es steht kein führender Punkt davor', () {
      // Die andere Hälfte desselben Defekts: mit einem leeren ersten Teil in
      // der Liste würde `join` einen Punkt an den Anfang setzen.
      expect(spokenFactText(content(body: 'Nur Text')), isNot(startsWith('.')));
    });
  });

  group('Abweichung 2: die Zitat-Hochziffern fallen weg', () {
    test('eine Hochziffer mitten im Satz verschwindet mit ihrer Lücke', () {
      // Sonst spricht das Gerät „Der Turm drei wurde" oder „Der Turm Klammer
      // auf drei Klammer zu wurde". Für blinde Nutzer ist der Vortrag nicht
      // die Beigabe zum Text, sondern der Text.
      expect(
        spokenFactText(content(body: 'Der Turm [3] wurde gebaut.')),
        'Der Turm wurde gebaut.',
      );
    });

    test('mehrere Hochziffern in einem Satz', () {
      expect(
        spokenFactText(content(body: 'Erst [1] dann [12] und [3] Schluss.')),
        'Erst dann und Schluss.',
      );
    });

    test('eine Hochziffer am Satzende lässt kein Leerzeichen zurück', () {
      expect(spokenFactText(content(body: 'Ein Satz.[1]')), 'Ein Satz.');
    });

    test('eine Hochziffer als ganzer Text zählt wie kein Text', () {
      expect(spokenFactText(content(title: 'Titel', body: '[1]')), 'Titel');
    });

    test('eine zweistellige Ziffer wird auch getroffen', () {
      expect(spokenFactText(content(body: 'Text [42].')), 'Text.');
    });

    test('eine Klammer ohne Ziffer bleibt stehen', () {
      // Die Form ist `[3]`, dieselbe wie in `cited_text.dart`. Eine eckige
      // Klammer im Prosatext ist keine Quellenangabe und gehört vorgelesen.
      expect(
        spokenFactText(content(body: 'Ein [Einschub] im Satz.')),
        'Ein [Einschub] im Satz.',
      );
    });

    test('auch im Titel und in den hinteren Feldern', () {
      // Der Bestand trägt sie laut `highestSourceReference` in allen vier
      // Textfeldern.
      expect(
        spokenFactText(
          content(
            title: 'Titel [1]',
            body: 'Eins [2]',
            bodyExtra: 'Zwei [3]',
            bodyBackground: 'Drei [4]',
            bodyToday: 'Vier [5]',
          ),
        ),
        'Titel. Eins. Zwei. Drei. Vier',
      );
    });
  });

  group('spokenFactTeaser, der ferne Fakt (P38)', () {
    // `buildFullText(fact, lang, teaser)`, `audio-player.jsx:54-68`, G15:
    // Titel, erster Absatz und der Hinweis, wenn es mehr gäbe.
    const String rest = 'REST';
    const String prose = 'Ein zweiter Absatz, lang genug fuer den Filter.';

    test('liest Titel und ersten Absatz und dann den Hinweis', () {
      expect(
        spokenFactTeaser(
          content(
            title: 'Titel',
            body: 'Eins [1]',
            bodyExtra: prose,
            bodyToday: prose,
          ),
          restNote: rest,
        ),
        'Titel. Eins. REST',
      );
    });

    test('ohne weiteren Fließtext fehlt der Hinweis', () {
      // Ein Emotion-Tag ist kein Absatz (`apIsProse`, `:61`).
      expect(
        spokenFactTeaser(
          content(title: 'Titel', body: 'Eins', bodyExtra: 'Staunen'),
          restNote: rest,
        ),
        'Titel. Eins',
      );
    });

    test('kein Wort aus den weiteren Absätzen', () {
      final String spoken = spokenFactTeaser(
        content(title: 'Titel', body: 'Eins', bodyBackground: prose),
        restNote: rest,
      );
      expect(spoken, isNot(contains('zweiter Absatz')));
    });
  });

  group('spokenFactVersion, die Stimme folgt dem Text (P39)', () {
    const FactText german = FactText(
      title: 'Die Glyptothek',
      body: 'Ein Museum.',
      bodyExtra: 'Ein zweiter deutscher Absatz mit genug Text.',
    );

    Fact fact({Map<String, FactText> translations = const {}}) =>
        Fact(id: const FactId(1), content: german, translations: translations);

    SpokenFactVersion versionFor(Fact fact, String languageCode) =>
        spokenFactVersion(
          fact,
          languageCode: languageCode,
          fallbackLanguageCode: 'de',
        );

    test('in der Grundsprache die deutsche Fassung', () {
      final SpokenFactVersion version = versionFor(fact(), 'de');

      expect(version.languageCode, 'de');
      expect(version.content.title, 'Die Glyptothek');
      expect(version.content.bodyExtra, german.bodyExtra);
    });

    test(
      'in der Grundsprache zählt auch eine Überschreibung dieser Sprache',
      () {
        // `contentFor` legt `_i18n.de` über die flachen Spalten; der Vortrag
        // soll dasselbe sagen wie der Bildschirm.
        final SpokenFactVersion version = versionFor(
          fact(
            translations: const <String, FactText>{
              'de': FactText(title: 'Glyptothek, berichtigt'),
            },
          ),
          'de',
        );

        expect(version.content.title, 'Glyptothek, berichtigt');
      },
    );

    test('ein Fakt ohne englische Fassung wird deutsch gelesen', () {
      // `68566b7`, `audio-player.jsx:184`: sonst spricht eine englische
      // Stimme deutschen Text.
      final SpokenFactVersion version = versionFor(fact(), 'en');

      expect(version.languageCode, 'de');
      expect(version.content.body, 'Ein Museum.');
    });

    test('mit englischem Titel und Text wird englisch gelesen', () {
      final SpokenFactVersion version = versionFor(
        fact(
          translations: const <String, FactText>{
            'en': FactText(
              title: 'The Glyptothek',
              body: 'A museum',
              bodyExtra: 'A second English paragraph with enough text.',
            ),
          },
        ),
        'en',
      );

      expect(version.languageCode, 'en');
      expect(
        spokenFactText(version.content),
        'The Glyptothek. A museum. '
        'A second English paragraph with enough text.',
      );
    });

    test('ein nur deutsch vorhandener Absatz fällt aus dem englischen '
        'Vortrag', () {
      // Die Quelle mischt je Feld (`factField`, `storage.jsx:326-329`), und
      // die englische Stimme liest den deutschen Absatz. Hier bleibt der
      // Vortrag in einer Sprache (J16).
      final SpokenFactVersion version = versionFor(
        fact(
          translations: const <String, FactText>{
            'en': FactText(title: 'The Glyptothek', body: 'A museum.'),
          },
        ),
        'en',
      );

      expect(version.languageCode, 'en');
      expect(spokenFactText(version.content), isNot(contains('deutscher')));
    });

    test('nur ein englischer Titel reicht nicht', () {
      // Die Quelle prüft nur den Titel und liest dann den deutschen Text mit
      // englischer Stimme (E-88).
      final SpokenFactVersion version = versionFor(
        fact(
          translations: const <String, FactText>{
            'en': FactText(title: 'The Glyptothek'),
          },
        ),
        'en',
      );

      expect(version.languageCode, 'de');
      expect(version.content.title, 'Die Glyptothek');
    });

    test('nur ein englischer Text ohne Titel reicht auch nicht', () {
      final SpokenFactVersion version = versionFor(
        fact(
          translations: const <String, FactText>{
            'en': FactText(body: 'A museum.'),
          },
        ),
        'en',
      );

      expect(version.languageCode, 'de');
    });

    test('ein Titel aus Leerzeichen und Hochziffern zählt nicht als Titel', () {
      final SpokenFactVersion version = versionFor(
        fact(
          translations: const <String, FactText>{
            'en': FactText(title: ' [1] ', body: 'A museum.'),
          },
        ),
        'en',
      );

      expect(version.languageCode, 'de');
    });

    test('die Regel gilt für jede Sprache, nicht nur Englisch', () {
      // `ap:184` fragt fest nach `'en'`; mehrere Städte heißen absehbar
      // mehr Sprachen.
      final Fact italian = fact(
        translations: const <String, FactText>{
          'it': FactText(title: 'La Gliptoteca', body: 'Un museo.'),
        },
      );

      expect(versionFor(italian, 'it').languageCode, 'it');
      expect(versionFor(fact(), 'it').languageCode, 'de');
    });
  });
}
