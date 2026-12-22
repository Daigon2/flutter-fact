import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein archivierter Fakt im Reisebuch seines Sammlers (P96, J79, E-216).
///
/// Der Server zählt ihn im Stadtfortschritt für den, der ihn gesammelt hat,
/// in Zähler und Nenner weiter (E-215, `get_my_medals`). Der Buchrücken zählt
/// hier dieselbe Zahl.
void main() {
  Fact fact(int id, {bool archived = false}) => Fact(
    id: FactId(id),
    content: FactText(title: 'Fakt $id'),
    city: const FactCity('München'),
    categoryId: 'hist',
    isApproved: !archived,
    isArchived: archived,
  );

  ProviderContainer containerWith({
    required List<Fact> published,
    required List<Fact> archived,
    required List<int> collected,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        allFactsProvider.overrideWith((Ref ref) async => published),
        myArchivedFactsProvider.overrideWith((Ref ref) async => archived),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(<FactId>[
            for (final int id in collected) FactId(id),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('der Buchrücken zählt ihn in Zähler und Nenner', () async {
    final ProviderContainer container = containerWith(
      published: <Fact>[fact(1), fact(2)],
      archived: <Fact>[fact(9, archived: true)],
      collected: <int>[9],
    );

    final LibraryVolume volume = (await container.read(
      libraryShelfProvider.future,
    )).single;

    expect(volume.collected, 1);
    expect(volume.total, 3);
  });

  test('ohne archivierte Fakten bleibt alles wie vorher', () async {
    // Der Stand der Live-Datenbank ohne `get_my_archived_facts`.
    final ProviderContainer container = containerWith(
      published: <Fact>[fact(1), fact(2)],
      archived: const <Fact>[],
      collected: <int>[1, 9],
    );

    final LibraryVolume volume = (await container.read(
      libraryShelfProvider.future,
    )).single;

    expect(volume.collected, 1);
    expect(volume.total, 2);
  });

  test('das Kapitel zählt ihn, und der Lesemodus blättert zu ihm', () async {
    final ProviderContainer container = containerWith(
      published: <Fact>[fact(1)],
      archived: <Fact>[fact(9, archived: true)],
      collected: <int>[1, 9],
    );
    final String cityKey = (await container.read(
      libraryShelfProvider.future,
    )).single.cityKey;

    final LibraryChapter chapter =
        (await container.read(
          libraryChaptersProvider(cityKey).future,
        )).singleWhere(
          (LibraryChapter c) => c.categoryKey == libraryCategoryKeyOf('hist'),
        );
    expect(chapter.collected, 2);
    expect(chapter.total, 2);

    await container.read(travelBookFactsProvider.future);
    final List<Fact> order = container.read(
      libraryReaderOrderProvider(LibraryReaderKey(cityKey: cityKey)),
    );
    expect(order.map((Fact f) => f.id.value), containsAll(<int>[1, 9]));
  });

  test('unter „Gemerkt“ bleibt ein gemerkter archivierter Fakt', () async {
    // Sonst bliebe das Lesezeichen am Server, und die Akte, in der es sich
    // entfernen lässt, wäre von hier nicht mehr erreichbar.
    final ProviderContainer container = ProviderContainer(
      overrides: [
        allFactsProvider.overrideWith((Ref ref) async => <Fact>[fact(1)]),
        myArchivedFactsProvider.overrideWith(
          (Ref ref) async => <Fact>[fact(9, archived: true)],
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(const <FactId>[FactId(9)]),
        ),
        savedFactsStoreForAccountProvider(null).overrideWithValue(
          InMemoryCollectedFactsStore(const <FactId>[FactId(9), FactId(1)]),
        ),
      ],
    );
    addTearDown(container.dispose);
    final ProviderSubscription<List<Fact>?> sub = container.listen(
      librarySavedFactsProvider,
      (_, _) {},
    );
    addTearDown(sub.close);

    await container.read(travelBookFactsProvider.future);

    expect(sub.read()?.map((Fact f) => f.id.value), <int>[9, 1]);
  });
}
