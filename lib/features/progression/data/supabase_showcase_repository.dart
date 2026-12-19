import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `public.get_my_customization` und
/// `public.set_showcase_medal` (P62, Migration
/// `20261023094152_public_progression_foundation`).
///
/// Der Server will die Kennung der Medaille, die App kennt nur ihren
/// Schlüssel. Die Kennung steht in `earned_medals` derselben Antwort, darum
/// liest [select] vor dem Schreiben neu und bleibt mit der Kennung in diesem
/// Adapter. Wie bei den Medaillen prüft der Adapter vor und nach jeder
/// Anfrage, dass die Sitzung noch dem Konto gehört (E-100).
class SupabaseShowcaseRepository implements ShowcaseRepository {
  /// Erzeugt den Adapter.
  SupabaseShowcaseRepository(this._client);

  /// Lesende Funktion.
  static const String readFunction = 'get_my_customization';

  /// Schreibende Funktion.
  static const String writeFunction = 'set_showcase_medal';

  final SupabaseClient _client;

  @override
  Future<MedalShowcase> mine(String account) async =>
      (await _read(account)).showcase;

  @override
  Future<MedalShowcase> select(
    String account, {
    required String key,
    required bool selected,
    required int expectedVersion,
  }) async {
    final ({MedalShowcase showcase, Map<String, String> ids}) current =
        await _read(account);
    final String? id = current.ids[key];
    if (id == null) {
      throw const ShowcaseUnavailable('not_earned');
    }
    _ensureAccount(account);
    try {
      await _client.rpc<Object?>(
        writeFunction,
        params: <String, Object?>{
          'p_medal_id': id,
          'p_selected': selected,
          'p_expected_version': expectedVersion,
          'p_operation': newOperationId(),
        },
      );
    } on PostgrestException catch (error) {
      throw ShowcaseUnavailable(switch (error.code) {
        '40001' => 'conflict',
        '23514' => 'full',
        final String? code => 'server_${code ?? 'unknown'}',
      });
    }
    return mine(account);
  }

  Future<({MedalShowcase showcase, Map<String, String> ids})> _read(
    String account,
  ) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client.rpc<Object?>(readFunction);
    } on PostgrestException catch (error) {
      throw ShowcaseUnavailable('server_${error.code ?? 'unknown'}');
    }
    _ensureAccount(account);
    try {
      return _parse(answer);
    } on Object {
      throw const ShowcaseUnavailable('unreadable');
    }
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const ShowcaseUnavailable('account_changed');
    }
  }

  static ({MedalShowcase showcase, Map<String, String> ids}) _parse(
    Object? answer,
  ) {
    final Map<String, Object?> map = answer! as Map<String, Object?>;
    final List<Map<String, Object?>> selected = _rows(map['selected_medals']);
    final List<({int position, String key})> chosen =
        <({int position, String key})>[
          for (final Map<String, Object?> row in selected)
            (
              position: (row['position']! as num).toInt(),
              key: row['key']! as String,
            ),
        ]..sort((a, b) => a.position.compareTo(b.position));
    return (
      showcase: MedalShowcase(
        keys: List<String>.unmodifiable(chosen.map((c) => c.key)),
        version: (map['version']! as num).toInt(),
      ),
      ids: <String, String>{
        for (final Map<String, Object?> row in _rows(map['earned_medals']))
          row['key']! as String: row['medal_id']! as String,
      },
    );
  }

  static List<Map<String, Object?>> _rows(Object? raw) =>
      <Map<String, Object?>>[
        for (final Object? row in raw! as List<Object?>)
          row! as Map<String, Object?>,
      ];
}
