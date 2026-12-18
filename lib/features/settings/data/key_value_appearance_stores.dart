import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';

/// [ThemeChoiceStore] auf dem Gerätespeicher, P60.
///
/// Schlüssel und Werte wie in der Quelle: `fact_theme` mit `'light'` oder
/// `'dark'` (`storage.jsx:237-238`), als Nachvollziehbarkeit und nicht als
/// gemeinsame Nutzung.
final class KeyValueThemeChoiceStore implements ThemeChoiceStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueThemeChoiceStore(this._store);

  /// Schlüssel im Gerätespeicher, wie in der Quelle.
  static const String storageKey = 'fact_theme';

  final KeyValueStore _store;

  @override
  ThemeChoice read() => ThemeChoice.fromStorage(_store.readString(storageKey));

  @override
  Future<void> write(ThemeChoice choice) =>
      _store.writeString(storageKey, choice.storageValue);
}

/// [FigureChoiceStore] auf dem Gerätespeicher, P60.
///
/// `fact_avatar` mit `'male'` oder `'female'` (`storage.jsx:248-249`).
final class KeyValueFigureChoiceStore implements FigureChoiceStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueFigureChoiceStore(this._store);

  /// Schlüssel im Gerätespeicher, wie in der Quelle.
  static const String storageKey = 'fact_avatar';

  final KeyValueStore _store;

  @override
  FigureChoice? read() =>
      FigureChoice.fromStorage(_store.readString(storageKey));

  @override
  Future<void> write(FigureChoice choice) =>
      _store.writeString(storageKey, choice.storageValue);
}
