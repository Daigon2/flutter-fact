import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/data/key_value_text_size_store.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Schriftgröße Normal/Groß (P40): Werte, Ablage und Zustand.
void main() {
  test('die Faktoren der PWA', () {
    // `zoom: 1.15` in `styles.css:393`.
    expect(TextSize.normal.factor, 1);
    expect(TextSize.large.factor, 1.15);
  });

  test('alles außer "large" ist Normal, wie `storage.jsx:144`', () {
    for (final String? value in <String?>[null, '', 'normal', 'LARGE', '1']) {
      expect(TextSize.fromStorage(value), TextSize.normal, reason: '$value');
    }
    expect(TextSize.fromStorage('large'), TextSize.large);
  });

  test('die Wahl steht unter dem Schlüssel der PWA und überlebt den '
      'Neustart', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    ProviderContainer start() {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          textSizeStoreProvider.overrideWithValue(
            KeyValueTextSizeStore(device),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final ProviderContainer first = start();
    expect(first.read(textSizeProvider), TextSize.normal);
    await first.read(textSizeProvider.notifier).select(TextSize.large);
    expect(first.read(textSizeProvider), TextSize.large);
    expect(device.readString('fact_text_scale'), 'large');

    expect(start().read(textSizeProvider), TextSize.large);
  });
}
