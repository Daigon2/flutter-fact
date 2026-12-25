import 'dart:async';

import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Zahlen des Startbildschirms, P34. Regel der Quelle:
/// `authComputeStats`, `screen-auth.jsx:321-342`.
void main() {
  var nextId = 0;
  Fact fact({
    String? city = 'München',
    bool located = true,
    bool userCreated = false,
    bool approved = true,
  }) => Fact(
    id: FactId(++nextId),
    content: const FactText(title: 'T'),
    city: city == null ? null : FactCity(city),
    coordinates: located
        ? const FactCoordinates(latitude: 48.137, longitude: 11.575)
        : null,
    isUserCreated: userCreated,
    isApproved: approved,
  );

  group('FactCatalogStats.of', () {
    test('ohne Fakten ist alles null', () {
      expect(
        FactCatalogStats.of(const <Fact>[]),
        const FactCatalogStats(factCount: 0, cityCount: 0),
      );
    });

    test('zählt Städte nach der Spalte, nicht nach Fakten', () {
      final stats = FactCatalogStats.of(<Fact>[
        fact(),
        fact(),
        fact(city: 'Regensburg'),
        fact(city: 'Wien'),
      ]);
      expect(stats, const FactCatalogStats(factCount: 4, cityCount: 3));
    });

    test('dieselbe Stadt in anderer Schreibweise ist eine Stadt', () {
      // `FactCity.slug` faltet Umlaute und Großschreibung, wie der
      // Reiseführer (E-75). `Muenchen` und `München` sind dieselbe Stadt.
      final stats = FactCatalogStats.of(<Fact>[
        fact(),
        fact(city: 'Muenchen'),
        fact(city: 'MÜNCHEN'),
      ]);
      expect(stats.cityCount, 1);
    });

    test('Geschichten von Nutzern zählen, ungeprüfte und ortlose nicht', () {
      // Die Quelle lässt Nutzer weg. Reisebuch und Karte zeigen sie (E-1016).
      final stats = FactCatalogStats.of(<Fact>[
        fact(),
        fact(city: 'Berlin', userCreated: true),
        fact(city: 'Hamburg', approved: false),
        fact(city: 'Köln', located: false),
      ]);
      expect(stats, const FactCatalogStats(factCount: 2, cityCount: 2));
    });

    test('ein Fakt ohne Stadt zählt als Geschichte, nicht als Stadt', () {
      final stats = FactCatalogStats.of(<Fact>[fact(city: null), fact()]);
      expect(stats, const FactCatalogStats(factCount: 2, cityCount: 1));
    });

    test('ein leerer Stadtname eröffnet keine Stadt', () {
      // `slug` entfernt alles außer a bis z; „—“ wird zur leeren Kennung.
      final stats = FactCatalogStats.of(<Fact>[fact(city: '—')]);
      expect(stats, const FactCatalogStats(factCount: 1, cityCount: 0));
    });
  });

  group('factCatalogStatsProvider', () {
    test('rechnet aus allFactsProvider, ohne eigenen Abruf', () async {
      final container = ProviderContainer(
        overrides: [
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[fact(), fact(city: 'Wien')],
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        await container.read(factCatalogStatsProvider.future),
        const FactCatalogStats(factCount: 2, cityCount: 2),
      );
    });

    test('lädt, solange die Fakten laden', () async {
      final pending = Completer<List<Fact>>();
      final container = ProviderContainer(
        overrides: [allFactsProvider.overrideWith((ref) => pending.future)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        factCatalogStatsProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);

      expect(container.read(factCatalogStatsProvider).isLoading, isTrue);
      expect(container.read(factCatalogStatsProvider).value, isNull);

      pending.complete(<Fact>[fact()]);
      await container.read(factCatalogStatsProvider.future);
      expect(
        container.read(factCatalogStatsProvider).value,
        const FactCatalogStats(factCount: 1, cityCount: 1),
      );
    });

    test('ein Fehlschlag liefert keinen Wert, keine falsche Null', () async {
      final container = ProviderContainer(
        // Ohne Wiederholung, sonst hinterließe der Fehlschlag einen Zeitgeber.
        retry: (_, _) => null,
        overrides: [
          allFactsProvider.overrideWith(
            (ref) => Future<List<Fact>>.error(StateError('offline')),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        factCatalogStatsProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);

      await expectLater(
        container.read(factCatalogStatsProvider.future),
        throwsStateError,
      );
      expect(container.read(factCatalogStatsProvider).hasError, isTrue);
      expect(container.read(factCatalogStatsProvider).value, isNull);
    });
  });
}
