/// Die Rallye mit Freunden in der App (P126): ihr Schalter, ihre Einsetzungen
/// und was die übrige App über die eigene Runde wissen darf.
///
/// Ist der Schalter `rally` aus, fragt hier niemand nach einer Runde: kein
/// Knopf, kein Weg, keine Anfrage (T83).
library;

import 'dart:async';

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/rally/rally_planning_connections.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/rally/round_setup_connections.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_entry.dart';
import 'package:fact_app/features/rally/data/supabase_rally_rounds.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';

/// Ob die Rallye in diesem Bau an ist.
final Provider<bool> rallyIsOnProvider = Provider<bool>(
  (Ref ref) => ref.watch(newFeaturesProvider).contains(NewFeature.rally),
);

/// Die Einsetzungen für `bootstrap.dart`. Tests geben ein eigenes [rounds] und
/// eigene [plans].
List<Override> rallyOverrides([
  RallyRounds Function(Ref ref) rounds = _roundsOf,
  RallyPlans Function(Ref ref) plans = _plansOf,
]) => <Override>[
  ...roundSetupConnections,
  ...rallyPlanningConnections,
  rallyRoundsProvider.overrideWith(rounds),
  rallyPlansProvider.overrideWith(plans),
  groupRoundRunningProvider.overrideWith(
    (Ref ref) => ref.watch(roundIsActiveProvider),
  ),
];

/// Ohne Schalter fragt niemand. Mit ihm spricht die App mit dem Server, und
/// solange der die Rallye nicht kennt oder ausgeschaltet hat (R8), sagt jede
/// Seite, dass es gerade nicht geht. Der Probebetrieb geht vor.
RallyRounds _roundsOf(Ref ref) {
  if (!ref.watch(rallyIsOnProvider)) {
    return unavailableRallyRounds;
  }
  final RallyTrial? trial = ref.watch(rallyTrialProvider);
  if (trial == null) {
    // Je Konto ein eigener, sonst zeigte das Handy nach einem Wechsel die Runde
    // des vorigen.
    ref.watch(rallyAccountProvider);
    return SupabaseRallyRounds(
      ref.watch(supabaseClientProvider),
      languageCode: ref.watch(appLanguageProvider).code,
      diagnostics: ref.watch(diagnosticSinkProvider),
    );
  }
  ref.listen<AsyncValue<List<Fact>>>(allFactsProvider, (
    _,
    AsyncValue<List<Fact>> facts,
  ) {
    trial.learn(facts.value ?? const <Fact>[]);
  }, fireImmediately: true);
  return trial.phoneOf(
    ref.watch(rallyAccountProvider),
    languageCode: ref.watch(appLanguageProvider).code,
  );
}

/// Die eigenen Pläne. Im Probebetrieb liegt neben denen aus dem Planer (R14)
/// schon ein fertiges Beispiel.
RallyPlans _plansOf(Ref ref) {
  final RallyTrial? trial = ref.watch(rallyIsOnProvider)
      ? ref.watch(rallyTrialProvider)
      : null;
  if (trial == null) {
    return unavailableRallyPlans;
  }
  // Mit den Fakten kommt der Beispielplan, dann muss die Liste neu.
  final List<Fact>? facts = ref.watch(allFactsProvider).value;
  trial.learn(facts ?? const <Fact>[]);
  return trial.plansOf(
    ref.watch(rallyAccountProvider),
    languageCode: ref.watch(appLanguageProvider).code,
    title: ref.watch(appStringsProvider).text('rally.meet.trial.plan'),
    estimate: ref.watch(appStringsProvider).text('rally.trial.estimate'),
  );
}

/// Der Stand der eigenen Runde, `null` ohne Schalter.
final Provider<CurrentRound?> ownRoundProvider = Provider<CurrentRound?>(
  (Ref ref) =>
      ref.watch(rallyIsOnProvider) ? ref.watch(currentRoundProvider) : null,
);

/// Ist die Person in einer offenen oder laufenden Runde? Dann ruhen
/// Schnitzeljagd und Rundgang (`nv1-rallye-faelle.md`, 1.8a). Eine Verabredung
/// für später sperrt nichts.
final Provider<bool> roundIsActiveProvider = Provider<bool>(
  (Ref ref) => ref.watch(ownRoundProvider)?.snapshot?.isActive ?? false,
);

/// Kommt der Bonus einer Runde an, liest die App das Guthaben neu, auch wenn
/// die Runde nicht mehr offen ist (E-631). Die Antwort nennt keines.
final Provider<void> rallyRewardProvider = Provider<void>((Ref ref) {
  ref.listen<RoundReward?>(
    currentRoundProvider.select((CurrentRound now) => now.snapshot?.reward),
    (RoundReward? before, RoundReward? now) {
      final String? account = ref.read(progressionAccountProvider);
      if (before is RewardWaiting && now is RewardPaid && account != null) {
        ref.invalidate(progressProvider(account));
      }
    },
  );
});

/// Was die Rallye ohne offene Seite tut. `app.dart` hört zu.
final Provider<void> rallyBackgroundProvider = Provider<void>((Ref ref) {
  if (!ref.watch(rallyIsOnProvider)) {
    return;
  }
  // Antworten von vor einem Neustart gehen auch dann hinaus, wenn niemand die
  // Runde öffnet.
  ref
    ..listen<RoundActions>(roundActionsProvider, (_, _) {})
    ..listen<void>(rallyRewardProvider, (_, _) {});

  // Nur die erste Antwort nach dem Start öffnet die Seite. Wer danach auf der
  // Karte ist oder erst später Netz bekommt, wird nicht mehr unterbrochen.
  bool isDecided = false;
  ref.listen<CurrentRound>(currentRoundProvider, (_, CurrentRound now) {
    if (isDecided ||
        now.sync == RoundSync.asking ||
        now.sync == RoundSync.refreshing) {
      return;
    }
    isDecided = true;
    if (ref.read(roundEntryProvider) != RoundEntry.page) {
      return;
    }
    final GoRouter router = ref.read(appRouterProvider);
    if (router.state.uri.path == const MapRoute().location) {
      unawaited(router.push<void>(const RallyRoundRoute().location));
    }
  });
});
