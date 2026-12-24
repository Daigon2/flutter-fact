import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/planned_game.dart';
import '../support/rally_game.dart';

/// Woran man Teams auseinanderhält (E-876).
void main() {
  final List<Color> flags = <Color>[
    for (int no = 1; no <= 8; no++) TeamFlag.colorOf(no),
  ];

  test('die Buchstaben auf jeder Fahne sind zu lesen', () {
    for (final Color flag in flags) {
      expect(contrastBetween(flag, Colors.white), greaterThanOrEqualTo(4.5));
    }
  });

  for (final MapEntry<String, List<List<double>>> sight in _sights.entries) {
    test('zwei Teams sehen nie gleich aus, ${sight.key}', () {
      final List<String> alike = <String>[
        for (int a = 0; a < 8; a++)
          for (int b = a + 1; b < 8; b++)
            if (_distance(flags[a], flags[b], sight.value) case final double far
                when far < 10)
              '${a + 1} und ${b + 1}: ${far.toStringAsFixed(1)}',
      ];
      expect(alike, isEmpty);
    });
  }

  for (final (String name, ThemeData theme, FactColors colors)
      in <(String, ThemeData, FactColors)>[
        ('hell', FactTheme.light(), FactColors.light),
        ('dunkel', FactTheme.dark(), FactColors.dark),
      ]) {
    testWidgets('Balken in Teamfarbe heben sich ab, $name', (tester) async {
      late List<Color> bars;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (BuildContext context) {
              bars = <Color>[
                for (int no = 1; no <= 8; no++) TeamFlag.lineOf(context, no),
              ];
              return const SizedBox();
            },
          ),
        ),
      );
      for (final Color bar in bars) {
        for (final Color ground in <Color>[
          colors.bg,
          colors.surface,
          colors.surface2,
        ]) {
          expect(contrastBetween(bar, ground), greaterThanOrEqualTo(3));
        }
      }
    });
  }

  test('ein Handy je Team heißt wie sein Team, ein gelöschtes Konto nicht', () {
    RoundMember member({String? name, int? team, bool isPresent = true}) =>
        RoundMember(
          id: const MemberId('m'),
          name: name,
          team: team,
          isLead: false,
          isMe: false,
          isPresent: isPresent,
          lastSeen: DateTime.utc(2026, 12, 24),
        );
    final AppStrings de = AppStrings.of(AppLanguage.de);
    expect(roundNameOf(member(name: 'Mia', team: 1), de), 'Mia');
    expect(roundNameOf(member(team: 1), de), 'Löwen');
    expect(roundNameOf(member(), de), 'Mitspieler');
    expect(roundNameOf(member(team: 1, isPresent: false), de), 'Mitspieler');
  });

  test('springt ein neues Handy ein, war die Antwort trotzdem vom eigenen '
      'Team', () async {
    final PlannedGame game = PlannedGame(InMemoryRallyWorld());
    final RallyPlayer lead = await game.account('Tom');
    final List<RallyPlayer> phones = await game.teamsOut(
      lead,
      await game.plan(lead),
    );
    await phones.first.playAll(count: 1);
    final RallyPlayer spare = await game.account('neu');
    await spare.join(await lead.appointment());
    await game.pass(RoundRules.leadSilence);
    await spare.act(const ChooseTeam(1, takeOver: true));
    final RoundSnapshot round = await spare.look();
    final MemberId by = round.stations.first.answers.last.by;
    expect(by, isNot(round.me.id));
    expect(isFromMate(round, by), isFalse);
  });

  test('im Schnellstart war es jemand anderes', () async {
    final RallyGame game = RallyGame(InMemoryRallyWorld());
    final List<RallyPlayer> two = await game.running(2);
    await two.first.playAll(count: 1);
    final RoundSnapshot round = await two.last.look();
    final MemberId by = round.stations.first.answers.last.by;
    expect(isFromMate(round, by), isTrue);
    expect(isFromMate(round, round.me.id), isFalse);
  });
}

/// Was bei einer Farbschwäche ankommt, auf linearem Licht (Machado, Oliveira
/// und Fernandes 2009, volle Ausprägung).
const Map<String, List<List<double>>> _sights = <String, List<List<double>>>{
  'ohne Farbschwäche': <List<double>>[
    <double>[1, 0, 0],
    <double>[0, 1, 0],
    <double>[0, 0, 1],
  ],
  'ohne Rot': <List<double>>[
    <double>[0.152286, 1.052583, -0.204868],
    <double>[0.114503, 0.786281, 0.099216],
    <double>[-0.003882, -0.048116, 1.051998],
  ],
  'ohne Grün': <List<double>>[
    <double>[0.367322, 0.860646, -0.227968],
    <double>[0.280085, 0.672501, 0.047413],
    <double>[-0.011820, 0.042940, 0.968881],
  ],
  'ohne Blau': <List<double>>[
    <double>[1.255528, -0.076749, -0.178779],
    <double>[-0.078411, 0.930809, 0.147602],
    <double>[0.004733, 0.691367, 0.303900],
  ],
};

/// Der Abstand zweier Farben in CIELAB. Ab etwa 10 sieht man ihn auf einen
/// Blick.
double _distance(Color a, Color b, List<List<double>> sight) {
  final List<double> x = _lab(a, sight);
  final List<double> y = _lab(b, sight);
  return math.sqrt(
    <double>[
      for (int i = 0; i < 3; i++) math.pow(x[i] - y[i], 2).toDouble(),
    ].reduce((double sum, double part) => sum + part),
  );
}

List<double> _lab(Color color, List<List<double>> sight) {
  double linear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  final List<double> light = <double>[
    linear(color.r),
    linear(color.g),
    linear(color.b),
  ];
  List<double> through(List<List<double>> matrix, List<double> v) => <double>[
    for (final List<double> row in matrix)
      row[0] * v[0] + row[1] * v[1] + row[2] * v[2],
  ];
  final List<double> seen = <double>[
    for (final double c in through(sight, light)) c.clamp(0, 1),
  ];
  final List<double> xyz = through(const <List<double>>[
    <double>[0.4124 / 0.95047, 0.3576 / 0.95047, 0.1805 / 0.95047],
    <double>[0.2126, 0.7152, 0.0722],
    <double>[0.0193 / 1.08883, 0.1192 / 1.08883, 0.9505 / 1.08883],
  ], seen);
  final List<double> f = <double>[
    for (final double t in xyz)
      t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116,
  ];
  return <double>[116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])];
}
