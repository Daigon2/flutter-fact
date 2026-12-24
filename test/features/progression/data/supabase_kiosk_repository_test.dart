import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/data/supabase_kiosk_repository.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/in_memory_pkce_storage.dart';

/// Der Adapter auf Kiosk, Auswahl und Level-Münzen (P44b), dazu der
/// Vertrag mit den Migrationen.
void main() {
  const String anna = '11111111-1111-4111-8111-111111111111';
  const String bert = '22222222-2222-4222-8222-222222222222';
  const String navyId = 'aaaaaaaa-0000-4000-8000-000000000001';
  const String operation = 'bbbbbbbb-0000-4000-8000-000000000001';

  late List<http.Request> calls;
  setUp(() => calls = <http.Request>[]);

  http.Response reply(http.Request request, Object? body, {int status = 200}) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: <String, String>{'content-type': 'application/json'},
        request: request,
      );

  http.Response error(
    http.Request request,
    String code,
    String message, [
    String? details,
  ]) => reply(request, <String, Object?>{
    'code': code,
    'message': message,
    'details': details,
    'hint': null,
  }, status: 400);

  Future<SupabaseKioskRepository> repository({
    String? signedInAs = anna,
    http.Response Function(http.Request request)? onRpc,
  }) async {
    final String? user = signedInAs;
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return reply(request, <String, Object?>{
            'access_token': 'token-$user',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'r',
            'user': <String, Object?>{
              'id': user,
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
              'app_metadata': <String, Object?>{},
              'user_metadata': <String, Object?>{},
            },
          });
        }
        calls.add(request);
        return onRpc?.call(request) ?? reply(request, null);
      }),
    );
    addTearDown(client.dispose);
    if (signedInAs != null) {
      await client.auth.signInWithPassword(email: 'a@b.de', password: 'x');
    }
    return SupabaseKioskRepository(client);
  }

  Map<String, Object?> body(http.Request request) =>
      jsonDecode(request.body) as Map<String, Object?>;

  test('liest den Katalog mit Level, Guthaben, Preis und Besitz', () async {
    final KioskCatalog catalog = await (await repository(
      onRpc: (r) => reply(r, <String, Object?>{
        'level': 3,
        'coin_balance': 420,
        'items': <Object?>[
          <String, Object?>{
            'item_id': navyId,
            'item_key': 'shirt_navy',
            'slot': 'shirt',
            'label': 'T-Shirt Marineblau',
            'price': 100,
            'min_level': null,
            'required_city': null,
            'required_stories': null,
            'owned': true,
          },
          <String, Object?>{
            'item_id': 'x',
            'item_key': 'head_tracht',
            'slot': 'head',
            'label': 'Trachtenhut',
            'price': 800,
            'min_level': 4,
            'required_city': 'muenchen',
            'required_stories': 10,
            'owned': false,
          },
        ],
      }),
    )).catalog(anna);
    expect(calls.single.url.path, endsWith('/rpc/get_kiosk'));
    expect(catalog.level, 3);
    expect(catalog.coinBalance, 420);
    expect(catalog.isAccount, isTrue);
    expect(catalog.items.first.id, navyId);
    expect(catalog.items.first.owned, isTrue);
    expect(catalog.items.last.minLevel, 4);
    expect(catalog.items.last.requiredCity, 'muenchen');
    expect(catalog.items.last.requiredStories, 10);
  });

  test('ein Gast bekommt den gebündelten Katalog, ohne Anfrage', () async {
    final KioskCatalog catalog = await (await repository(
      signedInAs: null,
    )).catalog(null);
    expect(calls, isEmpty);
    expect(catalog.isAccount, isFalse);
    expect(catalog.items, hasLength(28));
  });

  test('kauft mit Teil, gezeigtem Preis und Operation', () async {
    final KioskPurchase purchase = await (await repository(
      onRpc: (r) => reply(r, <String, Object?>{
        'api_version': 1,
        'operation_id': operation,
        'entity_version': null,
        'data': <String, Object?>{
          'item_id': navyId,
          'item_key': 'shirt_navy',
          'slot': 'shirt',
          'already_owned': false,
          'paid_coins': 100,
          'coin_balance': 320,
        },
      }),
    )).buy(anna, itemId: navyId, shownPrice: 100, operationId: operation);
    expect(calls.single.url.path, endsWith('/rpc/buy_cosmetic_item'));
    expect(body(calls.single), <String, Object?>{
      'p_item_id': navyId,
      'p_shown_price': 100,
      'p_operation': operation,
    });
    expect(purchase.itemKey, 'shirt_navy');
    expect(purchase.paidCoins, 100);
    expect(purchase.coinBalance, 320);
    expect(purchase.alreadyOwned, isFalse);
  });

  group('Fehler beim Kaufen', () {
    Future<Object?> failure(http.Response Function(http.Request) onRpc) async {
      try {
        await (await repository(
          onRpc: onRpc,
        )).buy(anna, itemId: navyId, shownPrice: 100, operationId: operation);
      } on KioskFailure catch (e) {
        return e;
      }
      return null;
    }

    test('40001 nennt den Serverpreis', () async {
      expect(
        await failure((r) => error(r, '40001', 'item price changed', '150')),
        isA<KioskPriceChanged>().having((e) => e.price, 'price', 150),
      );
    });

    test('55000 trennt Guthaben, Level und Stadt', () async {
      expect(
        await failure((r) => error(r, '55000', 'not enough coins', '20')),
        isA<KioskNotEnoughCoins>().having((e) => e.balance, 'balance', 20),
      );
      expect(
        await failure((r) => error(r, '55000', 'level required', '5')),
        isA<KioskLevelRequired>().having((e) => e.level, 'level', 5),
      );
      expect(
        await failure((r) => error(r, '55000', 'city stories required', '3')),
        isA<KioskCityStoriesRequired>().having((e) => e.missing, 'n', 3),
      );
    });

    test('42501 braucht ein Konto, 22023 ist abgelehnt', () async {
      expect(
        await failure((r) => error(r, '42501', 'registered account required')),
        isA<KioskNeedsAccount>(),
      );
      expect(
        await failure((r) => error(r, '22023', 'item not for sale')),
        isA<KioskRejected>(),
      );
    });

    test('ohne Antwort oder mit Unbekanntem ist der Ausgang offen', () async {
      expect(
        await failure((r) => throw http.ClientException('offline')),
        isA<KioskUnreachable>(),
      );
      expect(
        await failure(
          (r) => reply(r, <String, Object?>{'code': 'XX000'}, status: 500),
        ),
        isA<KioskUnreachable>(),
      );
      expect(
        await failure((r) => reply(r, <String, Object?>{'data': null})),
        isA<KioskUnreachable>(),
      );
    });
  });

  test('ohne Konto oder mit anderem Konto keine Anfrage', () async {
    await expectLater(
      (await repository(signedInAs: null)).catalog(anna),
      throwsA(isA<KioskAccountChanged>()),
    );
    await expectLater(
      (await repository()).levelRewards(bert),
      throwsA(isA<KioskAccountChanged>()),
    );
    expect(calls, isEmpty);
  });

  test('zieht an über set_equipment und liest die Auswahl neu', () async {
    final KioskEquipment equipment = await (await repository(
      onRpc: (r) => r.url.path.endsWith('/rpc/set_equipment')
          ? reply(r, <String, Object?>{'entity_version': 4, 'data': null})
          : reply(r, <String, Object?>{
              'version': 4,
              'equipment': <Object?>[
                <String, Object?>{
                  'slot': 'shirt',
                  'item_id': navyId,
                  'item_key': 'shirt_navy',
                  'label': 'T-Shirt Marineblau',
                },
              ],
              'selected_medals': <Object?>[],
              'owned_items': <Object?>[],
              'earned_medals': <Object?>[],
            }),
    )).equip(anna, slot: 'shirt', itemId: navyId, expectedVersion: 3);
    expect(calls.first.url.path, endsWith('/rpc/set_equipment'));
    final Map<String, Object?> sent = body(calls.first);
    expect(sent['p_slot'], 'shirt');
    expect(sent['p_item_id'], navyId);
    expect(sent['p_expected_version'], 3);
    expect(sent['p_operation'], isA<String>());
    expect(calls.last.url.path, endsWith('/rpc/get_my_customization'));
    expect(equipment.version, 4);
    expect(equipment.itemsBySlot, <String, String>{'shirt': 'shirt_navy'});
  });

  test('P70: Besitz aus owned_items, auch für Teile im Entwurf', () async {
    final KioskEquipment equipment = await (await repository(
      onRpc: (r) => reply(r, <String, Object?>{
        'version': 2,
        'equipment': <Object?>[],
        'selected_medals': <Object?>[],
        'owned_items': <Object?>[
          <String, Object?>{
            'item_id': navyId,
            'item_key': 'shirt_navy',
            'slot': 'shirt',
            'label': 'T-Shirt Marineblau',
            'public_safe': true,
            'status': 'draft',
          },
        ],
        'earned_medals': <Object?>[],
      }),
    )).equipment(anna);
    expect(calls.single.url.path, endsWith('/rpc/get_my_customization'));
    expect(equipment.ownedKeys, <String>{'shirt_navy'});
  });

  test('eine geänderte Auswahl meldet sich als Konflikt', () async {
    await expectLater(
      (await repository(
        onRpc: (r) => error(r, '40001', 'customization version conflict'),
      )).equip(anna, slot: 'shirt', itemId: null, expectedVersion: 1),
      throwsA(isA<KioskEquipConflict>()),
    );
  });

  test('liest die Level-Münzen', () async {
    final LevelRewards rewards = await (await repository(
      onRpc: (r) => reply(r, <String, Object?>{
        'xp': 130,
        'level': 3,
        'levels': <Object?>[
          <String, Object?>{
            'level': 1,
            'min_xp': 0,
            'coins': 0,
            'paid_coins': null,
            'paid_at': null,
          },
          <String, Object?>{
            'level': 2,
            'min_xp': 50,
            'coins': 50,
            'paid_coins': 50,
            'paid_at': '2026-12-19T10:00:00+00:00',
          },
        ],
      }),
    )).levelRewards(anna);
    expect(calls.single.url.path, endsWith('/rpc/get_my_level_rewards'));
    expect(rewards.level, 3);
    expect(rewards.steps.last.paidCoins, 50);
    expect(rewards.steps.first.paidCoins, isNull);
    expect(rewards.coinsFor(2), 50);
  });

  group('Vertrag mit den Migrationen', () {
    final String kiosk = File(
      'supabase/migrations/20261219090000_kiosk_level_rewards.sql',
    ).readAsStringSync();
    final String foundation = File(
      'supabase/migrations/20261023094152_public_progression_foundation.sql',
    ).readAsStringSync();

    test('Namen und Parameter', () {
      expect(
        kiosk,
        contains(
          'create function public.${SupabaseKioskRepository.catalogFunction}()',
        ),
      );
      expect(
        kiosk,
        contains(
          'create function public.${SupabaseKioskRepository.buyFunction}'
          '(p_item_id uuid,p_shown_price bigint,p_operation uuid)',
        ),
      );
      expect(
        kiosk,
        contains(
          'create function public.'
          '${SupabaseKioskRepository.levelRewardsFunction}()',
        ),
      );
      expect(
        foundation,
        contains(
          'create function public.${SupabaseKioskRepository.equipFunction}'
          '(p_slot text,p_item_id uuid,p_expected_version bigint,'
          'p_operation uuid)',
        ),
      );
      expect(
        foundation,
        contains(
          'create function public.'
          '${SupabaseKioskRepository.customizationFunction}()',
        ),
      );
    });

    test('die Schlüssel der Antworten, die der Adapter liest', () {
      for (final String key in <String>[
        "'level',",
        "'coin_balance',",
        "'items',",
        "'item_id',i.id,'item_key',i.key,'slot',i.slot_id",
        "'label',i.label,'price',p.coins",
        "'min_level',p.min_level,'required_city',p.required_city_slug,",
        "'required_stories',p.required_stories",
        "'owned',",
        "'already_owned',had_it,'paid_coins',paid,'coin_balance'",
        "'xp',total_xp,'level',",
        "'levels',",
        "'level',l.level,'min_xp',l.min_xp",
        "'paid_coins',w.coin_delta",
        "command_finish(p_operation,'buy_cosmetic_item'",
      ]) {
        expect(kiosk, contains(key), reason: key);
      }
      expect(
        foundation,
        contains(
          "jsonb_build_object('slot',e.slot_id,'item_id',i.id,"
          "'item_key',i.key",
        ),
      );
    });

    test('Fehlercodes und Wortlaute', () {
      for (final String raise in <String>[
        "errcode='40001',message='item price changed',detail=price.coins",
        "errcode='55000',message='not enough coins',detail=",
        "errcode='55000',message='level required',detail=price.min_level",
        "errcode='55000',message='city stories required',detail=",
        "errcode='22023',message='item not for sale'",
      ]) {
        expect(kiosk, contains(raise), reason: raise);
      }
      expect(
        foundation,
        contains("errcode='40001',message='customization version conflict'"),
      );
    });

    test('der Katalog für Gäste ist das, was die Migration verkauft', () {
      // ('key','slot','Name',Preis,Level,Stadt,Geschichten)
      final RegExp row = RegExp(
        r"\('(\w+)','(\w+)','[^']*',(\d+),(null|\d+),(null|'\w+'),"
        r'(null|\d+)\)',
      );
      // Drei Level hat P144 gesenkt: ('key',Level::smallint)
      final Map<String, String> lowered = <String, String>{
        for (final RegExpMatch m
            in RegExp(r"\('(\w+)',(\d+)::smallint\)").allMatches(
              File(
                'supabase/migrations/20261223118000_kiosk_levels.sql',
              ).readAsStringSync(),
            ))
          m[1]!: m[2]!,
      };
      expect(lowered, hasLength(3));
      final List<String> forSale = <String>[
        for (final RegExpMatch m in row.allMatches(kiosk))
          if (m[5] == 'null' && m[2] != 'sticker')
            '${m[1]}|${m[2]}|${m[3]}|${lowered[m[1]] ?? m[4]}',
      ];
      expect(forSale, hasLength(28));
      expect(
        bundledGuestKioskCatalog.items
            .map((i) => '${i.key}|${i.slot}|${i.price}|${i.minLevel}')
            .toSet(),
        forSale.toSet(),
      );
      // Reihenfolge wie `get_kiosk`: Platz, Preis, Schlüssel.
      final List<KioskItem> sorted =
          <KioskItem>[...bundledGuestKioskCatalog.items]..sort(
            (a, b) => a.slot != b.slot
                ? a.slot.compareTo(b.slot)
                : a.price != b.price
                ? a.price.compareTo(b.price)
                : a.key.compareTo(b.key),
          );
      expect(
        bundledGuestKioskCatalog.items.map((i) => i.key),
        sorted.map((i) => i.key),
      );
      expect(kiosk, contains('order by s.id,p.coins,i.key'));
    });

    test('P144: jedes Teil ist mit zwei Städten erreichbar', () {
      // München und Göttingen zusammen bringen Level 6, siehe
      // docs/rebuild/p121-vorschlag-coins-und-level.md.
      for (final KioskItem item in bundledGuestKioskCatalog.items) {
        expect(item.minLevel ?? 1, lessThanOrEqualTo(6), reason: item.key);
      }
    });

    test('die Levelkurve der App ist private.levels', () {
      final RegExpMatch insert = RegExp(
        r'insert into private\.levels\(level,min_xp\) values([^;]+);',
      ).firstMatch(kiosk)!;
      final List<int> thresholds = <int>[
        for (final RegExpMatch m in RegExp(
          r'\((\d+),(\d+)\)',
        ).allMatches(insert[1]!))
          int.parse(m[2]!),
      ];
      expect(levelThresholds, thresholds);
      expect(levelTiers.map((t) => t.xp), thresholds);
    });
  });
}
