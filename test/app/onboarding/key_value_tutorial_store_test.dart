import 'package:fact_app/app/onboarding/key_value_tutorial_store.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der persistente Tutorial-Merker.
void main() {
  test('ohne gespeicherten Wert gilt: Tutorial noch nicht gesehen', () {
    expect(
      KeyValueTutorialStore(InMemoryKeyValueStore()).hasSeenTutorial(),
      isFalse,
    );
  });

  test('ein gespeichertes true wird gelesen', () {
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueTutorialStore.storageKey: true,
    });

    expect(KeyValueTutorialStore(preferences).hasSeenTutorial(), isTrue);
  });

  test('ein gespeichertes false wird gelesen', () {
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueTutorialStore.storageKey: false,
    });

    expect(KeyValueTutorialStore(preferences).hasSeenTutorial(), isFalse);
  });

  test('die Zeichenkette der Quelle zählt hier nicht als true', () {
    // Die Quelle legt unter diesem Schlüssel „true" als **Zeichenkette** ab
    // (`storage.jsx:101`). Hier ist es ein Wahrheitswert. Die beiden Speicher
    // haben nichts miteinander zu tun, aber der Fall ist billig zu prüfen und
    // hält fest, dass niemand versehentlich eine Zeichenkette erwartet.
    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueTutorialStore.storageKey: 'true',
    });

    expect(KeyValueTutorialStore(preferences).hasSeenTutorial(), isFalse);
  });

  test('markTutorialSeen schreibt unter den Schlüssel der Quelle', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();

    await KeyValueTutorialStore(preferences).markTutorialSeen();

    expect(preferences.readBool('fact_tour_shown'), isTrue);
  });

  test('markTutorialSeen ist idempotent', () async {
    final KeyValueStore preferences = InMemoryKeyValueStore();
    final KeyValueTutorialStore store = KeyValueTutorialStore(preferences);

    await store.markTutorialSeen();
    await store.markTutorialSeen();

    expect(store.hasSeenTutorial(), isTrue);
  });

  test('die Schlüssel heißen weiter wie vor der Umbenennung (P125)', () {
    // `fact_tour_shown` liegt auf allen Geräten. Ein neuer Name zeigte jedem
    // das Tutorial noch einmal.
    expect(
      <String>[
        KeyValueTutorialStore.storageKey,
        KeyValueTutorialStore.deviceSeenKey,
        KeyValueTutorialStore.firstLaunchAtKey,
      ],
      <String>['fact_tour_shown', 'fact_device_seen', 'fact_first_launch_at'],
    );
  });

  group('Neuling (P33)', () {
    final DateTime now = DateTime.utc(2026, 12, 16, 9);

    test('ein unbenutztes Gerät wird beim ersten Start Neuling', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore();
      final KeyValueTutorialStore store = KeyValueTutorialStore(preferences);

      await store.markDevice(now: now, usedBeforeKeys: const <String>['x']);

      expect(preferences.readBool(KeyValueTutorialStore.deviceSeenKey), isTrue);
      expect(store.firstLaunchAt(), now);
    });

    test('ein benutztes Gerät wird nie Neuling', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
        'fact_has_launched': true,
      });
      final KeyValueTutorialStore store = KeyValueTutorialStore(preferences);

      await store.markDevice(
        now: now,
        usedBeforeKeys: const <String>['fact_has_launched'],
      );

      expect(preferences.readBool(KeyValueTutorialStore.deviceSeenKey), isTrue);
      expect(store.firstLaunchAt(), isNull);
    });

    test('eine gesehene Tour zählt als benutzt', () async {
      final KeyValueTutorialStore store = KeyValueTutorialStore(
        InMemoryKeyValueStore(<String, Object>{
          KeyValueTutorialStore.storageKey: true,
        }),
      );

      await store.markDevice(now: now, usedBeforeKeys: const <String>[]);

      expect(store.firstLaunchAt(), isNull);
    });

    test('der zweite Start ändert nichts mehr', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore();
      final KeyValueTutorialStore store = KeyValueTutorialStore(preferences);
      await store.markDevice(now: now, usedBeforeKeys: const <String>[]);

      await store.markDevice(
        now: now.add(const Duration(days: 9)),
        usedBeforeKeys: const <String>[],
      );

      expect(store.firstLaunchAt(), now);
    });

    test('endNewcomer löscht das Datum, die Gerätemarke bleibt', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore();
      final KeyValueTutorialStore store = KeyValueTutorialStore(preferences);
      await store.markDevice(now: now, usedBeforeKeys: const <String>[]);

      await store.endNewcomer();
      await store.markDevice(now: now, usedBeforeKeys: const <String>[]);

      expect(store.firstLaunchAt(), isNull);
      expect(preferences.readBool(KeyValueTutorialStore.deviceSeenKey), isTrue);
    });
  });
}
