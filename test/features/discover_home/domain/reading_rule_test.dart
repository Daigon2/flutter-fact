import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/reading_rule.dart';
import 'package:flutter_test/flutter_test.dart';

DiscoverItem story(int id) => DiscoverItem(
  id: 'story-$id',
  title: 'Geschichte $id',
  target: StoryTarget(id),
);

void main() {
  final List<DiscoverItem> many = <DiscoverItem>[
    for (int i = 1; i <= 40; i++) story(i),
  ];

  List<String> ids(
    Iterable<DiscoverItem> stories, {
    required int mix,
    Set<int> withheld = const <int>{},
  }) => <String>[
    for (final DiscoverItem item in pickReading(
      stories,
      mix: mix,
      withheld: withheld,
    ))
      item.id,
  ];

  test('höchstens zehn', () {
    expect(ids(many, mix: 0), hasLength(maxReadingEntries));
    expect(ids(many.take(3), mix: 0), hasLength(3));
    expect(ids(const <DiscoverItem>[], mix: 0), isEmpty);
  });

  test('dieselbe Mischung gibt dasselbe, gleich in welcher Reihenfolge', () {
    expect(ids(many, mix: 4), ids(many, mix: 4));
    expect(ids(many.reversed, mix: 4), ids(many, mix: 4));
  });

  test('die nächste Mischung zeigt etwas anderes', () {
    for (int mix = 0; mix < 8; mix++) {
      expect(ids(many, mix: mix), isNot(ids(many, mix: mix + 1)));
    }
    final Set<String> seen = <String>{
      for (int mix = 0; mix < 8; mix++) ...ids(many, mix: mix),
    };
    expect(seen.length, greaterThan(25));
  });

  test('Zurückgehaltene fehlen, die übrigen behalten ihren Platz', () {
    final List<String> before = ids(many, mix: 2);
    final int gone = int.parse(before[3].split('-').last);

    final List<String> after = ids(many, mix: 2, withheld: <int>{gone});

    expect(after, isNot(contains('story-$gone')));
    expect(after.take(9), <String>[...before]..removeAt(3));
    expect(after, hasLength(10));
  });
}
