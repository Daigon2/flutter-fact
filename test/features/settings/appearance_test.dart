import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Design hell und dunkel und die Wahl der Figur (P60): Werte, Ablage und
/// Zustand.
void main() {
  test('alles außer "dark" ist hell, wie `storage.jsx:237`', () {
    for (final String? value in <String?>[null, '', 'light', 'DARK', '1']) {
      expect(
        ThemeChoice.fromStorage(value),
        ThemeChoice.light,
        reason: '$value',
      );
    }
    expect(ThemeChoice.fromStorage('dark'), ThemeChoice.dark);
  });

  test('nur "male" und "female" sind eine Wahl, sonst gibt es keine', () {
    expect(FigureChoice.fromStorage('male'), FigureChoice.male);
    expect(FigureChoice.fromStorage('female'), FigureChoice.female);
    for (final String? value in <String?>[null, '', 'Female', 'x']) {
      expect(FigureChoice.fromStorage(value), isNull, reason: '$value');
    }
  });

  ProviderContainer start(KeyValueStore device) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        themeChoiceStoreProvider.overrideWithValue(
          KeyValueThemeChoiceStore(device),
        ),
        figureChoiceStoreProvider.overrideWithValue(
          KeyValueFigureChoiceStore(device),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('das Design steht unter dem Schlüssel der PWA und überlebt den '
      'Neustart', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    final ProviderContainer first = start(device);
    expect(first.read(themeChoiceProvider), ThemeChoice.light);

    await first.read(themeChoiceProvider.notifier).select(ThemeChoice.dark);
    expect(first.read(themeChoiceProvider), ThemeChoice.dark);
    expect(device.readString(KeyValueThemeChoiceStore.storageKey), 'dark');
    expect(KeyValueThemeChoiceStore.storageKey, 'fact_theme');

    expect(start(device).read(themeChoiceProvider), ThemeChoice.dark);
  });

  test('umschalten wechselt zwischen hell und dunkel', () async {
    final ProviderContainer container = start(InMemoryKeyValueStore());
    final ThemeChoiceNotifier theme = container.read(
      themeChoiceProvider.notifier,
    );
    await theme.toggle();
    expect(container.read(themeChoiceProvider), ThemeChoice.dark);
    await theme.toggle();
    expect(container.read(themeChoiceProvider), ThemeChoice.light);
  });

  test('ohne Wahl gilt die Vorgabe "male", und gewählt ist nichts', () {
    final ProviderContainer container = start(InMemoryKeyValueStore());
    expect(container.read(figureChoiceProvider), isNull);
    expect(container.read(shownFigureProvider), FigureChoice.male);
  });

  test('die Figur steht unter dem Schlüssel der PWA und überlebt den '
      'Neustart', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await start(
      device,
    ).read(figureChoiceProvider.notifier).select(FigureChoice.female);

    expect(KeyValueFigureChoiceStore.storageKey, 'fact_avatar');
    expect(device.readString(KeyValueFigureChoiceStore.storageKey), 'female');
    final ProviderContainer again = start(device);
    expect(again.read(figureChoiceProvider), FigureChoice.female);
    expect(again.read(shownFigureProvider), FigureChoice.female);
  });

  test('auch die Vorgabe noch einmal zu wählen ist eine Wahl', () async {
    // Der Hinweis „Wähl deinen Avatar“ hängt daran, dass gewählt wurde, nicht
    // daran, dass sich etwas geändert hat (`screen-profil.jsx:1323-1327`).
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    await start(
      device,
    ).read(figureChoiceProvider.notifier).select(FigureChoice.male);

    expect(device.readString(KeyValueFigureChoiceStore.storageKey), 'male');
    expect(start(device).read(figureChoiceProvider), FigureChoice.male);
  });
}
