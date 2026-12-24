import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Bilder der Redaktion und Bildrätsel (P128).
///
/// CI startet hier weder Speicher noch Edge Functions. Die Dateien sind deshalb
/// Zeilen in `storage.objects`; das Hochladen prüfen
/// `supabase/functions/tests/editor-pictures-test.ts` und der Begleittext.
void pictureContract(World Function() world) {
  late int factId;

  /// Ein neues Bild der Redaktion, noch ohne Dateien.
  Future<String> picture([
    Map<String, Object?> more = const <String, Object?>{},
  ]) async {
    final Map<String, Object?> made = await world().editor.command(
      'register_picture',
      <String, Object?>{
        'p_payload': <String, Object?>{
          'file_sha256': 'a' * 64,
          'title': 'Blick zum Turm',
          'author': 'Erika Beispiel',
          'license': 'CC BY-SA 4.0',
          'license_url': 'https://creativecommons.org/licenses/by-sa/4.0/',
          'source_url': 'https://bilder.invalid/turm',
          'texts': <Object?>[
            <String, Object?>{
              'language_code': 'de',
              'alt_text': 'Eine Häuserzeile',
              'year_label': 'um 1890',
            },
            <String, Object?>{
              'language_code': 'en',
              'alt_text': 'A row of houses',
              'year_label': 'around 1890',
            },
          ],
          ...more,
        },
      },
    );
    return made['media_id']! as String;
  }

  /// Legt zu [ids] die Dateien ab und schließt ab, wie es die Edge Function tut.
  /// Zusammen, weil jeder Aufruf der CLI Sekunden kostet.
  Future<void> finish(List<String> ids) async {
    final String list = ids.map((String id) => "'$id'").join(',');
    await world().stack.sql('''
insert into storage.objects (bucket_id, name, metadata)
select 'published-media', id || size, '{"size":300,"mimetype":"image/jpeg"}'
from unnest(array[$list]) id, unnest(array['_1600.jpg', '_800.jpg']) size
returning name''');
    await world().stack.sql('''
select public.finish_picture(id::uuid,
  '{"byte_size":300,"width":1600,"height":1200,"sha256":"${'b' * 64}"}',
  '{"byte_size":300,"width":800,"height":600,"sha256":"${'c' * 64}"}')
from unnest(array[$list]) id''');
  }

  String address(String id, int size) =>
      '${world().stack.url}/storage/v1/object/public/published-media/'
      '${id}_$size.jpg';

  setUpAll(() async {
    // Jeder Lauf braucht einen Fakt, an dem noch kein Bild hängt.
    final List<Map<String, Object?>> free = await world().stack.sql('''
select f.id from app.facts f where f.status = 'published'
  and f.origin = 'editorial'
  and not exists (select 1 from app.fact_media m where m.fact_id = f.id)
order by f.id desc limit 1''');
    factId = (free.single['id']! as num).toInt();
  });

  test('ein Gast liest Titelbild, Damals und Heute', () async {
    final Device guest = world().guest;
    expect(await guest.thenAndNow.of(FactId(factId)), isNull);

    final String hero = await picture();
    final String old = await picture(<String, Object?>{
      'view_lat': 51.5,
      'view_lng': 9.9,
      'view_bearing': 45,
    });
    final String now = await picture();
    await finish(<String>[hero, old, now]);
    for (final (String media, String role, String? today)
        in <(String, String, String?)>[
          (hero, 'hero', null),
          (old, 'historical', now),
        ]) {
      await world().editor.command('attach_fact_media', <String, Object?>{
        'p_fact_id': factId,
        'p_media_id': media,
        'p_role': role,
        'p_counterpart_media_id': today,
      });
    }

    final ThenAndNow pair = (await guest.thenAndNow.of(FactId(factId)))!;
    expect('${pair.then.large}', address(old, 1600));
    expect('${pair.now!.small}', address(now, 800));
    expect(pair.then.textIn('en').year, 'around 1890');
    expect('${pair.then.licenseUrl}', contains('creativecommons.org'));
    expect(pair.standpoint!.bearing, 45);

    final Fact fact = (await guest.facts.fetchFactById(
      FactId(factId),
    )).facts.single;
    expect(fact.media!.imageUrl, address(hero, 1600));
    expect(fact.media!.textFor('de').altText, 'Eine Häuserzeile');
    expect(fact.media!.textFor('en').altText, 'A row of houses');
  });

  test('eine Bildstelle: danebengetippt, gelöst, einmal belohnt', () async {
    final Device ines = await world().person('ines');
    final String media = await picture();
    await finish(<String>[media]);
    final Map<String, Object?> draft = await world().editor.command(
      'save_editor_puzzle_draft',
      <String, Object?>{
        'p_id': null,
        'p_fact_id': factId,
        'p_expected_version': 0,
        'p_payload': <String, Object?>{
          'payload_version': 1,
          'presentation_type': 'hotspot',
          'evaluation_type': 'choice',
          'difficulty': 'mittel',
          'texts': <Object?>[
            for (final String language in <String>['de', 'en'])
              <String, Object?>{
                'language_code': language,
                'question': 'Wo? $language',
                'choices': <Object?>[
                  for (int n = 1; n <= 5; n++)
                    <String, Object?>{
                      'id': 'c$n',
                      'position': n,
                      'label': 'Stelle $n',
                    },
                ],
                'solution': <String, Object?>{
                  'correct_choice_id': 'c2',
                  'explanation': 'Darum.',
                },
              },
          ],
        },
      },
    );
    final String versionId = draft['puzzle_version_id']! as String;
    await world().editor.command('set_puzzle_picture', <String, Object?>{
      'p_id': draft['puzzle_id'],
      'p_expected_version': 1,
      'p_media_id': media,
      'p_region': <String, Object?>{
        'margin': 10,
        'polygons': <Object?>[
          <Object?>[
            <int>[400, 400],
            <int>[600, 400],
            <int>[600, 600],
            <int>[400, 600],
          ],
        ],
      },
      'p_solvable_without_picture': false,
      'p_credit_reveals_answer': true,
    });
    await world().editor.command('publish_puzzle', <String, Object?>{
      'p_id': draft['puzzle_id'],
      'p_version_id': versionId,
      'p_expected_version': 2,
      'p_reason': 'Serververtrag',
    });

    // Die Vorgängerfassung der App bekommt es nicht zu sehen.
    expect(
      (await ines.puzzles.puzzlesOfFact(
        factId,
        'de',
      )).where((Puzzle p) => p.versionId == versionId),
      isEmpty,
    );
    final Puzzle puzzle = (await ines.puzzles.picturePuzzlesOfFact(
      factId,
      'en',
    )).singleWhere((Puzzle p) => p.versionId == versionId);
    expect(puzzle.form, PuzzleForm.region);
    expect(puzzle.choices, hasLength(5));
    expect('${puzzle.image!.large}', address(media, 1600));
    expect(puzzle.image!.altText, 'A row of houses');

    Future<PuzzleAnswerResult> answer(String text) => ines.puzzles.submitAnswer(
      versionId: versionId,
      languageCode: 'de',
      answer: text,
      operationId: newOperationId(),
    );
    expect((await answer(const ImagePoint(100, 100).wire)).correct, isFalse);
    final PuzzleAnswerResult hit = await answer(
      const ImagePoint(500, 500).wire,
    );
    expect(hit.correct, isTrue);
    expect(hit.creditedCoins, greaterThan(0));
    expect((await answer(const ImagePoint(500, 500).wire)).creditedCoins, 0);
    await expectLater(answer('5000;1'), throwsA(isA<PuzzleAnswerUnreadable>()));
  });
}
