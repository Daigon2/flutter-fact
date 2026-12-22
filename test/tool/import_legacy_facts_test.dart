// Tests für tool/import_legacy_facts.dart: das Altbackup (public.facts der
// PWA-Datenbank) wird in Dairens Schema übersetzt. Geprüft werden die
// Zuordnungsregeln, nicht die Datenbank; die prüft `supabase db reset` mit
// dem erzeugten Seed.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/import_legacy_facts.dart';

void main() {
  group('parseCopyBlock', () {
    test('liest Spalten, \\N als null und Escapes', () {
      const String dump =
          'x\n'
          'COPY public.facts (id, nr, titel, text2) FROM stdin;\n'
          '1\tMUC_001\tA\\tB\\nC\t\\N\n'
          '2\tGOE_002\tBack\\\\slash\tzwei\n'
          '\\.\n'
          'COPY public.other (id) FROM stdin;\n'
          '9\n'
          '\\.\n';
      final rows = parseCopyBlock(dump, 'public.facts');
      expect(rows, hasLength(2));
      expect(rows[0]['nr'], 'MUC_001');
      expect(rows[0]['titel'], 'A\tB\nC');
      expect(rows[0]['text2'], isNull);
      expect(rows[1]['titel'], r'Back\slash');
    });

    test('fehlt die Tabelle, ist das ein Fehler', () {
      expect(
        () => parseCopyBlock('nichts', 'public.facts'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Stadt aus der Fakt-Nummer', () {
    test('das Kürzel vor der Zahl bestimmt die Stadt', () {
      expect(cityOfNr('MUC_033')!.slug, 'muenchen');
      expect(cityOfNr('GOE-7')!.slug, 'goettingen');
      expect(cityOfNr('PIR_033')!.countryCode, 'SI');
    });

    test('unbekanntes Kürzel oder keine Nummer ergibt null', () {
      expect(cityOfNr('XYZ_1'), isNull);
      expect(cityOfNr(null), isNull);
    });
  });

  group('Kategorie', () {
    test('Altlabels landen auf den Kapiteln der App', () {
      expect(categoryIdOf('Historisch'), 'hist');
      expect(categoryIdOf('Geschichte'), 'hist');
      expect(categoryIdOf('Fun-Fact'), 'fun');
      expect(categoryIdOf('Persönlichkeiten'), 'pers');
      expect(categoryIdOf('Kunst & Kultur'), 'kult');
      expect(categoryIdOf('Kulinarisch'), 'kul');
      expect(categoryIdOf('Kirche & Glaube'), 'kirche');
      expect(categoryIdOf('Geografie'), 'geo');
      expect(categoryIdOf('Geographie'), 'geo');
    });

    test('Unbekanntes fällt auf Geschichte zurück, wie in der App', () {
      expect(categoryIdOf('Irgendwas'), 'hist');
      expect(categoryIdOf(null), 'hist');
    });

    test('jede Kategorie hat ein deutsches und ein englisches Label', () {
      for (final LegacyCategory c in legacyCategories.values) {
        expect(c.labelDe.trim(), isNotEmpty);
        expect(c.labelEn.trim(), isNotEmpty);
      }
    });
  });

  group('Quellen und Farben', () {
    test('Quellen werden am Semikolon getrennt, Leeres fällt weg', () {
      expect(splitSources('A, 1973; B ;; C'), <String>['A, 1973', 'B', 'C']);
      expect(splitSources(null), isEmpty);
    });

    test('Heldenfarben aus dem Postgres-Array', () {
      expect(parseHeroColors('{#2C1810,#0E0A06}'), <String>[
        '#2C1810',
        '#0E0A06',
      ]);
      expect(parseHeroColors(null), isEmpty);
      expect(parseHeroColors('{}'), isEmpty);
    });
  });

  group('Rätsel', () {
    test('mcq wird choice, die richtige Antwort wird zur Choice-ID', () {
      final plan = planPuzzle(<String, Object?>{
        'type': 'mcq',
        'question': 'Wohin?',
        'choices': <String>['Norden', 'Osten', 'Süden'],
        'expected': 'Osten',
        'difficulty': 'mittel',
        'gpsRadius': 150,
      });
      expect(plan, isNotNull);
      expect(plan!.evaluationType, 'choice');
      expect(plan.choices, <String>['Norden', 'Osten', 'Süden']);
      expect(plan.correctChoiceIndex, 1);
      expect(plan.gpsRadius, 150);
    });

    test('mcq, dessen Lösung nicht unter den Antworten steht, fällt weg', () {
      expect(
        planPuzzle(<String, Object?>{
          'type': 'mcq',
          'question': 'Wohin?',
          'choices': <String>['A', 'B'],
          'expected': 'C',
          'difficulty': 'leicht',
        }),
        isNull,
      );
    });

    test('Zählrätsel werden count mit ganzer Zahl', () {
      final plan = planPuzzle(<String, Object?>{
        'type': 'detektiv-zaehlen',
        'question': 'Wie viele?',
        'expected': '12 Fenster',
        'difficulty': 'schwer',
      });
      expect(plan!.evaluationType, 'count');
      expect(plan.expectedNumber, 12);
    });

    test('Zählrätsel ohne Zahl fallen weg', () {
      expect(
        planPuzzle(<String, Object?>{
          'type': 'zaehlen',
          'question': 'Wie viele?',
          'expected': 'viele',
          'difficulty': 'leicht',
        }),
        isNull,
      );
    });

    test('Freitext nimmt die Varianten am Schrägstrich', () {
      final plan = planPuzzle(<String, Object?>{
        'type': 'vor-ort',
        'question': 'Welches Wort?',
        'expected': 'Salär / Salary',
        'difficulty': 'mittel',
        'hints': <String>['Fängt mit S an.'],
        'explanation': 'Von Salz.',
      });
      expect(plan!.evaluationType, 'text');
      expect(plan.acceptedTexts, <String>['Salär', 'Salary']);
      expect(plan.hints, <String>['Fängt mit S an.']);
      expect(plan.explanation, 'Von Salz.');
      expect(plan.presentationType, 'vor-ort');
    });

    test('Foto-Beweis und Kombi gibt das Schema noch nicht her', () {
      for (final String type in <String>['foto-beweis', 'kombi']) {
        expect(
          planPuzzle(<String, Object?>{
            'type': type,
            'question': 'x',
            'expected': 'y',
            'difficulty': 'leicht',
          }),
          isNull,
          reason: type,
        );
      }
    });

    // P76, E-101: der Altbestand hängt die Lösung an die Frage. Die Datenbank
    // lehnt solche Fragen ab, und jeder Gast könnte sie lesen.
    test('schneidet die Lösung ab „→ ANTWORT_KURZ“ ab', () {
      for (final String question in <String>[
        'Wie viele Seiten?\n\n→ ANTWORT_KURZ: 4',
        'Wie viele Seiten?\n-> ANTWORT KURZ: 4',
        'Wie viele Seiten? antwort_kurz: vier',
      ]) {
        final plan = planPuzzle(<String, Object?>{
          'type': 'vor-ort',
          'question': question,
          'expected': '4',
          'difficulty': 'mittel',
        });
        expect(plan!.question, 'Wie viele Seiten?', reason: question);
      }
    });

    test('ein Pfeil mit Tipp bleibt stehen', () {
      final plan = planPuzzle(<String, Object?>{
        'type': 'vor-ort',
        'question': 'Wie viele Seiten?\n\n→ Zähl von der Brücke aus.',
        'expected': '4',
        'difficulty': 'mittel',
      });
      expect(plan!.question, 'Wie viele Seiten?\n\n→ Zähl von der Brücke aus.');
    });

    test('bleibt nach dem Abschneiden nichts übrig, gibt es kein Rätsel', () {
      expect(
        planPuzzle(<String, Object?>{
          'type': 'vor-ort',
          'question': '→ ANTWORT_KURZ: 4',
          'expected': '4',
          'difficulty': 'mittel',
        }),
        isNull,
      );
    });

    test('unbekannte Schwierigkeit fällt auf mittel', () {
      final plan = planPuzzle(<String, Object?>{
        'type': 'inschrift',
        'question': 'x',
        'expected': 'y',
        'difficulty': 'extrem',
      });
      expect(plan!.difficulty, 'mittel');
    });
  });

  group('Englisch freigeben', () {
    test(
      'nur wenn Titel und Text da sind und Deutsch keinen Zusatztext hat',
      () {
        expect(
          englishApprovable(
            en: <String, Object?>{'titel': 'T', 'text': 'B'},
            hasGermanExtra: false,
          ),
          isTrue,
        );
        expect(
          englishApprovable(
            en: <String, Object?>{'titel': 'T', 'text': 'B'},
            hasGermanExtra: true,
          ),
          isFalse,
        );
        expect(
          englishApprovable(
            en: <String, Object?>{'titel': 'T'},
            hasGermanExtra: false,
          ),
          isFalse,
        );
      },
    );
  });

  group('sqlLiteral', () {
    test('verdoppelt Apostrophe und kennt null', () {
      expect(sqlLiteral("l'Arena"), "'l''Arena'");
      expect(sqlLiteral(null), 'null');
    });
  });

  group('renderSeed', () {
    const PuzzleEnglish english = PuzzleEnglish(
      question: 'Question?',
      choices: <String>['ay', 'bee'],
      explanation: 'Because',
    );
    final List<Map<String, String?>> rows = <Map<String, String?>>[
      <String, String?>{
        'nr': 'GOE_001',
        'titel': 'Titel',
        'text': 'Text',
        'text2': null,
        'kategorie': 'Historisch',
        'lat': '51.53',
        'lng': '9.93',
        'ort': 'Markt',
        'quelle': 'Q1; Q2',
        'caption': 'Markt',
        'hero': '{#111111,#222222}',
        'is_user_created': 'f',
        'is_approved': 't',
        'zone': '1',
        'puzzle_fit':
            '[{"type":"mcq","question":"Q?","choices":["a","b"],'
            '"expected":"b","difficulty":"leicht"}]',
        '_i18n': '{"en":{"titel":"Title","text":"Body"}}',
      },
      <String, String?>{
        'nr': 'GOE_002',
        'titel': 'Nicht freigegeben',
        'text': 'x',
        'kategorie': 'Kultur',
        'lat': '51.5',
        'lng': '9.9',
        'is_approved': 'f',
      },
    ];

    test('nimmt nur freigegebene Fakten und rendert eine Transaktion', () {
      final String sql = renderSeed(rows);
      expect(sql, startsWith('-- Erzeugt'));
      expect(sql, contains('begin;'));
      expect(sql.trimRight(), endsWith('commit;'));
      expect(sql, contains("'goettingen'"));
      expect(sql, isNot(contains('Nicht freigegeben')));
      expect(sql, contains("'Title'"));
      expect(sql, contains("status = 'published'"));
    });

    test('Englisch ohne Ortsangabe übernimmt Ort, Bildzeile und Quelle', () {
      final String sql = renderSeed(rows);
      expect(sql, contains("'en', 'Title', 'Body'"));
      expect(sql, contains("'approved'"));
    });

    test('ohne freigegebenes Englisch bleibt der Fakt ein Entwurf (E8)', () {
      for (final Map<String, String?> row in <Map<String, String?>>[
        <String, String?>{...rows[0], '_i18n': null},
        <String, String?>{...rows[0], 'text2': 'Nur deutsch'},
      ]) {
        final String sql = renderSeed(
          <Map<String, String?>>[row],
          puzzleEnglish: const <String, PuzzleEnglish>{'Q?': english},
        );
        expect(sql, contains("'Titel'"));
        expect(sql, isNot(contains("status = 'published'")));
        expect(sql, isNot(contains("state = 'published'")));
        expect(sql, isNot(contains('fact_revisions')));
      }
    });

    test('ein Rätsel ohne Englisch bleibt ein Entwurf (E8)', () {
      final String sql = renderSeed(rows);
      expect(sql, contains("'de', 'Q?'"));
      expect(sql, contains("status = 'published'"));
      expect(sql, isNot(contains("state = 'published'")));
      expect(sql, isNot(contains('current_version_id')));
    });

    test('mit Englisch kommt das Rätsel in beiden Sprachen heraus', () {
      final String sql = renderSeed(
        rows,
        puzzleEnglish: const <String, PuzzleEnglish>{'Q?': english},
      );
      expect(sql, contains("'en', 'Question?'"));
      expect(sql, contains("'en', 'c2', 2, 'bee'"));
      expect(sql, contains("'en', 'Because', 'c2'"));
      expect(sql, contains("state = 'published'"));
    });

    test('Englisch mit fehlender Antwort oder fehlendem Hinweis ist keins', () {
      final PuzzlePlan plan = planPuzzle(<String, Object?>{
        'type': 'vor-ort',
        'question': 'Q?',
        'expected': 'x',
        'hints': <String>['eins', 'zwei'],
      })!;
      PuzzleEnglish of({List<String> hints = const <String>['a', 'b']}) =>
          PuzzleEnglish(
            question: 'Question?',
            acceptedTexts: const <String>['x'],
            hints: hints,
          );
      expect(englishFits(plan, of()), isTrue);
      expect(englishFits(plan, of(hints: const <String>['a'])), isFalse);
      expect(
        englishFits(
          plan,
          const PuzzleEnglish(question: 'Q', hints: <String>['a', 'b']),
        ),
        isFalse,
      );
      expect(englishFits(plan, null), isFalse);
    });

    test('Stadtfilter und Grenze pro Stadt', () {
      expect(
        renderSeed(rows, cities: <String>{'MUC'}),
        isNot(contains('goettingen')),
      );
      final String one = renderSeed(<Map<String, String?>>[
        rows[0],
        <String, String?>{...rows[0], 'nr': 'GOE_003', 'titel': 'Zweiter'},
      ], limitPerCity: 1);
      expect(one, isNot(contains('Zweiter')));
    });

    test('mit Grenze kommen zweisprachige Fakten zuerst', () {
      final String one = renderSeed(<Map<String, String?>>[
        <String, String?>{
          ...rows[0],
          'nr': 'GOE_000',
          'titel': 'NurDeutsch',
          '_i18n': null,
        },
        rows[0],
      ], limitPerCity: 1);
      expect(one, contains("'Title'"));
      expect(one, isNot(contains('NurDeutsch')));
    });
  });
}
