/// Der Topf, aus dem der Rundgang seine Stopps nimmt.
library;

import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alles, was gerade Stopp werden kann. Leer, solange die Fakten laden.
final Provider<List<Fact>> tourCandidatesProvider = Provider<List<Fact>>(
  (ref) => tourCandidates(
    ref.watch(allFactsProvider).value ?? const <Fact>[],
    collected: ref.watch(collectedFactsProvider).toSet(),
  ),
);
