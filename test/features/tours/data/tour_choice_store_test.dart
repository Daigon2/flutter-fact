import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/tours/data/key_value_tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die letzte Wahl von Highlights und Themen (P133, Abschnitt 5).
void main() {
  for (final (String name, TourChoiceStore Function() create)
      in <(String, TourChoiceStore Function())>[
        ('flüchtig', InMemoryTourChoiceStore.new),
        (
          'Gerätespeicher',
          () => KeyValueTourChoiceStore(InMemoryKeyValueStore()),
        ),
      ]) {
    test('Vertrag, $name: jede Wahl kommt zurück, auch die leere', () async {
      final TourChoiceStore store = create();
      expect(store.read(), isNull);
      for (final TourChoice choice in <TourChoice>[
        const TourChoice(hasHighlights: true, topics: <String>{}),
        const TourChoice(
          hasHighlights: false,
          topics: <String>{'nature', 'myth'},
        ),
        const TourChoice(hasHighlights: false, topics: <String>{}),
      ]) {
        await store.write(choice);
        expect(store.read(), choice);
      }
    });
  }

  test('jedes Konto hat seinen Eintrag, der Gast auch', () async {
    final InMemoryKeyValueStore device = InMemoryKeyValueStore();
    const TourChoice choice = TourChoice(
      hasHighlights: true,
      topics: <String>{'myth'},
    );
    await KeyValueTourChoiceStore(device, account: 'a').write(choice);
    expect(KeyValueTourChoiceStore(device, account: 'a').read(), choice);
    expect(KeyValueTourChoiceStore(device, account: 'b').read(), isNull);
    expect(KeyValueTourChoiceStore(device).read(), isNull);
  });

  test('ein kaputter Eintrag liest sich wie keiner', () {
    for (final String raw in <String>[
      'kein json',
      '[]',
      '{}',
      '{"highlights":1,"topics":[]}',
      '{"highlights":true}',
      '{"highlights":true,"topics":[1]}',
    ]) {
      expect(
        KeyValueTourChoiceStore(
          InMemoryKeyValueStore(<String, Object>{
            KeyValueTourChoiceStore.storageKey: raw,
          }),
        ).read(),
        isNull,
        reason: raw,
      );
    }
  });
}
