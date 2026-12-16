import 'package:fact_app/features/collection/application/avatar_patches.dart';
import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Stadt-Aufnäher auf dem Rucksack (P31), `kiosk.jsx:141-147`.
///
/// Gerechnet wird über das Regal. Die Tests bauen deshalb echte Fakten und
/// laufen durch [libraryShelfOf]: so prüfen sie die Schwelle an derselben
/// Zählung, die auch der Buchrücken zeigt.
void main() {
  /// [count] Fakten in [city], Kennungen ab [firstId].
  List<Fact> factsIn(String city, int count, {required int firstId}) => <Fact>[
    for (int i = 0; i < count; i++)
      Fact(
        id: FactId(firstId + i),
        content: FactText(title: '$city $i'),
        city: FactCity(city),
      ),
  ];

  /// Alle Kennungen in [facts].
  Set<int> allOf(List<Fact> facts) =>
      facts.map((Fact fact) => fact.id.value).toSet();

  const int muenchenBlue = 0x1E5FAD;
  const int regensburgRed = 0xB03018;
  const int weimarGold = 0x9A7C10;
  const int passauTeal = 0x1A7C6A;

  group('Schwelle', () {
    test('neun Geschichten geben keinen Aufnäher', () {
      final List<Fact> facts = factsIn('München', 20, firstId: 1);
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(facts: facts, collected: allOf(facts.sublist(0, 9))),
      );
      expect(patches, isEmpty);
    });

    test('genau zehn geben einen, in der Farbe der Stadt', () {
      // `per[k].have >= 10`: einschließlich.
      final List<Fact> facts = factsIn('München', 20, firstId: 1);
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(facts: facts, collected: allOf(facts.sublist(0, 10))),
      );
      expect(patches, <int>[muenchenBlue]);
    });

    test('die Schwelle ist die der Quelle', () {
      expect(avatarPatchMinimumStories, 10);
      expect(avatarPatchMaximum, 4);
    });
  });

  group('Mehrere Städte', () {
    test('jede Stadt über der Schwelle zählt, nicht nur eine', () {
      // Die Quelle zählt **alle** Städte, nicht die, in der man steht.
      final List<Fact> muenchen = factsIn('München', 12, firstId: 1);
      final List<Fact> regensburg = factsIn('Regensburg', 15, firstId: 100);
      final List<Fact> weimar = factsIn('Weimar', 15, firstId: 200);
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(
          facts: <Fact>[...muenchen, ...regensburg, ...weimar],
          collected: <int>{
            ...allOf(muenchen),
            ...allOf(regensburg.sublist(0, 14)),
            ...allOf(weimar.sublist(0, 9)),
          },
        ),
      );
      // Regensburg 14 vor München 12; Weimar mit 9 fehlt.
      expect(patches, <int>[regensburgRed, muenchenBlue]);
    });

    test('höchstens vier, die mit den meisten Geschichten', () {
      final List<Fact> facts = <Fact>[
        ...factsIn('München', 10, firstId: 1),
        ...factsIn('Regensburg', 11, firstId: 100),
        ...factsIn('Weimar', 12, firstId: 200),
        ...factsIn('Passau', 13, firstId: 300),
        ...factsIn('Rom', 14, firstId: 400),
      ];
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(facts: facts, collected: allOf(facts)),
      );
      expect(patches, hasLength(4));
      expect(patches, isNot(contains(muenchenBlue)));
      expect(patches.sublist(1), <int>[passauTeal, weimarGold, regensburgRed]);
    });

    test('Gleichstand folgt der Regalfolge', () {
      // München steht im Regal vor Regensburg (`walletCityOrder`), auch
      // wenn Regensburg in den Daten zuerst kommt.
      final List<Fact> regensburg = factsIn('Regensburg', 10, firstId: 100);
      final List<Fact> muenchen = factsIn('München', 10, firstId: 1);
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(
          facts: <Fact>[...regensburg, ...muenchen],
          collected: <int>{...allOf(regensburg), ...allOf(muenchen)},
        ),
      );
      expect(patches, <int>[muenchenBlue, regensburgRed]);
    });

    test('eine Stadt ohne eigene Palette bekommt die Vorgabefarbe', () {
      final List<Fact> facts = factsIn('Kleinstadt', 10, firstId: 1);
      final List<int> patches = avatarPatchColorsOf(
        libraryShelfOf(facts: facts, collected: allOf(facts)),
      );
      expect(patches, <int>[0x5C4A30]);
      expect(walletCityDefault.color, '#5C4A30');
    });
  });

  test('ohne Regal keine Aufnäher', () {
    expect(avatarPatchColorsOf(const <LibraryVolume>[]), isEmpty);
  });

  test('jede Palette hat eine Farbe, die sich lesen lässt', () {
    // Die Umrechnung fällt bei einer kaputten Farbe auf Schwarz zurück,
    // statt zu werfen. Dieser Test hält fest, dass das nie nötig ist.
    for (final WalletCityRecord record in <WalletCityRecord>[
      ...walletCityRecords,
      walletCityDefault,
    ]) {
      expect(
        record.color,
        matches(RegExp(r'^#[0-9A-Fa-f]{6}$')),
        reason: record.key,
      );
    }
  });

  group('Provider', () {
    test('rechnet aus allen Fakten und dem Sammelstand', () async {
      final List<Fact> facts = <Fact>[
        ...factsIn('München', 10, firstId: 1),
        ...factsIn('Regensburg', 10, firstId: 100),
      ];
      final ProviderContainer container = ProviderContainer(
        overrides: [
          allFactsProvider.overrideWith((ref) async => facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(
              factsIn(
                'München',
                10,
                firstId: 1,
              ).map((Fact fact) => fact.id).toList(),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<List<int>> sub = container.listen(
        avatarPatchColorsProvider,
        (_, _) {},
      );
      addTearDown(sub.close);

      expect(sub.read(), isEmpty, reason: 'Solange das Regal lädt.');
      await container.read(libraryShelfProvider.future);

      expect(container.read(avatarPatchColorsProvider), <int>[muenchenBlue]);
    });
  });
}
