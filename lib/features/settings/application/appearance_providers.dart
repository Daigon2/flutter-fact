/// Riverpod-Komposition von Design und Figur, P60.
///
/// In `application/`, weil Verbraucher außerhalb von `settings` lesen: die
/// App-Wurzel (`lib/app/app.dart`) setzt das Design, die App-Komposition
/// reicht die Figur an den Karten-Host, und das Profil schaltet beides
/// (Regel 10, öffentlicher Vertrag).
library;

import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ablage des Designs. `bootstrap()` setzt `KeyValueThemeChoiceStore` ein.
final themeChoiceStoreProvider = Provider<ThemeChoiceStore>(
  (ref) => InMemoryThemeChoiceStore(),
);

/// Das gewählte Design.
final themeChoiceProvider = NotifierProvider<ThemeChoiceNotifier, ThemeChoice>(
  ThemeChoiceNotifier.new,
);

/// Besitzer des Designs.
class ThemeChoiceNotifier extends Notifier<ThemeChoice> {
  @override
  ThemeChoice build() => ref.watch(themeChoiceStoreProvider).read();

  /// Wählt [choice]. Die Oberfläche folgt sofort, gespeichert wird danach,
  /// wie bei `TextSizeNotifier.select`.
  Future<void> select(ThemeChoice choice) async {
    if (state == choice) {
      return;
    }
    state = choice;
    await ref.read(themeChoiceStoreProvider).write(choice);
  }

  /// Wechselt auf das andere Design, der Knopf im Pass.
  Future<void> toggle() => select(state.toggled);
}

/// Ablage der Figur. `bootstrap()` setzt `KeyValueFigureChoiceStore` ein.
final figureChoiceStoreProvider = Provider<FigureChoiceStore>(
  (ref) => InMemoryFigureChoiceStore(),
);

/// Die gewählte Figur, `null`, solange nie gewählt wurde.
final figureChoiceProvider =
    NotifierProvider<FigureChoiceNotifier, FigureChoice?>(
      FigureChoiceNotifier.new,
    );

/// Die Figur, die zu sehen ist: die Wahl oder die Vorgabe
/// [FigureChoice.male] (`storage.jsx:248`).
final shownFigureProvider = Provider<FigureChoice>(
  (ref) => ref.watch(figureChoiceProvider) ?? FigureChoice.male,
);

/// Besitzer der Figur.
class FigureChoiceNotifier extends Notifier<FigureChoice?> {
  @override
  FigureChoice? build() => ref.watch(figureChoiceStoreProvider).read();

  /// Wählt [choice]. Auch die schon gezeigte Vorgabe zu tippen ist eine Wahl
  /// und wird gespeichert, wie `handleSetAvatar` (`screen-profil.jsx:1323`).
  Future<void> select(FigureChoice choice) async {
    state = choice;
    await ref.read(figureChoiceStoreProvider).write(choice);
  }
}
