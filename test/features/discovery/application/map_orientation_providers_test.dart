import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/data/key_value_map_orientation_store.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late InMemoryKeyValueStore preferences;

  ProviderContainer scope() {
    final container = ProviderContainer(
      overrides: [
        mapOrientationStoreProvider.overrideWithValue(
          KeyValueMapOrientationStore(preferences),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => preferences = InMemoryKeyValueStore());

  test('ohne Eintrag ist Norden oben, wie die PWA seit cd5b640', () {
    expect(scope().read(mapOrientationProvider), MapOrientation.north);
  });

  test('der Knopf schaltet um und speichert unter fact_map_orient', () async {
    final container = scope();

    await container.read(mapOrientationProvider.notifier).toggle();

    expect(container.read(mapOrientationProvider), MapOrientation.heading);
    expect(preferences.readString('fact_map_orient'), 'heading');

    await container.read(mapOrientationProvider.notifier).toggle();

    expect(preferences.readString('fact_map_orient'), 'north');
  });

  test('die Wahl überlebt einen Neustart', () async {
    await preferences.writeString('fact_map_orient', 'heading');

    expect(scope().read(mapOrientationProvider), MapOrientation.heading);
  });

  test('ein unbekannter Wert wird Norden', () async {
    await preferences.writeString('fact_map_orient', 'kaputt');

    expect(scope().read(mapOrientationProvider), MapOrientation.north);
  });
}
