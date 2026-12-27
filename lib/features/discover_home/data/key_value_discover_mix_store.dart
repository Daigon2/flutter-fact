import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';

/// [DiscoverMixStore] im Gerätespeicher, als `nummer:millisekunden`.
///
/// Ein kaputter Eintrag liest sich wie keiner.
final class KeyValueDiscoverMixStore implements DiscoverMixStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueDiscoverMixStore(this._store);

  /// Der Schlüssel.
  static const String storageKey = 'fact_discover_mix';

  final KeyValueStore _store;

  @override
  DiscoverMix? read() {
    final List<String> parts =
        _store.readString(storageKey)?.split(':') ?? const <String>[];
    if (parts.length != 2) {
      return null;
    }
    final int? number = int.tryParse(parts.first);
    final int? millis = int.tryParse(parts.last);
    if (number == null || number < 0 || millis == null) {
      return null;
    }
    return DiscoverMix(
      number: number,
      seenAt: DateTime.fromMillisecondsSinceEpoch(millis),
    );
  }

  @override
  Future<void> write(DiscoverMix mix) => _store.writeString(
    storageKey,
    '${mix.number}:${mix.seenAt.millisecondsSinceEpoch}',
  );
}
