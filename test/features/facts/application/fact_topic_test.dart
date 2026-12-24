import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Themen des Assistenten, `screen-challenge.jsx:1518-1536`, gefiltert
/// nach `category_id` (P51, E-131).
void main() {
  test('sieben Themen in der Reihenfolge der Quelle, ohne Wissenschaft', () {
    // „Wissenschaft“ hat keine Kategorie und könnte nie etwas finden (D15).
    expect(FactTopic.values.map((FactTopic genre) => genre.name), <String>[
      'history',
      'people',
      'architecture',
      'myth',
      'curious',
      'nature',
      'arts',
    ]);
  });

  test('jedes Thema steht für genau diese Kategorien', () {
    expect(
      <String, List<String>>{
        for (final FactTopic genre in FactTopic.values)
          genre.name: <String>[
            for (final FactCategory category in genre.categories) category.id,
          ],
      },
      <String, List<String>>{
        'history': <String>['hist', 'dark'],
        'people': <String>['pers'],
        'architecture': <String>['arch', 'kirche'],
        'myth': <String>['myth'],
        'curious': <String>['fun', 'kul'],
        'nature': <String>['nat', 'geo'],
        'arts': <String>['kult'],
      },
    );
  });

  test('jede Kategorie der Datenbank ist über genau ein Thema erreichbar', () {
    // `app.categories` aus den Migrationen. Fehlt eine, sind ihre Fakten bei
    // jeder Themenwahl unsichtbar, und niemand merkt es.
    const List<String> inDatabase = <String>[
      'hist',
      'arch',
      'pers',
      'kult',
      'myth',
      'fun',
      'geo',
      'kirche',
      'dark',
      'kul',
    ];
    for (final String id in inDatabase) {
      expect(
        FactTopic.values.where(
          (FactTopic genre) => genre.categories.contains(FactCategory.ofId(id)),
        ),
        hasLength(1),
        reason: id,
      );
    }
  });

  test('„Stadt heute“ gehört zu keinem Thema', () {
    // Die Kategorie gibt es nur in der PWA. Neu zugeordnet änderte sie, was
    // Jagd und Rundgang unter einem Thema verstehen.
    expect(
      FactTopic.values.where(
        (FactTopic topic) => topic.categories.contains(FactCategory.heute),
      ),
      isEmpty,
    );
  });

  test('kein Thema nimmt unbekannte Kategorien mit', () {
    for (final FactTopic genre in FactTopic.values) {
      expect(genre.categories, isNot(contains(FactCategory.unknown)));
    }
  });

  test('jedes Thema trägt das Zeichen seiner ersten Kategorie (P140)', () {
    expect(
      FactTopic.values.map((FactTopic genre) => genre.look),
      <FactCategory>[
        FactCategory.hist,
        FactCategory.pers,
        FactCategory.arch,
        FactCategory.myth,
        FactCategory.fun,
        FactCategory.nat,
        FactCategory.kult,
      ],
    );
  });

  test('die Beschriftungen kommen aus dem Tour-Wörterbuch', () {
    expect(FactTopic.values.map((FactTopic genre) => genre.labelKey), <String>[
      'tour.genre.history.label',
      'tour.genre.people.label',
      'tour.genre.arch.label',
      'tour.genre.myth.label',
      'tour.genre.curious.label',
      'tour.genre.nature.label',
      'tour.genre.arts.label',
    ]);
  });

  test('das Thema heißt Menschen, auf Englisch People (P133)', () {
    String label(AppLanguage language) =>
        AppStrings.of(language).text(FactTopic.people.labelKey);
    expect(label(AppLanguage.de), 'Menschen');
    expect(label(AppLanguage.en), 'People');
  });
}
