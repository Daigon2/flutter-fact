import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';

/// Die 50 echten Geschichten aus der Pipeline vom 23.12.2026: wo sie liegen
/// und welche Stufen und Formen ihre Aufgaben haben. Ohne Texte.
///
/// Nummer, Breite, Länge, Kategorie, Aufgaben (`l`, `m`, `s` je Stufe).
const List<(int, double, double, String, String)> _rows =
    <(int, double, double, String, String)>[
      (21, 48.13845, 11.57019, 'kirche', 'l:mcq m:zahl s:mcq'),
      (22, 48.13857, 11.57260, 'myth', 'l:mcq m:zahl'),
      (23, 48.13749, 11.57502, 'myth', 'l:mcq m:mcq s:mcq'),
      (24, 48.13650, 11.57600, 'kirche', ''),
      (25, 48.13603, 11.57396, 'arch', 'm:zahl'),
      (26, 48.13524, 11.57636, 'kul', 'l:mcq m:zahl'),
      (27, 48.13902, 11.56716, 'fun', 'l:mcq m:mcq s:mcq'),
      (28, 48.14010, 11.56842, 'dark', 'm:mcq s:mcq'),
      (29, 48.14004, 11.57301, 'heute', 'l:mcq s:mcq'),
      (30, 48.14105, 11.57465, 'pers', 'l:mcq m:mcq'),
      (31, 48.13800, 11.58000, 'kul', 'l:mcq m:zahl'),
      (32, 48.13717, 11.57617, 'fun', 'l:mcq s:mcq'),
      (33, 48.13821, 11.57803, 'myth', 'l:mcq s:mcq'),
      (34, 48.13536, 11.57201, 'dark', 'm:mcq s:mcq'),
      (35, 48.13451, 11.57225, 'kirche', 'm:zahl s:zahl'),
      (36, 48.13684, 11.57654, 'dark', ''),
      (37, 48.13839, 11.56989, 'hist', 'l:mcq'),
      (38, 48.13502, 11.56974, 'kirche', 'l:mcq m:mcq'),
      (39, 48.13866, 11.56809, 'kirche', 's:zahl'),
      (40, 48.13912, 11.56645, 'hist', 'l:mcq s:mcq'),
      (41, 48.17672, 11.55870, 'myth', ''),
      (42, 48.17345, 11.55079, 'pers', 'l:mcq m:zahl s:mcq'),
      (43, 48.17430, 11.55117, 'arch', 'l:mcq m:mcq s:zahl'),
      (44, 48.17078, 11.55602, 'hist', 'm:mcq'),
      (45, 48.16765, 11.54838, 'pers', ''),
      (46, 48.17669, 11.54779, 'kult', 'l:mcq m:mcq'),
      (47, 48.17917, 11.55286, 'heute', 'l:mcq m:zahl s:wort'),
      (48, 48.13507, 11.57624, 'pers', 'm:mcq'),
      (49, 48.13527, 11.58033, 'arch', 'm:zahl'),
      (50, 48.13547, 11.58132, 'fun', 'l:zahl m:zahl'),
      (51, 48.13212, 11.58637, 'fun', 'l:mcq s:wort'),
      (52, 48.13104, 11.58754, 'kult', 'm:wort'),
      (53, 48.13188, 11.58809, 'kult', 'm:zahl'),
      (54, 48.14218, 11.57414, 'myth', 'm:mcq'),
      (55, 48.14198, 11.57531, 'kult', 'm:mcq'),
      (56, 48.13895, 11.57734, 'pers', 'm:mcq'),
      (57, 48.14300, 11.55169, 'kul', 'm:zahl'),
      (58, 48.17408, 11.54802, 'fun', 'm:zahl'),
      (59, 48.17854, 11.55561, 'pers', 'm:mcq'),
      (60, 48.13656, 11.55146, 'dark', 'l:mcq m:mcq'),
      (61, 48.13068, 11.59243, 'pers', 'm:mcq s:zahl'),
      (62, 48.13427, 11.56253, 'hist', 'm:mcq'),
      (63, 48.13223, 11.57339, 'pers', 'm:zahl'),
      (64, 48.14860, 11.55072, 'pers', 'm:mcq'),
      (65, 48.14687, 11.56460, 'kult', 'm:mcq'),
      (66, 48.13646, 11.59310, 'heute', 'l:mcq m:mcq'),
      (67, 48.13065, 11.54630, 'arch', 'l:mcq m:mcq'),
      (68, 48.14781, 11.55831, 'kul', 'l:mcq'),
      (69, 48.15369, 11.59184, 'pers', 'm:mcq'),
      (70, 48.21706, 11.62560, 'pers', 'm:mcq'),
    ];

/// München, so dicht wie beim Start.
List<Fact> munichFacts() => <Fact>[
  for (final (int id, double lat, double lng, String category, String tasks)
      in _rows)
    Fact(
      id: FactId(id),
      coordinates: FactCoordinates(latitude: lat, longitude: lng),
      categoryId: category,
      content: FactText(title: 'Fakt $id'),
      puzzles: <FactPuzzle>[
        for (final String task in tasks.split(' '))
          if (task.isNotEmpty)
            FactPuzzle(
              id: '$id-$task',
              question: 'Frage $id',
              type: task.substring(2),
              difficulty: PuzzleDifficulty.values.firstWhere(
                (PuzzleDifficulty each) => each.code.startsWith(task[0]),
              ),
            ),
      ],
    ),
];
