import 'dart:convert';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/store_bilder/zeichen.dart';

/// Die Zeichen und Farben, mit denen `szene.js` Ballons und Münze malt (E-822).
void main() {
  Map<String, dynamic> script() {
    final String js = storeSymbolScript();
    expect(js, startsWith('const APP = '));
    return jsonDecode(js.substring('const APP = '.length, js.length - 2))
        as Map<String, dynamic>;
  }

  test('jede Kategorie kommt mit Farbe und eigenem Zeichen an', () {
    final Map<String, dynamic> categories =
        script()['kategorien'] as Map<String, dynamic>;
    expect(categories.keys, FactCategory.values.map((FactCategory c) => c.id));
    for (final FactCategory category in FactCategory.values) {
      final Map<String, dynamic> entry =
          categories[category.id] as Map<String, dynamic>;
      expect(entry['farbe'], _css(category.colorArgb));
      expect(entry['dunkel'], _css(category.darkColorArgb));
      expect(entry['teile'], hasLength(category.symbol.parts.length));
    }
    expect((categories['kirche'] as Map<String, dynamic>)['farbe'], '#7B86F7');
  });

  test('das Zeichen ist im Ballon so groß wie in der App', () {
    expect(storeSymbolInBalloon, symbolInBalloon);
  });

  test('die Texte auf den Bildern stehen so in der App', () {
    for (final AppLanguage language in <AppLanguage>[
      AppLanguage.de,
      AppLanguage.en,
    ]) {
      final AppStrings strings = AppStrings.of(language);
      expect(storeTexts[language.code], <String, String>{
        'sammeln': strings.text(
          'fact.collect',
          params: const <String, String>{'coins': '50', 'xp': '10'},
        ),
        'aufgabe': strings.text('puzzle.task'),
        'wahr': strings.text('daily.fmt.truefalse'),
      });
    }
  });

  test('der Kartennachweis steht so in der App', () {
    expect(script()['nachweis'], <String>[
      MapAttribution.dataCredit,
      MapAttribution.schemaCredit,
    ]);
  });

  test('der Fotonachweis nennt das Stadtbild von München wie die App', () {
    final CityPicture picture = cityPictureOf(
      cityIntrosBySlug['muenchen']!.welcome,
    )!;
    final String license = picture.license.shortName;
    expect(script()['foto'], <String, List<String>>{
      'de': <String>['Foto: ${picture.author},', license],
      'en': <String>['Photo: ${picture.author},', license],
    });
    expect('${picture.author}, $license', 'Andrew Parlette, CC BY 2.0');
  });

  testWidgets('die Münze hat die Farben von AppCoin', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Center(child: AppCoin(size: 44)));
    final BoxDecoration face =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(AppCoin),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(
      (face.gradient! as LinearGradient).colors.map((Color c) => c.toARGB32()),
      <int>[storeCoin.from, storeCoin.to],
    );
    expect(face.boxShadow!.first.color.toARGB32(), storeCoin.edge);
  });
}

String _css(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
