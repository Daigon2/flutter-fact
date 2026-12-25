/// Wie viele Geschichten und Städte die App gerade kennt, P34.
///
/// Der Startbildschirm zeigt die beiden Zahlen (`screen-auth.jsx:416-432`).
/// Die PWA rechnet sie aus den geladenen Fakten (`f1265cf`, „Splash-Zahlen
/// aus den Daten“), und genau das tut diese Datei.
///
/// ## Warum in `facts/application/`
///
/// Gezählt werden Fakten, also gehört die Regel dem Feature `facts`. Der
/// Verbraucher ist `identity`, und Regel 8 der `dependency-rules.md` lässt ihn
/// nur an `domain` und `application` eines fremden Features. Die Domäne darf
/// Riverpod nicht kennen (Regel 2); der Provider steht deshalb hier neben
/// [allFactsProvider], aus dem er liest. Kein zweiter Abruf: beide teilen
/// denselben Ladevorgang.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die beiden Zahlen des Startbildschirms.
final class FactCatalogStats {
  /// Erzeugt den Wert direkt, für Tests und Vorschauen.
  const FactCatalogStats({required this.factCount, required this.cityCount});

  /// Zählt [facts] nach der Regel der Quelle (`screen-auth.jsx:321-342`).
  ///
  /// ## Welche Fakten zählen
  ///
  /// Wie in der PWA keine ungeprüften (`_pending`, hier
  /// `isApproved == false`) und nur solche mit Koordinate. Anders als dort
  /// zählen auch Geschichten von Nutzern: Karte und Reisebuch zeigen sie, und
  /// das Städte-Blatt nannte sonst eine kleinere Zahl (E-1016).
  /// Die View `public.facts` liefert ohnehin nur veröffentlichte Fakten aus
  /// Städten mit Status `live`; die Regel bleibt trotzdem hier, weil der
  /// Vertrag des Repositorys das nicht verspricht.
  ///
  /// ## Städte: nach der Spalte, nicht nach Luftlinie
  ///
  /// **Bewusste Abweichung von der Quelle.** Die PWA bildet Städte als
  /// Cluster: ein Fakt eröffnet eine neue Stadt, wenn er mehr als 30 km von
  /// jedem bisherigen Mittelpunkt entfernt liegt. Ihr eigener Kommentar nennt
  /// den Grund: „die nr-Präfixe sind uneinheitlich, Koordinaten nicht“. Die
  /// Regel hat zwei Schwächen, beide aus dem Code abgelesen. Das Ergebnis
  /// hängt von der Reihenfolge der Fakten ab, weil der erste Fakt einer Gegend
  /// den Mittelpunkt setzt. Und zwei Städte unter 30 km Abstand zählen als
  /// eine, etwa München und Dachau mit rund 17 km.
  ///
  /// Den Grund gibt es hier nicht mehr: `public.facts` liefert die Stadt jedes
  /// Fakts aus `app.cities` per Inner Join, also immer und immer gleich
  /// geschrieben. Gezählt wird deshalb nach [FactCity.slug], derselben
  /// Normalisierung, mit der der Reiseführer seine Bände bildet (E-75). Ein
  /// Fakt ohne Stadt zählt als Geschichte, eröffnet aber keine Stadt.
  factory FactCatalogStats.of(Iterable<Fact> facts) {
    var factCount = 0;
    final Set<String> cities = <String>{};
    for (final Fact fact in facts) {
      if (!counts(fact)) {
        continue;
      }
      factCount++;
      final String? slug = fact.city?.slug;
      if (slug != null && slug.isNotEmpty) {
        cities.add(slug);
      }
    }
    return FactCatalogStats(factCount: factCount, cityCount: cities.length);
  }

  /// Ob [fact] zu den gezählten Geschichten gehört, siehe oben.
  ///
  /// Auch das Städte-Blatt (P42) zählt damit: zwei Auswahlen ergäben zwei
  /// verschiedene Zahlen für dieselbe Stadt.
  static bool counts(Fact fact) => fact.isApproved && fact.hasLocation;

  /// Anzahl der gezählten Fakten.
  final int factCount;

  /// Anzahl verschiedener Städte unter diesen Fakten.
  final int cityCount;

  @override
  bool operator ==(Object other) =>
      other is FactCatalogStats &&
      other.factCount == factCount &&
      other.cityCount == cityCount;

  @override
  int get hashCode => Object.hash(factCount, cityCount);

  @override
  String toString() =>
      'FactCatalogStats(factCount: $factCount, cityCount: $cityCount)';
}

/// Die Zahlen zu [allFactsProvider].
///
/// Lädt nichts selbst. Solange die Fakten laden oder ihr Abruf scheitert,
/// trägt der Provider denselben Zustand; was der Bildschirm dann zeigt,
/// entscheidet der Bildschirm.
final FutureProvider<FactCatalogStats> factCatalogStatsProvider =
    FutureProvider<FactCatalogStats>((ref) async {
      final List<Fact> facts = await ref.watch(allFactsProvider.future);
      return FactCatalogStats.of(facts);
    }, retry: leaveToLoadRecovery);
