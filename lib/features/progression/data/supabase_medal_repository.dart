import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `public.get_my_medals` (P23, Migration
/// `20261218100000_medal_tiers`).
///
/// Der Server liest das Konto aus dem Token, nicht aus einem Parameter. Darum
/// prüft der Adapter vor und nach der Anfrage, dass die Sitzung noch dem Konto
/// gehört, für das gefragt wurde. Sonst landete nach einem Kontowechsel der
/// Stand des einen Kontos unter dem Schlüssel des anderen (E-100).
class SupabaseMedalRepository implements MedalRepository {
  /// Erzeugt den Adapter.
  SupabaseMedalRepository(this._client);

  /// Name der Funktion.
  static const String function = 'get_my_medals';

  final SupabaseClient _client;

  @override
  Future<MedalBoard> mine(String account) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client.rpc<Object?>(function);
    } on PostgrestException catch (error) {
      throw MedalsUnavailable('server_${error.code ?? 'unknown'}');
    }
    _ensureAccount(account);
    try {
      return _board(answer);
    } on Object {
      throw const MedalsUnavailable('unreadable');
    }
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const MedalsUnavailable('account_changed');
    }
  }

  static MedalBoard _board(Object? answer) {
    final Map<String, Object?> map = answer! as Map<String, Object?>;
    return MedalBoard(
      medals: List<MedalProgress>.unmodifiable(
        (map['medals']! as List<Object?>).map(_medal),
      ),
      cities: List<CityMedalProgress>.unmodifiable(
        (map['cities']! as List<Object?>).map(_city),
      ),
      citySteps: List<int>.unmodifiable(_ints(map['city_steps'])),
    );
  }

  static MedalProgress _medal(Object? raw) {
    final Map<String, Object?> row = raw! as Map<String, Object?>;
    final List<int> thresholds = _ints(row['thresholds']);
    if (thresholds.length != MedalTier.values.length) {
      throw const FormatException('four thresholds expected');
    }
    return MedalProgress(
      key: row['key']! as String,
      title: row['title']! as String,
      thresholds: List<int>.unmodifiable(thresholds),
      value: (row['value']! as num).toInt(),
      tier: MedalTier.fromServer((row['tier']! as num).toInt()),
    );
  }

  static CityMedalProgress _city(Object? raw) {
    final Map<String, Object?> row = raw! as Map<String, Object?>;
    return CityMedalProgress(
      slug: row['slug']! as String,
      names: Map<String, String>.unmodifiable(<String, String>{
        if (row['name_de'] case final String de) 'de': de,
        if (row['name_en'] case final String en) 'en': en,
      }),
      have: (row['have']! as num).toInt(),
      total: (row['total']! as num).toInt(),
      percent: (row['pct']! as num).toInt(),
      tier: MedalTier.fromServer((row['tier']! as num).toInt()),
      sealed: row['sealed']! as bool,
    );
  }

  static List<int> _ints(Object? raw) => <int>[
    for (final Object? value in raw! as List<Object?>) (value! as num).toInt(),
  ];
}
