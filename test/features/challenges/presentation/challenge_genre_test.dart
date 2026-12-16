import 'package:fact_app/features/challenges/presentation/challenge_genre.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Themen des Assistenten, `screen-challenge.jsx:1518-1536`, gefiltert
/// nach `category_id` (P51, E-131).
void main() {
  test('sieben Themen in der Reihenfolge der Quelle, ohne Wissenschaft', () {
    // „Wissenschaft“ hat keine Kategorie und könnte nie etwas finden (D15).
    expect(
      ChallengeGenre.values.map((ChallengeGenre genre) => genre.name),
      <String>[
        'history',
        'people',
        'architecture',
        'myth',
        'curious',
        'nature',
        'arts',
      ],
    );
  });

  test('jedes Thema steht für genau diese Kategorien', () {
    expect(
      <String, List<String>>{
        for (final ChallengeGenre genre in ChallengeGenre.values)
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
        ChallengeGenre.values.where(
          (ChallengeGenre genre) =>
              genre.categories.contains(FactCategory.ofId(id)),
        ),
        hasLength(1),
        reason: id,
      );
    }
  });

  test('kein Thema nimmt unbekannte Kategorien mit', () {
    for (final ChallengeGenre genre in ChallengeGenre.values) {
      expect(genre.categories, isNot(contains(FactCategory.unknown)));
    }
  });

  test('die Sinnbilder sind die der Quelle', () {
    expect(
      ChallengeGenre.values.map((ChallengeGenre genre) => genre.emoji),
      <String>['📜', '👤', '🏛', '🐉', '🎯', '🌳', '🎨'],
    );
  });

  test('die Beschriftungen kommen aus dem Tour-Wörterbuch', () {
    expect(
      ChallengeGenre.values.map((ChallengeGenre genre) => genre.labelKey),
      <String>[
        'tour.genre.history.label',
        'tour.genre.people.label',
        'tour.genre.arch.label',
        'tour.genre.myth.label',
        'tour.genre.curious.label',
        'tour.genre.nature.label',
        'tour.genre.arts.label',
      ],
    );
  });
}
