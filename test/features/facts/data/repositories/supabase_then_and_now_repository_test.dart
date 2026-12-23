import 'dart:convert';

import 'package:fact_app/features/facts/data/repositories/supabase_then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_fact_media` (P128), ohne ein Byte im Netz.
void main() {
  const String then = '7d0f0a52-0000-4000-8000-000000000001';
  const String now = '7d0f0a52-0000-4000-8000-000000000002';
  late List<http.Request> requests;
  setUp(() => requests = <http.Request>[]);

  Future<ThenAndNow?> of(Object? body, {int status = 200}) {
    final SupabaseClient client = SupabaseClient(
      'http://127.0.0.1:55621',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: <String, String>{'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseThenAndNowRepository(client).of(const FactId(11));
  }

  Map<String, Object?> picture(String id) => <String, Object?>{
    'small': 'published-media/${id}_480.jpg',
    'large': 'published-media/${id}_1600.jpg',
    'width': 1600,
    'height': 1200,
    'title': 'Blick zum Turm',
    'author': 'Erika Beispiel',
    'license': 'CC BY-SA 4.0',
    'license_url': 'https://creativecommons.org/licenses/by-sa/4.0/',
    'source_url': 'https://bilder.invalid/turm',
    'texts': <String, Object?>{
      'de': <String, Object?>{
        'alt_text': 'Eine Häuserzeile',
        'caption': 'Der Markt',
        'year_label': 'um 1890',
        'changes_note': 'zugeschnitten',
      },
      'en': <String, Object?>{
        'alt_text': 'A row of houses',
        'caption': null,
        'year_label': 'around 1890',
        'changes_note': null,
      },
    },
  };
  final Map<String, Object?> hero = <String, Object?>{
    ...picture('7d0f0a52-0000-4000-8000-000000000003'),
    'role': 'hero',
  };
  final Map<String, Object?> old = <String, Object?>{
    ...picture(then),
    'role': 'historical',
    'view_lat': 48.1,
    'view_lng': 11,
    'view_bearing': 45,
    'today': picture(now),
  };

  test('liest beide Bilder, alle Sprachen und den Standpunkt', () async {
    final ThenAndNow read = (await of(<Object?>[hero, old]))!;

    expect(requests.single.url.path, endsWith('/rpc/get_fact_media'));
    expect(jsonDecode(requests.single.body), <String, Object?>{
      'p_fact_id': 11,
    });
    const String bucket =
        'http://127.0.0.1:55621/storage/v1/object/public/published-media';
    expect('${read.then.small}', '$bucket/${then}_480.jpg');
    expect('${read.then.large}', '$bucket/${then}_1600.jpg');
    expect('${read.now!.large}', '$bucket/${now}_1600.jpg');
    expect((read.then.width, read.then.height), (1600, 1200));
    expect(read.then.title, 'Blick zum Turm');
    expect(read.then.author, 'Erika Beispiel');
    expect(read.then.license, 'CC BY-SA 4.0');
    expect('${read.then.licenseUrl}', contains('by-sa/4.0'));
    expect('${read.then.sourceUrl}', 'https://bilder.invalid/turm');
    final PlacePictureText german = read.then.textIn('de');
    expect(
      (german.year, german.altText, german.caption, german.changes),
      ('um 1890', 'Eine Häuserzeile', 'Der Markt', 'zugeschnitten'),
    );
    expect(read.then.textIn('en').year, 'around 1890');
    expect(read.then.textIn('en').caption, isNull);
    expect(read.standpoint!.at.latitude, 48.1);
    expect(read.standpoint!.at.longitude, 11);
    expect(read.standpoint!.bearing, 45);
  });

  test('ohne Damals-Bild gibt es nichts, auch mit Titelbild', () async {
    expect(await of(<Object?>[]), isNull);
    expect(await of(<Object?>[hero]), isNull);
  });

  test('ohne Heute-Bild und Standpunkt bleibt das alte Bild', () async {
    final ThenAndNow read = (await of(<Object?>[
      <String, Object?>{
        ...old,
        'today': null,
        'view_lat': null,
        'view_lng': null,
        'view_bearing': null,
      },
    ]))!;
    expect(read.now, isNull);
    expect(read.standpoint, isNull);
  });

  test('ein unbrauchbares Heute-Bild kostet nicht das alte', () async {
    final ThenAndNow read = (await of(<Object?>[
      <String, Object?>{
        ...old,
        'today': <String, Object?>{...picture(now), 'width': 0},
      },
    ]))!;
    expect(read.now, isNull);
  });

  test('eine fremde Adresse wird nicht geladen', () async {
    for (final String address in <String>[
      'https://fremd.invalid/x.jpg',
      'published-media/../geheim/x_480.jpg',
      'submission-photos/${then}_480.jpg',
      '',
    ]) {
      expect(
        await of(<Object?>[
          <String, Object?>{...old, 'small': address},
        ]),
        isNull,
        reason: address,
      );
    }
  });

  test('sagt der Server nein, wirft der Adapter', () async {
    await expectLater(
      of(<String, Object?>{'code': 'PGRST202', 'message': 'x'}, status: 404),
      throwsA(isA<PostgrestException>()),
    );
  });
}
