import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/puzzles/data/repositories/supabase_puzzle_repository.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef _Respond = FutureOr<(int, Object?)> Function();

/// Der Adapter auf die RPCs aus P13 und P15, ohne ein Byte im Netz.
void main() {
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  SupabasePuzzleRepository repository(_Respond respond) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        final (int status, Object? body) = await respond();
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabasePuzzleRepository(
      client,
      timeout: const Duration(milliseconds: 200),
    );
  }

  Map<String, Object?> error(String code, String message, [String? details]) =>
      <String, Object?>{
        'code': code,
        'message': message,
        'details': details,
        'hint': null,
      };

  Future<PuzzleAnswerResult> submit(SupabasePuzzleRepository repo) =>
      repo.submitAnswer(
        versionId: 'v1',
        languageCode: 'de',
        answer: '16',
        operationId: 'op-1',
      );

  final Map<String, Object?> row = <String, Object?>{
    'puzzle_id': 'p1',
    'puzzle_version_id': 'v1',
    'language': 'de',
    'question': 'Wer blieb?\n\n→ ANTWORT_KURZ: Heisenberg',
    'type': 'mcq',
    'difficulty': 'schwer',
    'quality': null,
    'findability': null,
    'gpsRadius': 150,
    'choices': <String>['Born', 'Heisenberg'],
    'choice_ids': <String>['c1', 'c2'],
  };

  group('get_fact_puzzles', () {
    test('fragt mit Fakt und Sprache und liest alles mit', () async {
      final List<Puzzle> puzzles = await repository(
        () => (200, <Object?>[row]),
      ).puzzlesOfFact(11, 'de');

      expect(requests.single.url.path, endsWith('/rpc/get_fact_puzzles'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_fact_id': 11,
        'p_language': 'de',
      });
      final Puzzle puzzle = puzzles.single;
      expect(puzzle.id, 'p1');
      expect(puzzle.versionId, 'v1');
      expect(puzzle.difficulty, PuzzleDifficulty.schwer);
      expect(puzzle.form, PuzzleForm.choice);
      expect(
        puzzle.choices.map((PuzzleChoice c) => (c.id, c.label)),
        <(String, String)>[('c1', 'Born'), ('c2', 'Heisenberg')],
      );
    });

    test('schneidet die mitgelieferte Lösung aus der Frage (E-101)', () async {
      final List<Puzzle> puzzles = await repository(
        () => (200, <Object?>[row]),
      ).puzzlesOfFact(11, 'de');
      expect(puzzles.single.question, 'Wer blieb?');
    });

    test('ein defektes Rätsel reißt die anderen nicht mit', () async {
      final List<Puzzle> puzzles = await repository(
        () => (
          200,
          <Object?>[
            <String, Object?>{...row, 'question': null},
            <String, Object?>{
              ...row,
              'choice_ids': <String>['c1'],
            },
            row,
          ],
        ),
      ).puzzlesOfFact(11, 'de');
      expect(puzzles, hasLength(1));
    });

    test('ohne Rätsel in der Sprache kommt eine leere Liste', () async {
      expect(
        await repository(
          () => (200, const <Object?>[]),
        ).puzzlesOfFact(11, 'en'),
        isEmpty,
      );
    });
  });

  final Map<String, Object?> image = <String, Object?>{
    'small': 'published-media/7d0f0a52-0000-4000-8000-000000000001_800.jpg',
    'large': 'published-media/7d0f0a52-0000-4000-8000-000000000001_1600.jpg',
    'width': 1600,
    'height': 1200,
    'alt_text': 'Eine Häuserzeile um 1890',
    'title': 'Blick zum Turm',
    'author': 'Erika Beispiel',
    'license': 'CC BY-SA 4.0',
    'license_url': null,
    'source_url': 'https://commons.wikimedia.org/wiki/File:X.jpg',
    'changes_note': 'zugeschnitten',
    'credit_reveals_answer': true,
    'solvable_without_picture': false,
  };
  final Map<String, Object?> pictureRow = <String, Object?>{
    ...row,
    'evaluation_type': 'choice',
    'image': image,
  };

  group('get_fact_picture_puzzles', () {
    Future<List<Puzzle>> load(List<Map<String, Object?>> rows) =>
        repository(() => (200, rows)).picturePuzzlesOfFact(11, 'de');

    test('fragt mit Fakt und Sprache und liest Bild und Nachweis', () async {
      final Puzzle puzzle = (await load(<Map<String, Object?>>[
        pictureRow,
      ])).single;

      expect(requests.single.url.path, endsWith('/get_fact_picture_puzzles'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_fact_id': 11,
        'p_language': 'de',
      });
      expect(puzzle.form, PuzzleForm.choice);
      final PuzzleImage read = puzzle.image!;
      const String bucket =
          'https://projekt.test/storage/v1/object/public/published-media';
      const String id = '7d0f0a52-0000-4000-8000-000000000001';
      expect('${read.small}', '$bucket/${id}_800.jpg');
      expect('${read.large}', '$bucket/${id}_1600.jpg');
      expect((read.width, read.height), (1600, 1200));
      expect(read.altText, 'Eine Häuserzeile um 1890');
      expect(read.title, 'Blick zum Turm');
      expect(read.author, 'Erika Beispiel');
      expect(read.license, 'CC BY-SA 4.0');
      expect(read.licenseUrl, isNull);
      expect('${read.sourceUrl}', contains('File:X.jpg'));
      expect(read.changes, 'zugeschnitten');
      expect(read.creditRevealsAnswer, isTrue);
      expect(read.solvableWithoutPicture, isFalse);
    });

    test('Wort und Zahl bekommen das Textfeld', () async {
      for (final String kind in <String>[
        'text',
        'number',
        'count',
        'estimate',
      ]) {
        final Puzzle puzzle = (await load(<Map<String, Object?>>[
          <String, Object?>{
            ...pictureRow,
            'evaluation_type': kind,
            'choices': const <String>[],
            'choice_ids': const <String>[],
          },
        ])).single;
        expect(puzzle.form, PuzzleForm.text, reason: kind);
      }
    });

    test('was die App nicht kann, erscheint nicht (I6)', () async {
      final Map<String, Map<String, Object?>> broken =
          <String, Map<String, Object?>>{
            'unbekannte Antwortart': <String, Object?>{
              ...pictureRow,
              'evaluation_type': 'spiegeln',
            },
            'Antwortart fehlt': <String, Object?>{
              ...pictureRow,
              'evaluation_type': null,
            },
            'Fotoaufgabe': <String, Object?>{
              ...pictureRow,
              'evaluation_type': 'manual',
            },
            // Daraus würde sonst ein leeres Textfeld.
            'Auswahl ohne Antworten': <String, Object?>{
              ...pictureRow,
              'choices': const <String>[],
              'choice_ids': const <String>[],
            },
            'Bild fehlt': <String, Object?>{...pictureRow, 'image': null},
            'Alternativtext fehlt': <String, Object?>{
              ...pictureRow,
              'image': <String, Object?>{...image, 'alt_text': ' '},
            },
            'keine Maße': <String, Object?>{
              ...pictureRow,
              'image': <String, Object?>{...image, 'height': 0},
            },
            'nicht aus unserem Speicher': <String, Object?>{
              ...pictureRow,
              'image': <String, Object?>{
                ...image,
                'large': 'https://fremd.invalid/x.jpg',
              },
            },
          };
      for (final MapEntry<String, Map<String, Object?>> entry
          in broken.entries) {
        expect(
          await load(<Map<String, Object?>>[entry.value, pictureRow]),
          hasLength(1),
          reason: entry.key,
        );
      }
    });

    test('eine Bildstelle braucht fünf Antworten für die Liste (F5)', () async {
      Map<String, Object?> spotRow(int choices) => <String, Object?>{
        ...pictureRow,
        'evaluation_type': 'region',
        'choices': <String>[for (int i = 0; i < choices; i++) 'Haus $i'],
        'choice_ids': <String>[for (int i = 0; i < choices; i++) 's$i'],
      };
      final List<Puzzle> read = await load(<Map<String, Object?>>[
        spotRow(4),
        spotRow(5),
      ]);
      expect(read.single.choices, hasLength(5));
      expect(read.single.form, PuzzleForm.region);
      // Ohne diese Ansicht stünde dort eine gewöhnliche Auswahl.
      expect(
        await repository(
          () => (
            200,
            <Object?>[
              <String, Object?>{...spotRow(5), 'image': null},
            ],
          ),
        ).puzzlesOfFact(11, 'de'),
        isEmpty,
      );
    });

    test('fehlt eine Angabe zur Quelle, gilt die vorsichtige', () async {
      final Puzzle puzzle = (await load(<Map<String, Object?>>[
        <String, Object?>{
          ...pictureRow,
          'image': <String, Object?>{...image}
            ..remove('credit_reveals_answer')
            ..remove('solvable_without_picture'),
        },
      ])).single;
      expect(puzzle.image!.creditRevealsAnswer, isTrue);
      expect(puzzle.image!.solvableWithoutPicture, isFalse);
    });
  });

  test('ein Bildrätsel am alten Weg wird nie zum leeren Textfeld', () async {
    // Diese App ist irgendwann selbst die alte Fassung. Der Server lässt
    // Bildrätsel bei `get_fact_puzzles` weg; vergisst er es, fehlt das Rätsel.
    final List<Puzzle> puzzles = await repository(
      () => (
        200,
        <Object?>[
          pictureRow,
          <String, Object?>{...row, 'evaluation_type': 'region'},
          <String, Object?>{...row, 'evaluation_type': 'choice'},
          row,
        ],
      ),
    ).puzzlesOfFact(11, 'de');
    expect(puzzles, hasLength(2));
  });

  group('submit_puzzle_answer', () {
    test('schickt Fassung, Sprache, Antwort und Kennung', () async {
      final PuzzleAnswerResult result = await submit(
        repository(
          () => (
            200,
            <String, Object?>{
              'api_version': 1,
              'data': <String, Object?>{
                'puzzle_id': 'p1',
                'correct': true,
                'already_solved': false,
                'attempts_left': null,
                'locked_until': null,
                'explanation': 'Darum.',
                'rewarded': true,
                'credited_coins': 10,
                'credited_xp': 0,
                'credited_score': 0,
                'coin_balance': 60,
                'xp': 25,
                'score': 25,
              },
            },
          ),
        ),
      );

      expect(requests.single.url.path, endsWith('/rpc/submit_puzzle_answer'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_puzzle_version_id': 'v1',
        'p_language': 'de',
        'p_answer': '16',
        'p_operation': 'op-1',
      });
      expect(result.correct, isTrue);
      expect(result.creditedCoins, 10);
      expect(result.coinBalance, 60);
      expect(result.xp, 25);
      expect(result.score, 25);
      expect(result.explanation, 'Darum.');
    });

    test('falsch mit Sperrzeit', () async {
      final PuzzleAnswerResult result = await submit(
        repository(
          () => (
            200,
            <String, Object?>{
              'data': <String, Object?>{
                'correct': false,
                'already_solved': false,
                'attempts_left': 0,
                'locked_until': '2026-12-17T12:00:00.5+02:00',
                'credited_coins': 0,
                'coin_balance': 0,
                'xp': 0,
                'score': 0,
              },
            },
          ),
        ),
      );
      expect(result.correct, isFalse);
      expect(result.attemptsLeft, 0);
      expect(result.lockedUntilUtc, DateTime.utc(2026, 12, 17, 10, 0, 0, 500));
    });
  });

  group('die Fläche einer Bildstelle (F5)', () {
    Future<List<List<ImagePoint>>> regionOf(
      Object? region, {
      bool correct = true,
    }) async => (await submit(
      repository(
        () => (
          200,
          <String, Object?>{
            'data': <String, Object?>{
              'correct': correct,
              'already_solved': false,
              'credited_coins': 0,
              'coin_balance': 0,
              'xp': 0,
              'score': 0,
              'region': region,
            },
          },
        ),
      ),
    )).region;

    const List<Object> square = <Object>[
      <int>[700, 200],
      <int>[900, 200],
      <int>[900, 400],
    ];

    test('kommt mit der richtigen Antwort', () async {
      expect(await regionOf(<Object>[square]), <List<ImagePoint>>[
        const <ImagePoint>[
          ImagePoint(700, 200),
          ImagePoint(900, 200),
          ImagePoint(900, 400),
        ],
      ]);
    });

    test('nach einer falschen zeigt die App sie nie', () async {
      expect(await regionOf(<Object>[square], correct: false), isEmpty);
    });

    test('unlesbar fehlt sie, die gebuchte Antwort zählt trotzdem', () async {
      for (final Object? broken in <Object?>[
        null,
        'quadrat',
        <Object>[
          <Object>[
            <int>[700, 200],
            <int>[900, 200],
          ],
        ],
        <Object>[
          <Object>[
            <int>[700, 200],
            <int>[1900, 200],
            <int>[900, 400],
          ],
        ],
      ]) {
        expect(await regionOf(broken), isEmpty, reason: '$broken');
      }
    });
  });

  group('Fehler', () {
    final Map<(String, String), Type> expected = <(String, String), Type>{
      ('42501', 'registered account required'): PuzzleSignInRequired,
      ('22023', 'published puzzle required'): PuzzleNotAvailable,
      ('22023', 'puzzle not available in this language'): PuzzleNotAvailable,
      ('22023', 'answer does not fit this puzzle'): PuzzleAnswerUnreadable,
      ('22023', 'puzzle version, language and bounded answer required'):
          PuzzleAnswerUnreadable,
      ('22023', 'hint not available'): PuzzleNotAvailable,
      ('40001', 'puzzle version is no longer current'): PuzzleOutdated,
      ('40001', 'hint price changed'): PuzzleHintPriceChanged,
      ('55000', 'puzzle attempts exhausted'): PuzzleAttemptsExhausted,
      ('55000', 'puzzle answer route already chosen'): PuzzleOtherRouteChosen,
      ('55000', 'not enough coins'): PuzzleHintTooExpensive,
      ('0A000', 'evaluation type not activated'): PuzzleNotAvailable,
      // Ein Serialisierungsfehler der Datenbank trägt denselben Code wie die
      // überholte Fassung. Nur der Wortlaut unterscheidet beide.
      ('40001', 'could not serialize access'): PuzzleUnavailable,
      ('57014', 'canceling statement'): PuzzleUnavailable,
    };
    for (final MapEntry<(String, String), Type> entry in expected.entries) {
      final (String code, String message) = entry.key;
      test('$code „$message“', () async {
        await expectLater(
          submit(repository(() => (400, error(code, message)))),
          throwsA(
            predicate<Object>((Object e) => e.runtimeType == entry.value),
          ),
        );
      });
    }

    test('die Sperre nennt ihr Ende', () async {
      await expectLater(
        submit(
          repository(
            () => (
              400,
              error(
                '55000',
                'puzzle attempts exhausted',
                '2026-12-17T10:00:00Z',
              ),
            ),
          ),
        ),
        throwsA(
          isA<PuzzleAttemptsExhausted>().having(
            (PuzzleAttemptsExhausted f) => f.lockedUntilUtc,
            'lockedUntilUtc',
            DateTime.utc(2026, 12, 17, 10),
          ),
        ),
      );
    });

    test('ohne Netz, zu spät und unlesbar heißt: Ausgang offen', () async {
      final List<_Respond> cases = <_Respond>[
        () => throw http.ClientException('offline'),
        () => Completer<(int, Object?)>().future,
        () => (200, <String, Object?>{'data': null}),
      ];
      for (final _Respond respond in cases) {
        await expectLater(
          submit(repository(respond)),
          throwsA(isA<PuzzleUnavailable>()),
        );
      }
    });
  });

  group('get_my_puzzle_progress', () {
    Map<String, Object?> entry(String id, {Object? solved, String? until}) =>
        <String, Object?>{
          'puzzle_id': id,
          'solved': solved ?? false,
          'locked_until': until,
          'attempts_left': (solved ?? false) == true ? null : 1,
        };

    test('liest gelöst und gesperrt, die Zeit in UTC', () async {
      final List<PuzzleProgress> progress = await repository(
        () => (
          200,
          <Object?>[
            entry('p1', solved: true),
            entry('p2', until: '2026-12-17T14:30:00+01:00'),
          ],
        ),
      ).myProgress();

      expect(requests.single.url.path, endsWith('/get_my_puzzle_progress'));
      expect(progress, <PuzzleProgress>[
        const PuzzleProgress(puzzleId: 'p1', isSolved: true),
        PuzzleProgress(
          puzzleId: 'p2',
          isSolved: false,
          lockedUntilUtc: DateTime.utc(2026, 12, 17, 13, 30),
          attemptsLeft: 1,
        ),
      ]);
    });

    test(
      'ein unlesbarer Eintrag ist ein Fehlschlag, kein „ungelöst“',
      () async {
        for (final Object? body in <Object?>[
          null,
          <Object?>[entry('p1', solved: 'ja')],
          <Object?>['p1'],
        ]) {
          await expectLater(
            repository(() => (200, body)).myProgress(),
            throwsA(isA<PuzzleUnavailable>()),
            reason: '$body',
          );
        }
      },
    );

    test('fehlt die Funktion noch, ebenso', () async {
      // Die echte Datenbank, solange die Migration dort wartet.
      await expectLater(
        repository(
          () => (404, error('PGRST202', 'function not found')),
        ).myProgress(),
        throwsA(isA<PuzzleUnavailable>()),
      );
    });
  });

  group('Tipps', () {
    test('die Liste trägt Preis und Text nur für aufgedeckte', () async {
      final List<PuzzleHint> hints = await repository(
        () => (
          200,
          <Object?>[
            <String, Object?>{
              'number': 1,
              'price': 0,
              'bought': true,
              'text': 'Schau hoch.',
            },
            <String, Object?>{
              'number': 2,
              'price': 3,
              'bought': false,
              'text': null,
            },
          ],
        ),
      ).hints(versionId: 'v1', languageCode: 'de');

      expect(hints[0].text, 'Schau hoch.');
      expect(hints[0].isOpen, isTrue);
      expect(hints[1].price, 3);
      expect(hints[1].isOpen, isFalse);
    });

    test('das Aufdecken nennt den gezeigten Preis', () async {
      final PuzzleHintPurchase purchase =
          await repository(
            () => (
              200,
              <String, Object?>{
                'data': <String, Object?>{
                  'number': 2,
                  'text': 'Norden.',
                  'already_bought': false,
                  'paid_coins': 3,
                  'coin_balance': 7,
                },
              },
            ),
          ).revealHint(
            versionId: 'v1',
            languageCode: 'de',
            number: 2,
            shownPrice: 3,
            operationId: 'op-2',
          );

      expect(requests.single.url.path, endsWith('/rpc/buy_puzzle_hint'));
      expect(jsonDecode(requests.single.body), <String, Object?>{
        'p_puzzle_version_id': 'v1',
        'p_language': 'de',
        'p_number': 2,
        'p_shown_price': 3,
        'p_operation': 'op-2',
      });
      expect(purchase.paidCoins, 3);
      expect(purchase.coinBalance, 7);
    });
  });
}
