import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_share_picture.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';

/// Das Bild zum Teilen der Geschichte des Tages (P131f).
void main() {
  setUpAll(loadAppFonts);

  final AppStrings de = AppStrings.of(AppLanguage.de);
  final AppStrings en = AppStrings.of(AppLanguage.en);
  const Map<String, DailyCityInfo> cities = <String, DailyCityInfo>{
    'm': DailyCityInfo(
      name: 'München',
      names: <String, String>{'en': 'Munich'},
      gradientStart: 0xFF112233,
      gradientEnd: 0xFF445566,
    ),
  };

  DailyQuestion question({
    DailyFormat format = DailyFormat.trueFalse,
    String text = 'Gab es hier einmal eine Sauna auf dem Dach?',
    String? cityId = 'm',
    String? unit,
  }) => DailyQuestion(
    storyId: 's',
    versionId: 'v',
    format: format,
    teaser: 'Anreißer',
    question: text,
    unit: unit,
    cityId: cityId,
  );

  DailyRecord record({
    DailyAction action = DailyAction.answer,
    bool? correct,
    num? number,
  }) => DailyRecord(
    storyId: 's',
    versionId: 'v',
    action: action,
    day: DateTime.utc(2026, 12, 23),
    correct: correct,
    number: number,
  );

  const DailyReveal reveal = DailyReveal(
    title: 'DIE LÖSUNG',
    body: 'Der ganze Text',
    source: 'Stadtarchiv',
    answerLabel: '1.200 Stufen',
    expectedNumber: 1200,
    cityId: 'm',
  );

  DailyShareCard card(
    DailyQuestion q,
    DailyRecord r, {
    AppStrings? strings,
    DailyReveal answer = reveal,
  }) => dailyShareCard(
    question: q,
    record: r,
    reveal: answer,
    strings: strings ?? de,
    cities: cities,
  );

  group('was draufsteht', () {
    test('Frage, Stadt und das eigene Ergebnis', () {
      final DailyShareCard made = card(question(), record(correct: true));
      expect(made.kicker, 'Geschichte des Tages');
      expect(made.city, 'München');
      expect(made.question, 'Gab es hier einmal eine Sauna auf dem Dach?');
      expect(made.line, 'Ich lag richtig. Du auch?');
      expect(made.address, 'www.fact-guide.com');
      expect(made.gradient, (0xFF112233, 0xFF445566));
    });

    test('auf Englisch', () {
      final DailyShareCard made = card(
        question(),
        record(correct: false),
        strings: en,
      );
      expect(made.city, 'Munich');
      expect(made.line, 'I got it wrong. Can you do better?');
    });

    test('nur gelesen oder ausgelassen: die Frage an den anderen', () {
      for (final DailyAction action in <DailyAction>[
        DailyAction.read,
        DailyAction.skip,
      ]) {
        expect(card(question(), record(action: action)).line, 'Was meinst du?');
      }
    });

    test('beim Schätzen, wie weit daneben, nie der Wert', () {
      final DailyQuestion estimate = question(
        format: DailyFormat.estimate,
        unit: 'Stufen',
      );
      expect(
        card(estimate, record(correct: false, number: 2500)).line,
        'Ich lag 1.300 Stufen daneben. Du genauer?',
      );
      // Genau getroffen heißt nicht „0 Stufen daneben“.
      expect(
        card(estimate, record(correct: true, number: 1200)).line,
        'Ich lag richtig. Du auch?',
      );
      // Kein Rest aus der Gleitkommarechnung.
      expect(
        card(
          estimate,
          record(correct: false, number: 2.3),
          answer: const DailyReveal(
            title: '',
            body: '',
            source: '',
            expectedNumber: 2.5,
          ),
        ).line,
        'Ich lag 0,2 Stufen daneben. Du genauer?',
      );
    });

    test('„Welche Stadt?“ nennt sie nicht, auch nicht durch die Farbe', () {
      final DailyShareCard made = card(
        question(format: DailyFormat.city, text: 'Welche Stadt ist das?'),
        record(correct: true),
      );
      expect(made.city, 'Rätselstadt');
      expect(made.gradient, dailyShareMysteryGradient);
    });

    test('kennt die Frage die Stadt nicht, kommt sie nicht aus der Lösung', () {
      final DailyShareCard made = card(
        question(cityId: null),
        record(correct: true),
      );
      expect(made.city, isNull);
      expect(made.gradient, dailyShareDefaultGradient);
    });

    test('nichts aus der Lösung steht darauf', () {
      for (final DailyFormat format in DailyFormat.values) {
        final DailyShareCard made = card(
          question(format: format, unit: 'Stufen'),
          record(correct: false, number: 900),
        );
        final String all =
            '${made.kicker} ${made.city} ${made.question} ${made.line} '
            '${made.address}';
        for (final String secret in <String>[
          'DIE LÖSUNG',
          'Der ganze Text',
          '1.200',
          'Stadtarchiv',
        ]) {
          expect(all, isNot(contains(secret)), reason: '$format');
        }
      }
    });
  });

  group('das Bild', () {
    test('1080 mal 1350, als PNG', () async {
      final Uint8List png = await renderDailyShareCard(
        card(question(), record(correct: true)),
      );
      final ui.Codec codec = await ui.instantiateImageCodec(png);
      final ui.Image image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (1080, 1350));
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
    });

    test('auch eine lange Frage und ein langer Stadtname passen hinein', () {
      final DailyShareLayout layout = layoutDailyShareCard(
        DailyShareCard(
          kicker: 'Geschichte des Tages',
          city: 'Rothenburg ob der Tauber am schönen Fluss',
          question:
              'Warum durfte in dieser Gasse nach Einbruch der Nacht '
                  'niemand mehr laut lachen, und wer passte darauf auf? ' *
              3,
          line: 'Ich lag 1.234.567 Übernachtungen im Jahr daneben. Du genauer?',
          address: 'www.fact-guide.com',
          gradient: dailyShareDefaultGradient,
        ),
      );
      for (final (TextPainter painter, Offset at) in layout.texts) {
        expect(painter.didExceedMaxLines, isFalse);
        expect(at.dx + painter.width, lessThanOrEqualTo(1080 - 96 + 0.5));
        expect(at.dy + painter.height, lessThanOrEqualTo(1350 - 60));
      }
      // Nichts liegt übereinander, von oben nach unten.
      for (int i = 1; i < layout.texts.length; i++) {
        final (TextPainter above, Offset aboveAt) = layout.texts[i - 1];
        expect(
          layout.texts[i].$2.dy,
          greaterThanOrEqualTo(aboveAt.dy + above.height),
          reason: 'Zeile $i',
        );
      }
      layout.dispose();
    });

    test('Schrift bleibt auch auf einem hellen Verlauf lesbar', () {
      for (final (int, int) gradient in <(int, int)>[
        dailyShareDefaultGradient,
        dailyShareMysteryGradient,
        (0xFFFFF3B0, 0xFFFFFFFF),
      ]) {
        final double veil = dailyShareVeil(gradient);
        for (final int stop in <int>[gradient.$1, gradient.$2]) {
          final Color ground = Color.alphaBlend(
            dailyShareVeilColor.withValues(alpha: veil),
            Color(stop),
          );
          expect(
            (dailyShareGold.computeLuminance() + 0.05) /
                (ground.computeLuminance() + 0.05),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });
  });
}
