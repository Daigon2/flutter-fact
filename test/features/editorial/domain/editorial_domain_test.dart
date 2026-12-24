import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_remarks.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/translation_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import '../editorial_fixtures.dart';

void main() {
  group('Auffälliges', () {
    List<StoryRemark> remarks(String body, {String title = 'Titel'}) =>
        storyRemarksOf(openStory(title: title, body: body));

    test('an einer gewöhnlichen Geschichte ist nichts', () {
      expect(
        remarks('Von 1962-1988 stand hier ein Kiosk, 3,5 m breit, Nr. 12-14.'),
        isEmpty,
      );
      expect(remarks('Am 03.10.1990 um 20:15 Uhr war Schluss.'), isEmpty);
    });

    test('Telefon, Link und E-Mail', () {
      expect(remarks('Ruf an: 0551 123 45 67.'), <StoryRemark>[
        StoryRemark.phone,
      ]);
      expect(remarks('+49 (0)551/1234567'), <StoryRemark>[StoryRemark.phone]);
      expect(remarks('Mehr auf www.beispiel.de/angebot'), <StoryRemark>[
        StoryRemark.link,
      ]);
      expect(remarks('Mehr bei beispiel.shop'), <StoryRemark>[
        StoryRemark.link,
      ]);
      expect(remarks('Schreib an oma@beispiel.de'), <StoryRemark>[
        StoryRemark.mail,
      ]);
      expect(remarks('Schön hier.', title: 'www.beispiel.de'), <StoryRemark>[
        StoryRemark.link,
      ]);
    });

    test('auch in der Quelle, dort aber nur Telefon und E-Mail', () {
      expect(
        storyRemarksOf(openStory(source: 'https://archiv.beispiel.de')),
        isEmpty,
      );
      expect(
        storyRemarksOf(openStory(source: 'Frau Beispiel, 0551 1234567')),
        <StoryRemark>[StoryRemark.phone],
      );
    });

    test('steht schon eine daneben, zählt nur wirklich nah', () {
      NearbyStory at(int meters) => NearbyStory(
        factId: 7,
        title: 'Der trockene Brunnen',
        distanceMeters: meters,
      );
      expect(
        storyRemarksOf(openStory(nearby: <NearbyStory>[at(29)])),
        <StoryRemark>[StoryRemark.nearby],
      );
      expect(storyRemarksOf(openStory(nearby: <NearbyStory>[at(30)])), isEmpty);
    });

    test('eigene Geschichte, erschienene, fehlende Quelle', () {
      expect(storyRemarksOf(openStory(isMine: true)), <StoryRemark>[
        StoryRemark.mine,
      ]);
      expect(storyRemarksOf(openStory(targetFactId: 5)), <StoryRemark>[
        StoryRemark.published,
      ]);
      expect(
        storyRemarksOf(openStory(source: '', hasSourceRows: false)),
        <StoryRemark>[StoryRemark.noSource],
      );
    });

    test('die falsche Stadt: die nächste hilft, sonst geht es nicht', () {
      const EditorialCity far = EditorialCity(
        id: 'city-muc',
        name: 'München',
        distanceMeters: 51000,
        isWithinReach: false,
      );
      expect(storyRemarksOf(openStory(city: far)), <StoryRemark>[
        StoryRemark.otherCity,
      ]);
      expect(openStory(city: far).cityForMap, goettingen);
      final OpenStory lost = openStory(city: far, nearestCity: far);
      expect(storyRemarksOf(lost), <StoryRemark>[StoryRemark.noCity]);
      expect(lost.cityForMap, isNull);
    });

    test('was die Freigabe ausschließt', () {
      expect(openStory().canBeApproved, isTrue);
      expect(openStory(targetFactId: 5).canBeApproved, isFalse);
      expect(openStory(city: null, nearestCity: null).canBeApproved, isFalse);
      expect(openStory(texts: <StoryText>[]).canBeApproved, isFalse);
      expect(openStory(latitude: null).canBeApproved, isFalse);
      expect(
        storyRemarksOf(openStory(texts: <StoryText>[])),
        contains(StoryRemark.unreadable),
      );
    });
  });

  group('Blatt für die Übersetzung', () {
    test('hin und zurück bleibt alles an seinem Platz', () {
      final String sheet = translationSheetOf(
        title: 'Die Uhr',
        body: 'Erster Absatz.\n\nZweiter Absatz.',
        source: 'Von Oma',
      );
      final PastedTranslation back = readTranslationSheet(sheet);
      expect(back.isSplit, isTrue);
      expect(back.title, 'Die Uhr');
      expect(back.body, 'Erster Absatz.\n\nZweiter Absatz.');
      expect(back.source, 'Von Oma');
    });

    test('ohne Quelle fehlt auch ihr Abschnitt', () {
      final String sheet = translationSheetOf(
        title: 'Die Uhr',
        body: 'Text',
        source: ' ',
      );
      expect(sheet, isNot(contains('[3]')));
      expect(readTranslationSheet(sheet).source, isEmpty);
    });

    test('was Übersetzer aus den Zeichen machen, wird trotzdem erkannt', () {
      final PastedTranslation back = readTranslationSheet(
        'Here you go:\r\n[ 1 ]\r\nThe clock\r\n\r\n [2] \r\nA clock.\r\n(3)\r\nGrandma\r\n',
      );
      expect(back.isSplit, isTrue);
      expect(back.title, 'The clock');
      expect(back.body, 'A clock.');
      expect(back.source, 'Grandma');
    });

    test('steht der Text gleich hinter dem Zeichen, gehört er dazu', () {
      final PastedTranslation back = readTranslationSheet(
        '[1] The clock\n[2] A clock.\n\nIt ran.\n[3] Grandma',
      );
      expect(back.title, 'The clock');
      expect(back.body, 'A clock.\n\nIt ran.');
      expect(back.source, 'Grandma');
    });

    test('eine Zahl in Klammern mitten im Text trennt nicht', () {
      final PastedTranslation back = readTranslationSheet(
        '[1]\nThe clock\n[2]\nIt hung there [3] for years.',
      );
      expect(back.body, 'It hung there [3] for years.');
      expect(back.source, isEmpty);
    });

    test('fehlen die Zeichen, kommt alles in den Text', () {
      final PastedTranslation back = readTranslationSheet('The clock\nA clock');
      expect(back.isSplit, isFalse);
      expect(back.title, isEmpty);
      expect(back.body, 'The clock\nA clock');
    });

    test('ein halbes Blatt gilt als ungeteilt', () {
      expect(readTranslationSheet('[2]\nA clock').isSplit, isFalse);
    });
  });

  group('Arbeit an einer Geschichte', () {
    const StoryWork translated = StoryWork(
      storyId: 's1',
      version: 2,
      translatedTitle: 'The clock',
      translatedBody: 'A clock.',
    );

    test('die fehlende Sprache', () {
      expect(openStory().missingLanguage, 'en');
      expect(openStory(language: 'en').missingLanguage, 'de');
      expect(
        openStory(
          texts: const <StoryText>[
            StoryText(languageCode: 'de', title: 'A', body: 'B'),
            StoryText(languageCode: 'en', title: 'A', body: 'B'),
          ],
        ).missingLanguage,
        isNull,
      );
    });

    test('was noch offen ist', () {
      const StoryWork fresh = StoryWork(storyId: 's1', version: 2);
      expect(
        openQuestionsOf(openStory(categoryId: null), fresh),
        <StoryQuestion>[StoryQuestion.category, StoryQuestion.translation],
      );
      expect(openQuestionsOf(openStory(), translated), isEmpty);
      expect(
        openQuestionsOf(
          openStory(categoryId: null),
          translated.copyWith(categoryId: 'hist'),
        ),
        isEmpty,
      );
      expect(
        openQuestionsOf(
          openStory(source: '', hasSourceRows: false),
          translated,
        ),
        <StoryQuestion>[StoryQuestion.source],
      );
      expect(
        openQuestionsOf(
          openStory(source: '', hasSourceRows: false),
          translated.copyWith(source: 'Erzählt von einer Anwohnerin'),
        ),
        isEmpty,
      );
    });

    test('eine halbe Übersetzung ist noch offen', () {
      expect(
        openQuestionsOf(openStory(), translated.copyWith(translatedTitle: ' ')),
        <StoryQuestion>[StoryQuestion.translation],
      );
    });

    test('ein leer geräumter Titel hält die Freigabe auf', () {
      expect(
        openQuestionsOf(openStory(), translated.copyWith(title: ' ')),
        <StoryQuestion>[StoryQuestion.original],
      );
    });

    test('zu lang für den Server', () {
      expect(
        openQuestionsOf(
          openStory(),
          translated.copyWith(translatedBody: 'ä' * 8193),
        ),
        <StoryQuestion>[StoryQuestion.tooLong],
      );
    });

    test('die Freigabe trägt nur, was sich geändert hat', () {
      final StoryApproval plain = approvalOf(
        openStory(placeName: null),
        translated.copyWith(translatedSource: 'From my neighbour'),
      );
      expect(plain.storyId, 's1');
      expect(plain.version, 2);
      expect(plain.quality, 2);
      expect(plain.categoryId, isNull);
      expect(plain.cityId, isNull);
      expect(plain.addedSource, isNull);
      expect(plain.fixes, isEmpty);
      expect(plain.translation!.languageCode, 'en');
      expect(plain.translation!.title, 'The clock');
      expect(plain.translation!.source, 'From my neighbour');
    });

    test('Kategorie, Stadt und Wortlaut als Korrektur', () {
      final StoryApproval approval = approvalOf(
        openStory(
          city: null,
          categoryId: 'geo',
          submittedCategoryId: 'nat',
          placeName: null,
        ),
        translated.copyWith(
          title: 'Die Uhr',
          source: 'Mein Nachbar',
          quality: 3,
        ),
      );
      expect(approval.categoryId, 'geo');
      expect(approval.cityId, 'city-goe');
      expect(approval.quality, 3);
      expect(approval.fixes.single.languageCode, 'de');
      expect(approval.fixes.single.title, 'Die Uhr');
      expect(approval.fixes.single.body, isNull);
      expect(approval.fixes.single.source, 'Mein Nachbar');
      expect(approval.addedSource, isNull);
    });

    test('eine nachgetragene Quelle wird ein eigener Eintrag', () {
      final StoryApproval approval = approvalOf(
        openStory(source: '', hasSourceRows: false, placeName: null),
        translated.copyWith(source: ' Stadtführung '),
      );
      expect(approval.addedSource, 'Stadtführung');
      expect(approval.fixes, isEmpty);
    });

    test('der Name der Stelle steht in jeder Sprache oder in keiner', () {
      final StoryApproval named = approvalOf(openStory(), translated);
      expect(named.fixes.single.place, 'Lindengasse 4');
      expect(named.translation!.place, 'Lindengasse 4');
      final StoryApproval unnamed = approvalOf(
        openStory(),
        translated.copyWith(showsPlace: false),
      );
      expect(unnamed.fixes, isEmpty);
      expect(unnamed.translation!.place, isNull);
    });

    test('hat die Person beide Sprachen geschrieben, fehlt keine', () {
      final StoryApproval approval = approvalOf(
        openStory(
          texts: const <StoryText>[
            StoryText(languageCode: 'de', title: 'A', body: 'B'),
            StoryText(languageCode: 'en', title: 'C', body: 'D'),
          ],
        ),
        const StoryWork(storyId: 's1', version: 2, translatedTitle: 'E'),
      );
      expect(approval.translation, isNull);
      expect(
        approval.fixes.map(
          (StoryTextFix f) => (f.languageCode, f.title, f.place),
        ),
        <(String, String?, String?)>[
          ('de', null, 'Lindengasse 4'),
          ('en', 'E', 'Lindengasse 4'),
        ],
      );
    });

    test('hin und zurück über JSON', () {
      final StoryWork work = translated.copyWith(
        isTaken: true,
        categoryId: 'hist',
        note: 'Woher?',
        showsPlace: false,
        quality: 1,
      );
      final StoryWork? back = StoryWork.fromJson(work.toJson());
      expect(back?.toJson(), work.toJson());
      expect(StoryWork.fromJson(const <String, Object?>{'version': 1}), isNull);
    });
  });
}
