/// Der Zugang zu den Runden und Plänen.
library;

import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server der Runde für dieses Handy: Er weiß, wer spielt und in welcher
/// Sprache. Ab Werk [unavailableRallyRounds], die Komposition setzt ihn ein.
final Provider<RallyRounds> rallyRoundsProvider = Provider<RallyRounds>(
  (ref) => unavailableRallyRounds,
);

/// Die eigenen Rallyepläne. Ab Werk [unavailableRallyPlans].
final Provider<RallyPlans> rallyPlansProvider = Provider<RallyPlans>(
  (ref) => unavailableRallyPlans,
);
