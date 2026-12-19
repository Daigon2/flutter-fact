import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';

import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_kiosk`, `buy_cosmetic_item` und
/// `get_my_level_rewards` (Migration `20261219090000_kiosk_level_rewards`)
/// sowie `get_my_customization` und `set_equipment` (Migration
/// `20261023094152_public_progression_foundation`), P44b.
///
/// Fehlercodes und Wortlaute stehen in der Migration und in
/// `docs/rebuild/p44-kiosk.md`; `supabase_kiosk_repository_test` liest sie
/// dort nach. Alles, was nicht eindeutig „abgelehnt“ heißt, ist
/// [KioskUnreachable]: dann ist offen, was passiert ist, und der Kauf darf
/// mit derselben Operation wiederholt werden.
class SupabaseKioskRepository implements KioskRepository {
  /// Erzeugt den Adapter.
  SupabaseKioskRepository(this._client);

  /// Katalog mit Preis und Besitz.
  static const String catalogFunction = 'get_kiosk';

  /// Kaufen.
  static const String buyFunction = 'buy_cosmetic_item';

  /// Auswahl lesen (dieselbe Funktion wie die Vitrine, P62).
  static const String customizationFunction = 'get_my_customization';

  /// Anziehen.
  static const String equipFunction = 'set_equipment';

  /// Level-Münzen.
  static const String levelRewardsFunction = 'get_my_level_rewards';

  static const Duration _timeout = Duration(seconds: 15);

  final SupabaseClient _client;

  @override
  Future<KioskCatalog> catalog(String? account) async {
    if (account == null) {
      return bundledGuestKioskCatalog;
    }
    final Object? answer = await _call(account, catalogFunction);
    return _read(() {
      final Map<String, Object?> map = answer! as Map<String, Object?>;
      return KioskCatalog(
        level: (map['level'] as num?)?.toInt(),
        coinBalance: (map['coin_balance'] as num?)?.toInt(),
        items: List<KioskItem>.unmodifiable(<KioskItem>[
          for (final Map<String, Object?> row in _rows(map['items']))
            KioskItem(
              id: row['item_id']! as String,
              key: row['item_key']! as String,
              slot: row['slot']! as String,
              price: (row['price']! as num).toInt(),
              label: row['label'] as String? ?? '',
              minLevel: (row['min_level'] as num?)?.toInt(),
              requiredCity: row['required_city'] as String?,
              requiredStories: (row['required_stories'] as num?)?.toInt(),
              owned: row['owned']! as bool,
            ),
        ]),
      );
    });
  }

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async {
    final Object? answer = await _call(
      account,
      buyFunction,
      params: <String, Object?>{
        'p_item_id': itemId,
        'p_shown_price': shownPrice,
        'p_operation': operationId,
      },
    );
    return _read(() {
      final Map<String, Object?> data =
          (answer! as Map<String, Object?>)['data']! as Map<String, Object?>;
      return KioskPurchase(
        itemKey: data['item_key']! as String,
        slot: data['slot']! as String,
        alreadyOwned: data['already_owned']! as bool,
        paidCoins: (data['paid_coins']! as num).toInt(),
        coinBalance: (data['coin_balance']! as num).toInt(),
      );
    });
  }

  @override
  Future<KioskEquipment> equipment(String account) async {
    final Object? answer = await _call(account, customizationFunction);
    return _read(() {
      final Map<String, Object?> map = answer! as Map<String, Object?>;
      return KioskEquipment(
        version: (map['version']! as num).toInt(),
        itemsBySlot: Map<String, String>.unmodifiable(<String, String>{
          for (final Map<String, Object?> row in _rows(map['equipment']))
            row['slot']! as String: row['item_key']! as String,
        }),
        ownedKeys: Set<String>.unmodifiable(<String>{
          for (final Map<String, Object?> row in _rows(map['owned_items']))
            row['item_key']! as String,
        }),
      );
    });
  }

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async {
    // Eine neue Operation je Wunsch: die Fassung macht den Aufruf ohnehin
    // eindeutig, ein Wiederholen nach einem Fehler liest erst neu.
    await _call(
      account,
      equipFunction,
      params: <String, Object?>{
        'p_slot': slot,
        'p_item_id': itemId,
        'p_expected_version': expectedVersion,
        'p_operation': newOperationId(),
      },
    );
    return equipment(account);
  }

  @override
  Future<LevelRewards> levelRewards(String account) async {
    final Object? answer = await _call(account, levelRewardsFunction);
    return _read(() {
      final Map<String, Object?> map = answer! as Map<String, Object?>;
      return LevelRewards(
        xp: (map['xp']! as num).toInt(),
        level: (map['level']! as num).toInt(),
        steps: List<LevelReward>.unmodifiable(<LevelReward>[
          for (final Map<String, Object?> row in _rows(map['levels']))
            LevelReward(
              level: (row['level']! as num).toInt(),
              minXp: (row['min_xp']! as num).toInt(),
              coins: (row['coins']! as num).toInt(),
              paidCoins: (row['paid_coins'] as num?)?.toInt(),
            ),
        ]),
      );
    });
  }

  Future<Object?> _call(
    String account,
    String function, {
    Map<String, Object?>? params,
  }) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      throw translateKioskError(
        error.code,
        error.message,
        error.details,
        function: function,
      );
    } on Object catch (error) {
      throw KioskUnreachable(error.runtimeType.toString());
    }
    _ensureAccount(account);
    return answer;
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const KioskAccountChanged();
    }
  }

  static T _read<T>(T Function() read) {
    try {
      return read();
    } on Object {
      throw const KioskUnreachable('unreadable');
    }
  }

  static List<Map<String, Object?>> _rows(Object? raw) =>
      <Map<String, Object?>>[
        for (final Object? row in raw as List<Object?>? ?? const <Object?>[])
          row! as Map<String, Object?>,
      ];
}

/// Übersetzt einen Fehler des Servers, Codes und Wortlaute aus der
/// Migration. Öffentlich nur für den Test.
KioskFailure translateKioskError(
  String? code,
  String message,
  Object? details, {
  required String function,
}) {
  final int? number = int.tryParse('${details ?? ''}');
  return switch ((code, message)) {
    ('42501', _) when function != SupabaseKioskRepository.equipFunction =>
      const KioskNeedsAccount(),
    ('42501', 'registered account required') => const KioskNeedsAccount(),
    ('40001', 'item price changed') => KioskPriceChanged(number),
    ('40001', 'customization version conflict') => const KioskEquipConflict(),
    ('55000', 'not enough coins') => KioskNotEnoughCoins(number),
    ('55000', 'level required') => KioskLevelRequired(number),
    ('55000', 'city stories required') => KioskCityStoriesRequired(number),
    ('22023', _) || ('42501', _) => KioskRejected(code!),
    _ => KioskUnreachable('server_${code ?? 'unknown'}'),
  };
}
