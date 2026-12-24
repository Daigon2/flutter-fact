import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';

/// [DailyMapSettingsStore] im Gerätespeicher, unter den Schlüsseln der PWA.
///
/// Ein kaputter Eintrag liest sich wie keiner: Schalter an, nichts
/// ausgeblendet. Mehr steht nicht auf dem Spiel.
final class KeyValueDailyMapSettingsStore implements DailyMapSettingsStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueDailyMapSettingsStore(this._store);

  /// Der Schalter im Profil.
  static const String switchKey = 'fact_daily_balloon';

  /// Der ausgeblendete Server-Tag, als `JJJJ-MM-TT`.
  static const String hiddenKey = 'fact_daily_hidden';

  final KeyValueStore _store;

  @override
  DailyMapSettings read() => DailyMapSettings(
    isOn: _store.readBool(switchKey) ?? true,
    hiddenOn: _day(_store.readString(hiddenKey)),
  );

  @override
  Future<void> write(DailyMapSettings settings) async {
    await _store.writeBool(switchKey, settings.isOn);
    final DateTime? hidden = settings.hiddenOn;
    if (hidden == null) {
      await _store.remove(hiddenKey);
    } else {
      await _store.writeString(hiddenKey, _format(hidden));
    }
  }

  static DateTime? _day(String? raw) {
    if (raw == null) {
      return null;
    }
    final RegExpMatch? match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})$',
    ).firstMatch(raw);
    if (match == null) {
      return null;
    }
    return DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  static String _format(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}
