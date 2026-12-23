import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';

/// [TutorialStore] auf dem Gerätespeicher.
///
/// Liegt hier und nicht in einem Feature, weil der Vertrag hier liegt. Das
/// Tutorial ist keine Einstellung und gehört keiner Fachdomäne; `app/onboarding`
/// ist App-Komposition und darf `core` und `services` sehen
/// (`dependency-rules.md`, Zeile „App composition").
///
/// Schlüsselnamen wie in der Quelle, aus Nachvollziehbarkeit, nicht weil
/// irgendetwas sie mit der PWA teilt. **Die Quelle speichert Wahrheitswerte
/// als Zeichenkette** („true“, `storage.jsx:221`); hier sind es echte
/// Wahrheitswerte. Die Zeit steht als Millisekunden in einer Zeichenkette,
/// weil `KeyValueStore` keine Zahlen kennt.
final class KeyValueTutorialStore implements TutorialStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueTutorialStore(this._store);

  /// Tour gesehen, `fact_tour_shown`.
  static const String storageKey = 'fact_tour_shown';

  /// Gerät schon einmal gestartet, `fact_device_seen` (`app.jsx:89`).
  ///
  /// Überlebt das Abmelden. Ohne ihn würde jedes Abmelden ein Bestandsgerät
  /// wieder zum Neuling machen.
  static const String deviceSeenKey = 'fact_device_seen';

  /// Erster Start als Neuling, `fact_first_launch_at` (`app.jsx:93`).
  static const String firstLaunchAtKey = 'fact_first_launch_at';

  final KeyValueStore _store;

  @override
  bool hasSeenTutorial() => _store.readBool(storageKey) ?? false;

  @override
  Future<void> markTutorialSeen() => _store.writeBool(storageKey, true);

  @override
  DateTime? firstLaunchAt() {
    final int? millis = int.tryParse(_store.readString(firstLaunchAtKey) ?? '');
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  @override
  Future<void> endNewcomer() => _store.remove(firstLaunchAtKey);

  /// Markiert das Gerät beim Start, genau einmal, `factMarkDevice`
  /// (`app.jsx:87-95`).
  ///
  /// Beim ersten Aufruf auf einem Gerät steht danach [deviceSeenKey]. War
  /// das Gerät vorher unbenutzt, also trägt keiner der [usedBeforeKeys]
  /// einen Wert, kommt [firstLaunchAtKey] mit [now] dazu. Jeder weitere
  /// Aufruf tut nichts.
  ///
  /// [usedBeforeKeys] kommt von außen, weil die Schlüssel anderen Speichern
  /// gehören (`fact_has_launched` der Identität, `fact_collected` der
  /// Sammlung). `bootstrap()` kennt alle und reicht sie herein; dieser
  /// Speicher müsste sonst zwei Features importieren.
  Future<void> markDevice({
    required DateTime now,
    required List<String> usedBeforeKeys,
  }) async {
    if (_store.readBool(deviceSeenKey) ?? false) {
      return;
    }
    final bool usedBefore = <String>[storageKey, ...usedBeforeKeys].any(
      (String key) =>
          _store.readBool(key) != null || _store.readString(key) != null,
    );
    await _store.writeBool(deviceSeenKey, true);
    if (!usedBefore) {
      await _store.writeString(
        firstLaunchAtKey,
        '${now.toUtc().millisecondsSinceEpoch}',
      );
    }
  }
}
