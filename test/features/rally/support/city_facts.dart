/// Erfundene Fakten auf einem Meterraster, für die Route der Runde.
library;

import 'dart:math' as math;

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Wo die Gruppe steht.
const RoundPoint home = RoundPoint(48.137, 11.575);

/// [north] und [east] Meter von [home].
RoundPoint away({double north = 0, double east = 0}) => RoundPoint(
  home.latitude + north / 111194.93,
  home.longitude + east / (111194.93 * math.cos(home.latitude * math.pi / 180)),
);

/// Ein Rätsel in der Fassung `v[no]`.
FactPuzzle puzzle(
  int no, {
  String type = 'mcq',
  String? findability,
  List<String> languages = const <String>['de', 'en'],
}) => FactPuzzle(
  question: 'Was siehst du? ($no)',
  id: 'p$no',
  versionId: 'v$no',
  type: type,
  findability: findability,
  languageCodes: languages,
);

/// Ein Fakt „Ort [no]“ mit einem passenden Rätsel.
Fact place(
  int no, {
  double north = 0,
  double east = 0,
  String city = 'stadt',
  List<FactPuzzle>? puzzles,
}) {
  final RoundPoint at = away(north: north, east: east);
  return Fact(
    id: FactId(no),
    content: FactText(title: 'Fakt $no', place: 'Ort $no, Altstadt'),
    coordinates: FactCoordinates(
      latitude: at.latitude,
      longitude: at.longitude,
    ),
    city: FactCity(city, id: CityId(city)),
    puzzles: puzzles ?? <FactPuzzle>[puzzle(no)],
  );
}

/// Ein Gitter aus `(2 * reach + 1)²` Fakten, alle [spacing] Meter, die Mitte
/// [north] Meter von [home].
List<Fact> grid({
  required double spacing,
  int reach = 4,
  double north = 0,
  int firstId = 1,
}) {
  int id = firstId;
  return <Fact>[
    for (int row = -reach; row <= reach; row++)
      for (int column = -reach; column <= reach; column++)
        place(id++, north: north + row * spacing, east: column * spacing),
  ];
}
