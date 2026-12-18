import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';

/// [MapDailySpeechStore] im Gerätespeicher, unter den Schlüsseln der PWA.
///
/// Ein kaputter Tag liest sich wie keiner: dann kommt „Heute“ einmal mehr.
final class KeyValueMapDailySpeechStore implements MapDailySpeechStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueMapDailySpeechStore(this._store);

  /// Ob die Erklärung zu sehen war.
  static const String introKey = 'fact_daily_intro_seen';

  /// Der Tag der letzten Blase, als `JJJJ-MM-TT`. Die PWA schrieb dort eine
  /// Tageszahl; eine geteilte Ablage gibt es nicht.
  static const String dayKey = 'fact_daily_bubble_day';

  final KeyValueStore _store;

  @override
  MapDailySpeech read() => MapDailySpeech(
    introSeen: _store.readBool(introKey) ?? false,
    saidOn: _day(_store.readString(dayKey)),
  );

  @override
  Future<void> write(MapDailySpeech speech) async {
    await _store.writeBool(introKey, speech.introSeen);
    final DateTime? day = speech.saidOn;
    if (day == null) {
      await _store.remove(dayKey);
    } else {
      await _store.writeString(
        dayKey,
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}',
      );
    }
  }

  static DateTime? _day(String? raw) {
    final RegExpMatch? match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})$',
    ).firstMatch(raw ?? '');
    if (match == null) {
      return null;
    }
    return DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }
}
