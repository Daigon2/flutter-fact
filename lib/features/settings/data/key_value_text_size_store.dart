import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';

/// [TextSizeStore] auf dem Gerätespeicher, P40.
///
/// Schlüssel und Werte wie in der Quelle: `fact_text_scale` mit `'normal'`
/// oder `'large'` (`storage.jsx:144-146`), als Nachvollziehbarkeit und nicht
/// als gemeinsame Nutzung.
final class KeyValueTextSizeStore implements TextSizeStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueTextSizeStore(this._store);

  /// Schlüssel im Gerätespeicher, wie in der Quelle.
  static const String storageKey = 'fact_text_scale';

  final KeyValueStore _store;

  @override
  TextSize read() => TextSize.fromStorage(_store.readString(storageKey));

  @override
  Future<void> write(TextSize size) =>
      _store.writeString(storageKey, size.storageValue);
}
