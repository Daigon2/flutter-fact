import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Regal als Lesemodell: Reihenfolge, Zählung, Ausstattung.
void main() {
  Fact factWith({required int id, String? city}) => Fact(
    id: FactId(id),
    content: FactText(title: 'Titel $id'),
    city: city == null ? null : FactCity(city),
  );

  List<LibraryVolume> shelfOf(
    List<Fact> facts, [
    Set<int> collected = const {},
  ]) => libraryShelfOf(facts: facts, collected: collected);

  test('eine Stadt mit Fakten bekommt einen Band, gezählt wird beides', () {
    final List<LibraryVolume> shelf = shelfOf(
      <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'München'),
      ],
      <int>{2},
    );

    final LibraryVolume volume = shelf.single;
    expect(volume.cityKey, 'muenchen');
    expect(volume.total, 3);
    expect(volume.collected, 1);
  });

  test('eine Stadt ohne Fakten steht nicht im Regal', () {
    // Zwölf Städte haben eine Palette, aber nur eine hat Daten. Die
    // Quelle filtert genauso (`screen-wallet.jsx:1831`).
    final List<LibraryVolume> shelf = shelfOf(<Fact>[
      factWith(id: 1, city: 'Passau'),
    ]);

    expect(shelf.map((LibraryVolume v) => v.cityKey), <String>['passau']);
  });

  test('die Regalfolge der Quelle gilt, danach kommen die Übrigen', () {
    // Absichtlich in einer anderen Reihenfolge übergeben als sie im Regal
    // stehen sollen. Weimar kommt vor München in den Daten und steht im Regal
    // dahinter, weil `WalletCityOrder` es dorthin setzt.
    final List<LibraryVolume> shelf = shelfOf(<Fact>[
      factWith(id: 1, city: 'Weimar'),
      factWith(id: 2, city: 'Köln'),
      factWith(id: 3, city: 'Rom'),
      factWith(id: 4, city: 'München'),
      factWith(id: 5, city: 'Berlin'),
    ]);

    expect(shelf.map((LibraryVolume v) => v.cityKey), <String>[
      'muenchen',
      'rom',
      'weimar',
      'koeln',
      'berlin',
    ]);
  });

  test('die Übrigen folgen ihrem ersten Vorkommen in den Daten', () {
    final List<LibraryVolume> shelf = shelfOf(<Fact>[
      factWith(id: 1, city: 'Köln'),
      factWith(id: 2, city: 'Berlin'),
      factWith(id: 3, city: 'Köln'),
    ]);

    expect(shelf.map((LibraryVolume v) => v.cityKey), <String>[
      'koeln',
      'berlin',
    ]);
  });

  test(
    'eine Stadt mit Palette trägt ihre Farben, ihren Namen und ihre Nummer',
    () {
      final LibraryVolume volume = shelfOf(<Fact>[
        factWith(id: 1, city: 'münchen'),
      ]).single;

      expect(volume.hasOwnPalette, isTrue);
      expect(volume.name, 'München');
      expect(volume.bandNumber, 1);
      expect(volume.palette.color, '#1E5FAD');
      expect(volume.regionIn('de'), 'Bayern · Hauptstadt');
    },
  );

  test('auf Englisch stehen Name und Region englisch auf dem Band (E-94)', () {
    final LibraryVolume volume = shelfOf(<Fact>[
      factWith(id: 1, city: 'München'),
    ]).single;

    expect(volume.nameIn('en'), 'Munich');
    expect(volume.regionIn('en'), 'Bavaria · Capital');
    expect(volume.nameIn('de'), 'München');
  });

  test('eine Stadt ohne Palette behält in jeder Sprache ihren Datennamen', () {
    // Sonst stünde dort das „?“ aus `WalletCityDefault`.
    final LibraryVolume volume = shelfOf(<Fact>[
      factWith(id: 1, city: 'Köln'),
    ]).single;

    expect(volume.nameIn('de'), 'Köln');
    expect(volume.nameIn('en'), 'Köln');
    expect(volume.regionIn('en'), isEmpty);
  });

  test('alle zwölf Städte tragen beide Sprachen', () {
    expect(walletCityRecords, hasLength(12));
    for (final WalletCityRecord record in walletCityRecords) {
      for (final WalletCityText text in <WalletCityText>[
        record.name,
        record.region,
      ]) {
        expect(text.de.trim(), isNotEmpty, reason: record.key);
        expect(text.en.trim(), isNotEmpty, reason: record.key);
      }
    }
    // Stichprobe an den Namen, die sich wirklich unterscheiden.
    expect(<String>[
      for (final WalletCityRecord record in walletCityRecords)
        if (record.name.de != record.name.en) record.name.en,
    ], unorderedEquals(<String>['Munich', 'Rome', 'Nuremberg', 'Vienna']));
  });

  test('die englischen Städtenamen führen auf denselben Band', () {
    // `WalletCityAliases` der Quelle. Ohne sie stünde neben „Wien“ ein
    // zweiter Band „Vienna“ ohne Farben.
    final List<LibraryVolume> shelf = shelfOf(<Fact>[
      factWith(id: 1, city: 'Wien'),
      factWith(id: 2, city: 'Vienna'),
      factWith(id: 3, city: 'Nürnberg'),
      factWith(id: 4, city: 'Nuremberg'),
    ]);

    expect(shelf.map((LibraryVolume v) => (v.cityKey, v.total)), <Object>[
      ('nuernberg', 2),
      ('wien', 2),
    ]);
  });

  test('eine Stadt ohne Palette bekommt die Vorgabe und keine Nummer', () {
    final LibraryVolume volume = shelfOf(<Fact>[
      factWith(id: 1, city: 'Köln'),
    ]).single;

    expect(volume.hasOwnPalette, isFalse);
    expect(volume.palette, walletCityDefault);
    // `bandNo` ist in der Vorgabe `0`, und `0` heißt „keine Nummer".
    expect(volume.bandNumber, isNull);
  });

  test('ohne Palette steht der Anzeigename der Spalte auf dem Rücken', () {
    // **Und nicht der großgeschriebene Schlüssel.** Der wäre `Koeln`,
    // weil `_slugify` das `ö` umschreibt, und eine Ersatzschreibung in einem
    // Lesetext baut man nicht nach. Die Quelle zeigt `Köln`, weil ihr
    // Schlüssel den Umlaut behält.
    final LibraryVolume volume = shelfOf(<Fact>[
      factWith(id: 1, city: 'Köln'),
    ]).single;

    expect(volume.name, 'Köln');
    expect(volume.name, isNot(contains('oe')));
  });

  test('bei mehreren Schreibweisen gewinnt die erste aus den Daten', () {
    final LibraryVolume volume = shelfOf(<Fact>[
      factWith(id: 1, city: 'Köln'),
      factWith(id: 2, city: 'KÖLN'),
    ]).single;

    expect(volume.name, 'Köln');
    expect(volume.total, 2);
  });

  test('Rom und Rome ergeben einen Band mit zwei Fakten', () {
    final LibraryVolume volume = shelfOf(
      <Fact>[factWith(id: 1, city: 'Rom'), factWith(id: 2, city: 'Rome')],
      <int>{1, 2},
    ).single;

    expect(volume.total, 2);
    expect(volume.collected, 2);
    // Der Name kommt aus der Palette und nicht aus der Spalte, sonst hinge er
    // davon ab, welcher der beiden Fakten zuerst gelesen wurde.
    expect(volume.name, 'Rom');
  });

  test('ein Fakt ohne Stadt zählt in keinem Band mit', () {
    final List<LibraryVolume> shelf = shelfOf(
      <Fact>[factWith(id: 1, city: 'München'), factWith(id: 2, city: null)],
      <int>{1, 2},
    );

    final LibraryVolume volume = shelf.single;
    expect(volume.total, 1);
    expect(volume.collected, 1);
  });

  test('eine gesammelte Kennung ohne passenden Fakt zählt nichts hoch', () {
    final LibraryVolume volume = shelfOf(
      <Fact>[factWith(id: 1, city: 'München')],
      <int>{99},
    ).single;

    expect(volume.collected, 0);
  });

  test('ohne Fakten ist das Regal leer und nicht zwölf leere Bände', () {
    expect(shelfOf(<Fact>[]), isEmpty);
  });

  test('die Palettentabelle findet alle zwölf Städte der Quelle', () {
    const List<String> expected = <String>[
      'muenchen',
      'rom',
      'regensburg',
      'passau',
      'weimar',
      'piran',
      'goettingen',
      'bologna',
      'salzburg',
      'heidelberg',
      'nuernberg',
      'wien',
    ];
    expect(walletCityPalettes.keys.toSet(), expected.toSet());
    expect(libraryCityOrder, expected);
  });

  test('die Bände stehen nach ihrer Nummer im Regal', () {
    // Seit `d6ab624` (18.10.2026) folgt die Regalfolge der Quelle der
    // Bandnummer. Davor standen dort die Bände 1, 3, 5, 4, 2.
    expect(
      libraryCityOrder
          .map((String key) => walletCityPalettes[key]!.bandNo)
          .toList(),
      <int>[for (int i = 1; i <= 12; i++) i],
    );
  });

  test('Bände haben Wertgleichheit', () {
    final List<LibraryVolume> a = shelfOf(<Fact>[
      factWith(id: 1, city: 'München'),
    ]);
    final List<LibraryVolume> b = shelfOf(<Fact>[
      factWith(id: 1, city: 'München'),
    ]);

    expect(a.single, b.single);
    expect(a.single.hashCode, b.single.hashCode);
  });

  group('Regal oder „weitere Städte“ (P123)', () {
    final List<Fact> facts = <Fact>[
      factWith(id: 1, city: 'München'),
      factWith(id: 2, city: 'Rom'),
      factWith(id: 3, city: 'Weimar'),
    ];

    (List<String>, List<String>) split(Set<int> collected, {String? current}) {
      final result = libraryShelfSplit(
        shelfOf(facts, collected),
        currentCityKey: current,
      );
      return (
        <String>[for (final LibraryVolume v in result.onShelf) v.cityKey],
        <String>[for (final LibraryVolume v in result.more) v.cityKey],
      );
    }

    test('im Regal stehen nur Städte mit Gesammeltem', () {
      final (List<String> onShelf, List<String> more) = split(<int>{2, 3});
      expect(onShelf, <String>['rom', 'weimar']);
      expect(more, <String>['muenchen']);
    });

    test('ohne Sammlung steht die aktuelle Stadt da, sonst die erste', () {
      expect(split(<int>{}, current: 'rom').$1, <String>['rom']);
      expect(split(<int>{}, current: 'rom').$2, <String>['muenchen', 'weimar']);
      expect(split(<int>{}, current: 'wien').$1, <String>['muenchen']);
      expect(split(<int>{}).$1, <String>['muenchen']);
    });

    test('ohne Bände ist beides leer', () {
      final result = libraryShelfSplit(const <LibraryVolume>[]);
      expect(result.onShelf, isEmpty);
      expect(result.more, isEmpty);
    });
  });
}
