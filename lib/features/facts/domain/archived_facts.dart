/// Wie archivierte Fakten zu den veröffentlichten kommen (P96, J79).
library;

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';

/// [published] in ihrer Reihenfolge, dahinter jeder Fakt aus [archived], der
/// dort noch nicht steht.
///
/// Steht ein Fakt in beiden Listen, gilt die veröffentlichte Fassung. Das kann
/// nur kurz passieren, etwa wenn die Redaktion zwischen zwei Abrufen
/// archiviert; der Server lässt den Weg zurück nach `published` nicht zu
/// (`guard_fact`), die veröffentlichte Fassung ist dann also die ältere, aber
/// die einzige, mit der Karte und Akte noch etwas anfangen können.
List<Fact> withArchivedFacts({
  required List<Fact> published,
  required List<Fact> archived,
}) {
  if (archived.isEmpty) {
    return published;
  }
  final Set<FactId> seen = <FactId>{for (final Fact fact in published) fact.id};
  return List<Fact>.unmodifiable(<Fact>[
    ...published,
    for (final Fact fact in archived)
      if (seen.add(fact.id)) fact,
  ]);
}
