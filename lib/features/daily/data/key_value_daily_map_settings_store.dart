import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';

/// [DailyMapSettingsStore] im Gerätespeicher, unter den Schlüsseln der PWA.
///
/// Ein kaputter Eintrag liest sich wie keiner: Ballon an, kein Start, nichts
/// ausgeblendet. Mehr steht nicht auf dem Spiel.
final class KeyValueDailyMapSettingsStore implements DailyMapSettingsStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueDailyMapSettingsStore(this._store);

  /// Der Schalter im Profil.
  static const String balloonKey = 'fact_daily_balloon';

  /// Die Zahl der App-Starts, als Text.
  static const String sessionsKey = 'fact_daily_sessions';

  /// Der ausgeblendete Server-Tag, als `JJJJ-MM-TT`.
  static const String hiddenKey = 'fact_daily_hidden';

  final KeyValueStore _store;

  @override
  DailyMapSettings read() => DailyMapSettings(
    balloonOn: _store.readBool(balloonKey) ?? true,
    appStarts: int.tryParse(_store.readString(sessionsKey) ?? '') ?? 0,
    hiddenOn: _day(_store.readString(hiddenKey)),
  );

  @override
  Future<void> write(DailyMapSettings settings) async {
    await _store.writeBool(balloonKey, settings.balloonOn);
    await _store.writeString(sessionsKey, '${settings.appStarts}');
    final DateTime? hidden = settings.hiddenOn;
    if (hidden == null) {
      await _store.remove(hiddenKey);
    } else {
      await _store.writeString(hiddenKey, _format(hidden));
    }
  }

  @override
  Future<void> countAppStart() {
    final int starts = read().appStarts;
    return _store.writeString(sessionsKey, '${starts + 1}');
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
