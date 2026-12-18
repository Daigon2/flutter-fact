/// Schalter im Profil und „Für heute ausblenden“ der Karte unten (P54).
library;

import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo der Stand liegt. `bootstrap.dart` setzt den Gerätespeicher ein.
final dailyMapSettingsStoreProvider = Provider<DailyMapSettingsStore>(
  (ref) => InMemoryDailyMapSettingsStore(),
);

/// Der Stand am Gerät, je Gerät und nicht je Konto, wie in der PWA.
final dailyMapSettingsProvider =
    NotifierProvider<DailyMapSettingsNotifier, DailyMapSettings>(
      DailyMapSettingsNotifier.new,
    );

/// Besitzer von [dailyMapSettingsProvider].
class DailyMapSettingsNotifier extends Notifier<DailyMapSettings> {
  @override
  DailyMapSettings build() => ref.watch(dailyMapSettingsStoreProvider).read();

  /// Der Schalter im Profil.
  Future<void> setBalloonOn({required bool on}) =>
      _save(state.copyWith(balloonOn: on));

  /// „Für heute ausblenden“: die Karte unten bleibt bis zum nächsten
  /// Server-Tag weg.
  Future<void> hideOn(DateTime serverDay) =>
      _save(state.copyWith(hiddenOn: serverDay));

  Future<void> _save(DailyMapSettings next) async {
    state = next;
    await ref.read(dailyMapSettingsStoreProvider).write(next);
  }
}
