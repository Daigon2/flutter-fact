import 'dart:math' as math;

import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_fixtures.dart';

/// Der Planer, `docs/rebuild/nv1-rundgang.md` Abschnitt 4a. Die Kennungen P1
/// bis P17 stehen in `nv1-rundgang-faelle.md`.
void main() {
  final List<Fact> facts = referenceFacts(300, 2500, seed: 7);

  TourProposal propose(
    int minutes, {
    TourStart start = center,
    Set<FactTopic> topics = const <FactTopic>{},
    Set<FactId> highlights = const <FactId>{},
    Iterable<Fact>? from,
  }) => planTour(
    TourWish(
      start: start,
      minutes: minutes,
      topics: topics,
      highlights: highlights,
    ),
    from ?? facts,
  );

  TourPlan planned(
    int minutes, {
    TourStart start = center,
    Set<FactTopic> topics = const <FactTopic>{},
    Set<FactId> highlights = const <FactId>{},
    Iterable<Fact>? from,
  }) =>
      (propose(
                minutes,
                start: start,
                topics: topics,
                highlights: highlights,
                from: from,
              )
              as TourPlanned)
          .plan;

  List<int> ids(TourPlan plan) => <int>[
    for (final Fact stop in plan.stops) stop.id.value,
  ];

  group('P1, P18: die festen Erwartungen aus der Referenz', () {
    const Map<int, (List<int>, double)> expected = <int, (List<int>, double)>{
      30: (<int>[235, 40, 106], 26.69),
      60: (<int>[106, 84, 107, 198, 40], 55.58),
      90: (<int>[106, 84, 107, 174, 256, 198, 40], 78.10),
      120: (<int>[106, 159, 84, 107, 174, 61, 231, 256, 198, 40], 117.51),
      180: (
        <int>[
          ...<int>[106, 159, 236, 132, 269, 261, 173],
          ...<int>[230, 107, 174, 231, 256, 198, 40],
        ],
        169.37,
      ),
      240: (
        <int>[
          ...<int>[106, 159, 236, 295, 254, 132, 269, 267, 262],
          ...<int>[127, 170, 279, 74, 261, 173, 230, 107, 40],
        ],
        232.15,
      ),
    };
    for (final MapEntry<int, (List<int>, double)> entry in expected.entries) {
      test('${entry.key} Minuten', () {
        final TourPlan plan = planned(entry.key);
        expect(ids(plan), entry.value.$1);
        expect(plan.totalMinutes, closeTo(entry.value.$2, 0.1));
      });
    }

    test('Start 22 m neben Fakt 40: er ist Nummer 1 (P6)', () {
      final Fact near = facts[39];
      final TourPlan plan = planned(
        60,
        start: TourStart(
          latitude: near.coordinates!.latitude + 0.0002,
          longitude: near.coordinates!.longitude,
          kind: TourStartKind.mapPoint,
        ),
      );
      expect(ids(plan), <int>[40, 198, 256, 107, 84]);
      expect(plan.totalMinutes, closeTo(55.81, 0.1));
    });

    test('acht Fakten, gelockerte Stufe', () {
      final TourPlan plan = planned(60, from: referenceFacts(8, 900, seed: 3));
      expect(ids(plan), <int>[7, 3, 4, 6]);
      expect(plan.totalMinutes, closeTo(53.73, 0.1));
    });
  });

  group('immer gleich', () {
    test('P2: gemischte Reihenfolge ergibt dieselbe Route', () {
      final math.Random random = math.Random(1);
      for (final int minutes in <int>[60, 120, 240]) {
        final List<int> expected = ids(planned(minutes));
        for (int i = 0; i < 8; i++) {
          final List<Fact> shuffled = List<Fact>.of(facts)..shuffle(random);
          expect(ids(planned(minutes, from: shuffled)), expected);
        }
      }
    });

    test('P3: am selben Ort gewinnt die kleinere Nummer', () {
      final List<Fact> twins = <Fact>[
        factAt(12, north: 200),
        factAt(9, north: 200),
        factAt(20, east: 300),
        factAt(21, north: 300, east: 300),
      ];
      expect(ids(planned(60, from: twins)), contains(9));
      expect(ids(planned(60, from: twins)), isNot(contains(12)));
    });
  });

  test('P4: hält die Zeit und jede Teilstück-Grenze, ohne Doppelte', () {
    int routes = 0;
    for (int seed = 1; seed <= 12; seed++) {
      // Dichte und dünne Gegenden, die dünnen brauchen die Lockerung.
      final List<Fact> pool = referenceFacts(seed * 15, 1800, seed: seed);
      for (final int minutes in <int>[30, 60, 90, 120, 180, 240]) {
        final TourProposal proposal = propose(minutes, from: pool);
        if (proposal is! TourPlanned) {
          continue;
        }
        routes++;
        final TourPlan plan = proposal.plan;
        expect(plan.totalMinutes, lessThanOrEqualTo(minutes));
        expect(plan.stops.length, inInclusiveRange(3, 20));
        expect(plan.stops.toSet(), hasLength(plan.stops.length));

        final List<double> legs = plan.legsInMeters;
        expect(legs, hasLength(plan.stops.length + 1));
        double scale = 1;
        for (int i = 0; i < legs.length; i++) {
          final double limit = i == 0 || i == legs.length - 1 ? 900 : 650;
          scale = math.max(scale, legs[i] / limit);
        }
        expect(scale, lessThanOrEqualTo(2));
      }
    }
    // Sonst bewiese der Lauf nichts.
    expect(routes, greaterThan(50));
  });

  test('P4: der Rundweg endet am Start', () {
    final TourPlan plan = planned(90);
    final MapPosition start = plan.start.position;
    final MapPosition last = tourStopPosition(plan.stops.last);
    expect(plan.legsInMeters.last, closeTo(last.distanceInMetersTo(start), 1));
  });

  test('P5: 900 m und 650 m sind die Grenzen, weiter erst gelockert', () {
    // Nummer 1 liegt allein im Norden, nur Nummer 2 ist in ihrer Nähe. Die
    // drei anderen füllen die erste Stufe, gelockert wird also nicht.
    List<Fact> outpost(double far, double near) => <Fact>[
      factAt(1, north: far),
      factAt(2, north: near),
      factAt(3, north: -200),
      factAt(4, north: -300, east: 200),
    ];
    expect(ids(planned(120, from: outpost(899, 300))), contains(1));
    expect(ids(planned(120, from: outpost(903, 300))), isNot(contains(1)));
    expect(ids(planned(120, from: outpost(890, 241))), contains(1));
    expect(ids(planned(120, from: outpost(890, 239))), isNot(contains(1)));

    // Drei Fakten in einer Reihe, 660 m auseinander: erst die zweite Stufe
    // verbindet sie.
    final TourPlan relaxed = planned(
      180,
      from: <Fact>[
        factAt(1, north: 660),
        factAt(2, north: 1320),
        factAt(3, north: 1320, east: 660),
      ],
    );
    expect(ids(relaxed).toSet(), <int>{1, 2, 3});
  });

  test('P4: auch das Glätten hält die Grenze der ersten Stufe (E-431)', () {
    // Dichter Bestand: die erste Stufe reicht überall, gelockert wird nie.
    for (int i = 0; i < 100; i++) {
      final TourPlan plan = planned(
        <int>[120, 180, 240][i % 3],
        start: TourStart(
          latitude: centerLatitude + (i % 10 - 5) * 0.0015,
          longitude: centerLongitude + (i ~/ 10 - 5) * 0.002,
          kind: TourStartKind.mapPoint,
        ),
      );
      final List<double> legs = plan.legsInMeters;
      expect(legs.first, lessThanOrEqualTo(900));
      expect(legs.last, lessThanOrEqualTo(900));
      for (final double leg in legs.sublist(1, legs.length - 1)) {
        expect(leg, lessThanOrEqualTo(650), reason: 'Startpunkt $i');
      }
    }
  });

  group('zu wenig', () {
    test('P7: nur die Zeit reicht nicht (E-432)', () {
      const TourStart start = TourStart(
        latitude: 48.1224,
        longitude: 11.5615,
        kind: TourStartKind.mapPoint,
      );
      expect(
        propose(30, start: start),
        const TooFewStories(found: 2, enoughFromMinutes: 40),
      );
      // Und 40 Minuten reichen wirklich.
      expect(planned(40, start: start).stops, hasLength(3));
    });

    test('P7: gesucht wird in Zehnern, bis 240 Minuten', () {
      // Drei Geschichten in einer Reihe, das Dreieck wird mit dem Abstand
      // länger. Zu jeder Weite gehört genau eine erste Zeit.
      List<Fact> line(double step) => <Fact>[
        for (int i = 1; i <= 3; i++) factAt(i, north: step * i),
      ];
      final Set<int> enough = <int>{};
      for (double step = 150; step <= 1300; step += 50) {
        final TourProposal proposal = propose(30, from: line(step));
        if (proposal is! TooFewStories) {
          continue;
        }
        final int? from = proposal.enoughFromMinutes;
        if (from == null) {
          continue;
        }
        enough.add(from);
        expect(from % 10, 0);
        expect(propose(from, from: line(step)), isA<TourPlanned>());
        expect(propose(from - 10, from: line(step)), isA<TooFewStories>());
      }
      // Auch Zeiten, die der alte Planer übersprang.
      expect(enough, containsAll(<int>[40, 50, 70, 80]));
      expect(propose(240, from: line(5000)), const TooFewStories(found: 0));
    });

    test('P7: ein krummer Wunsch springt auf den nächsten Zehner', () {
      const TourStart start = TourStart(
        latitude: 48.1224,
        longitude: 11.5615,
        kind: TourStartKind.mapPoint,
      );
      expect(
        propose(31, start: start),
        const TooFewStories(found: 2, enoughFromMinutes: 40),
      );
    });

    test('P7: beim Ziehen am Regler sucht niemand die längere Zeit', () {
      const TourStart start = TourStart(
        latitude: 48.1224,
        longitude: 11.5615,
        kind: TourStartKind.mapPoint,
      );
      expect(
        planTour(
          const TourWish(start: start, minutes: 30),
          facts,
          triesLonger: false,
        ),
        const TooFewStories(found: 2),
      );
    });

    test('P8: zwei Fakten reichen in keiner Zeit', () {
      expect(
        propose(60, from: <Fact>[factAt(1, north: 200), factAt(2, east: 200)]),
        const TooFewStories(found: 2),
      );
    });

    test('P9: keine Fakten und Fakten ohne Ort', () {
      expect(propose(60, from: <Fact>[]), const TooFewStories(found: 0));
      final Fact lost = Fact(id: const FactId(1), content: facts.first.content);
      expect(
        propose(60, from: <Fact>[lost, lost, lost]),
        const TooFewStories(found: 0),
      );
    });
  });

  group('Themen', () {
    /// Acht Orte im Kreis, die ersten [matching] davon sind Mythen.
    List<Fact> circle(int matching, {String second = 'myth'}) => <Fact>[
      for (int i = 0; i < 8; i++)
        factAt(
          i + 1,
          north: 260 * math.sin(i * math.pi / 4),
          east: 260 * math.cos(i * math.pi / 4),
          categoryId: i >= matching
              ? 'arch'
              : i.isEven
              ? 'myth'
              : second,
        ),
    ];

    test('P1: die Referenz mit Thema', () {
      final TourPlan plan = planned(90, topics: <FactTopic>{FactTopic.myth});
      expect(ids(plan), <int>[236, 269, 140, 173, 230, 107]);
      expect(plan.totalMinutes, closeTo(82.33, 0.1));
      expect(plan.matchingStops, 6);
    });

    test('P10: fünf passende füllen die Route allein, vier nicht', () {
      const Set<FactTopic> myth = <FactTopic>{FactTopic.myth};
      final TourPlan mixed = planned(120, topics: myth, from: circle(4));
      expect(mixed.stops.length, greaterThan(4));
      expect(mixed.matchingStops, 4);

      final TourPlan pure = planned(120, topics: myth, from: circle(5));
      expect(pure.matchingStops, pure.stops.length);
    });

    test('P11: bei zwei Themen genügt eines', () {
      final TourPlan plan = planned(
        120,
        topics: <FactTopic>{FactTopic.myth, FactTopic.nature},
        from: circle(6, second: 'geo'),
      );
      expect(plan.matchingStops, plan.stops.length);
      expect(plan.stops.map((Fact stop) => stop.categoryId).toSet(), <String>{
        'myth',
        'geo',
      });
    });

    test('ohne Themenwahl gibt es nichts zu zählen', () {
      expect(planned(90).matchingStops, isNull);
    });
  });

  group('Highlights (P133, Abschnitt 5)', () {
    // Jede zehnte Nummer ist ein Highlight.
    final Set<FactId> tenth = <FactId>{
      for (int id = 10; id <= 300; id += 10) FactId(id),
    };
    bool isHighlight(Fact fact) => tenth.contains(fact.id);

    /// Was herauskommt, wenn es nur Highlights gäbe.
    List<int> onlyHighlights(int minutes) =>
        ids(planned(minutes, from: facts.where(isHighlight)));

    test('P19: füllen sie die Zeit, kommt nichts anderes dazu', () {
      final TourPlan plan = planned(120, highlights: tenth);
      expect(plan.stops.where(isHighlight), hasLength(plan.stops.length));
      expect(plan.fallsShort, isFalse);
      expect(ids(plan), onlyHighlights(120));
    });

    test('P20: füllen sie weniger, kommen andere dazu, und alle bleiben', () {
      int filled = 0;
      for (int minutes = 40; minutes <= 240; minutes += 10) {
        final TourPlan plan = planned(minutes, highlights: tenth);
        expect(plan.totalMinutes, lessThanOrEqualTo(minutes));
        expect(plan.stops.toSet(), hasLength(plan.stops.length));
        final TourProposal first = propose(
          minutes,
          from: facts.where(isHighlight),
        );
        if (first is! TourPlanned || first.plan.fallsShort) {
          filled++;
          expect(
            plan.stops.where((Fact stop) => !isHighlight(stop)),
            isNotEmpty,
            reason: '$minutes Minuten',
          );
          // Nur bei 40 Minuten bleibt Zeit übrig, und das auch ohne die Wahl.
          expect(
            plan.fallsShort,
            planned(minutes).fallsShort,
            reason: '$minutes Minuten',
          );
        }
        if (first is TourPlanned) {
          expect(ids(plan), containsAll(ids(first.plan)));
        }
      }
      // Sonst bewiese der Lauf nichts.
      expect(filled, greaterThan(2));
    });

    test('P20: ein einziges Highlight bleibt drin, der Rest füllt auf', () {
      final TourPlan plan = planned(
        90,
        highlights: <FactId>{const FactId(5)},
        from: <Fact>[
          for (int i = 0; i < 8; i++)
            factAt(
              i + 1,
              north: 260 * math.sin(i * math.pi / 4),
              east: 260 * math.cos(i * math.pi / 4),
              quality: i == 4 ? 0 : 3,
            ),
        ],
      );
      expect(ids(plan), contains(5));
      expect(plan.stops.length, greaterThan(3));
      expect(plan.matchingStops, 1);
    });

    test('zwei Highlights stehen beide drin, sechzig füllen den Rundgang '
        'allein', () {
      // Neun mal neun Geschichten im Abstand von 200 m, eine davon am Start.
      final List<Fact> grid = <Fact>[
        for (int i = 0; i < 81; i++)
          factAt(i + 1, north: 200.0 * (i ~/ 9 - 4), east: 200.0 * (i % 9 - 4)),
      ];
      final TourPlan few = planned(
        90,
        highlights: <FactId>{const FactId(32), const FactId(50)},
        from: grid,
      );
      expect(ids(few), containsAll(<int>[32, 50]));
      expect(few.matchingStops, 2);
      expect(few.stops.length, greaterThan(tourMinStops));

      final TourPlan many = planned(
        240,
        highlights: <FactId>{for (int id = 11; id <= 70; id++) FactId(id)},
        from: grid,
      );
      expect(many.matchingStops, many.stops.length);
      expect(many.stops.length, lessThanOrEqualTo(tourMaxStops));
      expect(many.totalMinutes, lessThanOrEqualTo(240));
    });

    test('P21: Highlights und Natur passen beide und zählen beide', () {
      final List<Fact> mixed = <Fact>[
        for (int i = 0; i < 9; i++)
          factAt(
            i + 1,
            north: 500 * math.sin(i * math.pi / 4.5),
            east: 500 * math.cos(i * math.pi / 4.5),
            categoryId: i % 3 == 0 ? 'geo' : 'hist',
          ),
      ];
      // 1, 4 und 7 sind Natur, 2, 5 und 8 Highlights, 3, 6 und 9 nichts.
      final TourPlan plan = planned(
        240,
        topics: const <FactTopic>{FactTopic.nature},
        highlights: <FactId>{const FactId(2), const FactId(5), const FactId(8)},
        from: mixed,
      );
      expect(ids(plan), containsAll(<int>[1, 2, 4, 5, 7, 8]));
      expect(plan.matchingStops, 6);
    });

    test('eine Änderung vergisst die gewünschten Highlights nicht', () {
      final TourPlan plan = planned(120, highlights: tenth);
      final TourPlan next = withoutTourStop(plan, plan.stops.first.id);
      expect(next.highlights, tenth);
      expect(next.matchingStops, next.stops.length);
    });
  });

  test('P12: „mehr geben die Geschichten nicht her“ unter 85 Prozent', () {
    TourPlan of(int minutes) =>
        TourPlan(start: center, minutes: minutes, stops: planned(90).stops);
    // 78,10 Minuten: 85 Prozent von 91 sind 77,35, von 92 sind es 78,20.
    expect(of(91).fallsShort, isFalse);
    expect(of(92).fallsShort, isTrue);
  });

  group('Stopps ändern', () {
    test('P13: ein entfernter Stopp fehlt, die übrigen bleiben', () {
      final TourPlan before = planned(90);
      final TourPlan removed = withoutTourStop(before, const FactId(107));
      expect(ids(removed), <int>[106, 84, 174, 256, 198, 40]);
      expect(removed.totalMinutes, closeTo(71.58, 0.1));
      expect(removed.removed, <FactId>{const FactId(107)});
      expect(before.stops, hasLength(7));
    });

    test('P16: drei Stopps bleiben, sonst ist es kein Rundgang mehr', () {
      TourPlan plan = planned(90);
      for (int left = plan.stops.length - 1; left >= 3; left--) {
        plan = withoutTourStop(plan, plan.stops.first.id);
        expect(plan.stops, hasLength(left));
      }
      for (final Fact stop in plan.stops) {
        expect(withoutTourStop(plan, stop.id), same(plan));
      }
    });

    test('ein fremder Stopp ändert nichts', () {
      final TourPlan plan = planned(90);
      expect(withoutTourStop(plan, const FactId(1)), same(plan));
    });
  });

  test('P17: wer in den Topf darf', () {
    final Fact plain = factAt(1);
    final List<Fact> all = <Fact>[
      plain,
      factAt(2),
      factAt(3).copyWith(isArchived: true),
      Fact(id: const FactId(4), content: plain.content, isApproved: true),
      factAt(5).copyWith(isMine: true, mineFor: 'a', isApproved: false),
      factAt(6).copyWith(isMine: true, mineFor: 'a'),
    ];
    expect(
      <int>[
        for (final Fact fact in tourCandidates(
          all,
          collected: <FactId>{const FactId(2)},
        ))
          fact.id.value,
      ],
      <int>[1, 6],
    );
  });

  group('E-795: mehr Zeit nimmt keinen Rundgang weg', () {
    test('vier Geschichten in 400 m reichen auch für vier Stunden', () {
      final List<Fact> close = <Fact>[
        for (int n = 1; n <= 4; n++) factAt(n, north: 100.0 * n),
      ];
      for (int minutes = 40; minutes <= 240; minutes += 10) {
        expect(
          planned(minutes, from: close).stops,
          hasLength(4),
          reason: '$minutes Minuten',
        );
      }
    });

    test('in keiner von hundert dünnen Gegenden', () {
      int poor = 0;
      for (int seed = 1; seed <= 100; seed++) {
        final List<Fact> pool = referenceFacts(
          3 + seed % 12,
          200.0 + 70 * (seed % 25),
          seed: seed,
        );
        for (final Set<FactTopic> topics in <Set<FactTopic>>[
          const <FactTopic>{},
          const <FactTopic>{FactTopic.history},
        ]) {
          bool hadOne = false;
          for (int minutes = 40; minutes <= 240; minutes += 10) {
            final TourProposal answer = propose(
              minutes,
              start: center,
              topics: topics,
              from: pool,
            );
            if (hadOne) {
              expect(
                answer,
                isA<TourPlanned>(),
                reason: 'Gegend $seed, $minutes Minuten, $topics',
              );
            }
            if (answer case TourPlanned(:final TourPlan plan)) {
              hadOne = true;
              expect(plan.totalMinutes, lessThanOrEqualTo(minutes));
            } else if (answer case TooFewStories(
              :final int enoughFromMinutes?,
            )) {
              expect(
                propose(
                  enoughFromMinutes,
                  start: center,
                  topics: topics,
                  from: pool,
                ),
                isA<TourPlanned>(),
              );
            } else {
              poor++;
            }
          }
        }
      }
      // Sonst wäre keine der Gegenden dünn gewesen.
      expect(poor, greaterThan(0));
    });

    test('dafür kommen keine fremden Themen dazu', () {
      final List<Fact> pool = <Fact>[
        for (int n = 1; n <= 6; n++)
          factAt(n, north: 90.0 * n, categoryId: 'geo'),
        for (int n = 1; n <= 6; n++)
          factAt(10 + n, east: 90.0 * n, categoryId: 'hist'),
      ];
      final TourPlan plan = planned(
        240,
        topics: const <FactTopic>{FactTopic.nature},
        from: pool,
      );
      expect(plan.stops, hasLength(6));
      expect(plan.matchingStops, 6);
    });
  });

  test('5.000 Fakten: dieselbe Route, ohne spürbare Wartezeit', () {
    final List<Fact> many = referenceFacts(5000, 3000, seed: 11);
    final Stopwatch watch = Stopwatch()..start();
    final TourPlan plan = planned(240, from: many);
    watch.stop();
    // Gemessen am 23.12.2026, siehe nv1-rundgang.md. Die Grenze ist weit,
    // damit ein langsamer Rechner den Test nicht umwirft.
    printOnFailure('5.000 Fakten: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    expect(plan.totalMinutes, lessThanOrEqualTo(240));
    expect(ids(planned(240, from: many.reversed)), ids(plan));
  });
}
