import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'rally_game.dart';

/// Ein Handy mit laufender App: Container, Gerätespeicher und Uhr.
final class AppPhone {
  /// Startet die App für [player]. Ein zweites Handy über demselben [storage]
  /// ist dieselbe App nach einem Neustart.
  AppPhone(
    this.player, {
    KeyValueStore? storage,
    List<Override> more = const <Override>[],
    bool isListening = true,
  }) : storage = storage ?? InMemoryKeyValueStore() {
    container = ProviderContainer(
      overrides: <Override>[...overridesFor(player), ...more],
    );
    addTearDown(container.dispose);
    if (isListening) {
      container
        ..listen(currentRoundProvider, (_, _) {})
        ..listen(roundActionsProvider, (_, _) {});
    }
  }

  /// Wer spielt.
  final RallyPlayer player;

  /// Was am Gerät liegt.
  final KeyValueStore storage;

  /// Die laufende App.
  late final ProviderContainer container;

  /// Wie lange die Stoppuhr schon läuft.
  Duration elapsed = Duration.zero;

  /// Die Überschreibungen für [player], auch für einen Kontowechsel.
  List<Override> overridesFor(RallyPlayer player) => <Override>[
    rallyRoundsProvider.overrideWithValue(player.phone),
    rallyAccountProvider.overrideWithValue(player.person.name),
    roundAccountProvider.overrideWithValue(
      player.person.isGuest ? null : player.person.name,
    ),
    roundQueueStoreProvider.overrideWith(
      (Ref ref, String? account) =>
          KeyValueRoundQueueStore(storage, account: account),
    ),
    roundClockProvider.overrideWithValue((DateTime serverNow) {
      final Duration start = elapsed;
      return RoundClock(serverNow, elapsed: () => elapsed - start);
    }),
  ];

  /// Stellt einen anderen Server vor dieselbe App.
  void use(RallyRounds rounds) => container.updateOverrides(<Override>[
    rallyRoundsProvider.overrideWithValue(rounds),
    ...overridesFor(player).skip(1),
  ]);

  /// Die Runde.
  CurrentRound get round => container.read(currentRoundProvider);

  /// Die Reihe.
  RoundActions get queue => container.read(roundActionsProvider);

  /// Handelt.
  RoundActionsNotifier get actions =>
      container.read(roundActionsProvider.notifier);

  /// Beantwortet [station] über die Reihe.
  void answer(int station, {bool right = true, int attempt = 1}) {
    final (:String languageCode, :String answer) = player.words(
      station,
      right: right,
    );
    actions.answer(
      station,
      attempt: attempt,
      languageCode: languageCode,
      answer: answer,
    );
  }

  /// Das System beendet die App.
  void kill() => container.dispose();

  /// In den Hintergrund.
  void background() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.paused);

  /// Wieder nach vorn.
  void foreground() => container
      .read(appForegroundProvider.notifier)
      .apply(AppLifecycleState.resumed);

  /// Alles, was ohne Uhr noch passiert.
  Future<void> settle() => pumpEventQueue();
}
