/// Riverpod-Komposition der Schriftgröße, P40.
///
/// In `application/`, weil zwei Verbraucher außerhalb von `settings` lesen:
/// die App-Wurzel (`lib/app/app.dart`), die den Faktor anwendet, und das
/// Profil, das ihn umschaltet (Regel 10, öffentlicher Vertrag).
library;

import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ablage der Schriftgröße. `bootstrap()` setzt `KeyValueTextSizeStore` ein.
final textSizeStoreProvider = Provider<TextSizeStore>(
  (ref) => InMemoryTextSizeStore(),
);

/// Die gewählte Schriftgröße.
final textSizeProvider = NotifierProvider<TextSizeNotifier, TextSize>(
  TextSizeNotifier.new,
);

/// Besitzer der Schriftgröße.
class TextSizeNotifier extends Notifier<TextSize> {
  @override
  TextSize build() => ref.watch(textSizeStoreProvider).read();

  /// Wählt [size]. Die Oberfläche folgt sofort, gespeichert wird danach, wie
  /// bei `AudioModeNotifier.enable`.
  Future<void> select(TextSize size) async {
    if (state == size) {
      return;
    }
    state = size;
    await ref.read(textSizeStoreProvider).write(size);
  }
}
