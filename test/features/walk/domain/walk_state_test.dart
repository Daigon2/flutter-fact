import 'dart:convert';
import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_day.dart';
import 'package:fact_app/features/walk/domain/walk_event.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Der Spaziergang als Ganzes: Meldungen, Ruhe, Ziel, Ende und Speichern
/// (P147).
void main() {
  /// Sieben Geschichten an einer Straße, alle 100 Meter eine, ab 150 Metern.
  final List<WalkStory> street = <WalkStory>[
    for (int id = 1; id <= 7; id++) story(id, 50 + 100.0 * id),
  ];

  WalkState begun([DateTime? at]) => WalkState.fresh(
    at ?? walkStartedAt,
    munich,
  ).after(WalkStarted(at ?? walkStartedAt), munich).state;

  /// Alle Ereignisse nacheinander, dazu die Meldungen unterwegs.
  (WalkState, List<WalkNotice>) play(
    WalkState state,
    Iterable<WalkEvent> events,
  ) {
    final List<WalkNotice> notices = <WalkNotice>[];
    for (final WalkEvent event in events) {
      final WalkStep step = state.after(event, munich);
      state = step.state;
      if (step.notice case final WalkNotice notice) {
        notices.add(notice);
      }
    }
    return (state, notices);
  }

  List<WalkEvent> located(
    Iterable<WalkFix> fixes, [
    List<WalkStory>? stories,
  ]) => <WalkEvent>[
    for (final WalkFix fix in fixes) WalkLocated(fix, stories ?? street),
  ];

  /// Die Straße entlang bis [seconds].
  List<WalkEvent> walking({num from = 0, required num to}) =>
      located(straight(from: from, to: to, startEast: from * 1.25));

  List<int> firsts(List<WalkNotice> notices) => <int>[
    for (final WalkNotice notice in notices) notice.storyIds.first,
  ];

  group('Unterwegs', () {
    test('an jeder Geschichte eine Meldung, sie steht danach in der Liste', () {
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        walking(to: 200),
      );
      expect(firsts(notices), <int>[1, 2]);
      expect(notices.every((WalkNotice notice) => notice.vibrates), isTrue);
      expect(
        <int>[
          for (final WalkDayEntry entry in state.day.entries) entry.storyId,
        ],
        <int>[1, 2],
      );
    });

    test('mehrere an einer Stelle sind eine Meldung und mehrere Einträge', () {
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        located(straight(from: 0, to: 300), <WalkStory>[
          story(1, 150),
          story(2, 165),
          story(3, 175, north: 10),
        ]),
      );
      expect(notices.single.storyIds, <int>[1, 2, 3]);
      expect(state.day.entries.length, 3);
    });

    test('vor dem Start und nach dem Ende meldet sich nichts', () {
      final (WalkState before, List<WalkNotice> none) = play(
        WalkState.fresh(walkStartedAt, munich),
        walking(to: 200),
      );
      expect(before.isRunning, isFalse);
      expect(none, isEmpty);
      final (_, List<WalkNotice> after) = play(begun(), <WalkEvent>[
        WalkStopped(sec(0)),
        ...walking(to: 200),
      ]);
      expect(after, isEmpty);
    });

    test('ein zweiter Start mittendrin ändert nichts', () {
      final (WalkState state, _) = play(begun(), walking(to: 200));
      final WalkState again = state.after(WalkStarted(sec(201)), munich).state;
      expect(again.toPayload(), state.toPayload());
    });

    test('ein neuer Start nach Stunden setzt den vergessenen nicht fort', () {
      // Das System hat FACT beendet, der alte lief im Speicher noch.
      final (WalkState old, _) = play(begun(), walking(to: 60));
      final (WalkState state, _) = play(old, <WalkEvent>[
        WalkStarted(sec(5 * 3600)),
        ...located(<WalkFix>[fix(5 * 3600 + 5, 0)]),
      ]);
      expect(state.isRunning, isTrue);
      expect(state.endedBy, isNull);
    });

    test('ein Ort ohne brauchbare Zahlen zählt nicht und bricht nichts', () {
      WalkFix broken(num seconds, double latitude) => WalkFix(
        position: WalkPosition(latitude: latitude, longitude: 11),
        errorInMeters: 10,
        measuredAt: sec(seconds),
      );
      WalkStory lost(int id, {double latitude = 48, double extent = 0}) =>
          WalkStory(
            id: id,
            position: WalkPosition(latitude: latitude, longitude: 11.575),
            extentInMeters: extent,
          );
      final List<WalkStory> stories = <WalkStory>[
        lost(90, latitude: double.nan),
        lost(91, latitude: double.infinity),
        lost(92, latitude: 1e300),
        lost(93, extent: double.nan),
        lost(94, extent: double.infinity),
        ...street,
      ];
      WalkState state = begun();
      final List<int> seen = <int>[];
      for (final WalkFix good in straight(from: 0, to: 200)) {
        final num second = good.measuredAt.difference(walkStartedAt).inSeconds;
        for (final WalkFix fix in <WalkFix>[
          broken(second - 1, double.nan),
          broken(second - 1, double.infinity),
          broken(second - 1, 1e300),
          good,
        ]) {
          final WalkStep step = state.after(WalkLocated(fix, stories), munich);
          state = step.state;
          seen.addAll(step.notice?.storyIds ?? const <int>[]);
          expect(() => jsonEncode(state.toPayload()), returnsNormally);
        }
      }
      expect(seen, <int>[1, 2]);
    });

    test('gelesen und nicht eingesammelt bleibt offen und meldet sich', () {
      // Die 1 wurde vorher gelesen, die 2 unterwegs kurz vor ihrer Stelle.
      final (
        WalkState state,
        List<WalkNotice> notices,
      ) = play(begun(), <WalkEvent>[
        WalkStoryRead(sec(0), 1),
        ...walking(to: 100),
        WalkStoryRead(sec(101), 2),
        ...walking(from: 105, to: 200),
      ]);
      expect(firsts(notices), <int>[1, 2]);
      expect(notices.every((WalkNotice notice) => notice.vibrates), isTrue);
      expect(
        <int>[
          for (final WalkDayEntry entry in state.day.entries) entry.storyId,
        ],
        <int>[1, 2],
      );
      // Beide sind am Abend noch einzusammeln.
      expect(
        state.day.entries.every((WalkDayEntry entry) => !entry.isCollected),
        isTrue,
      );
    });

    test('eingesammelt fällt heraus und meldet sich nicht', () {
      // Die 1 ist eingesammelt, bevor jemand an ihr vorbeikommt. In der Liste
      // der offenen steht sie danach nicht mehr.
      final List<WalkStory> rest = street.skip(1).toList();
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        <WalkEvent>[
          ...located(<WalkFix>[fix(0, 0)]),
          WalkStoryCollected(sec(1), 1),
          ...located(straight(from: 5, to: 200, startEast: 6.25), rest),
        ],
      );
      expect(firsts(notices), <int>[2]);
      expect(
        <int>[
          for (final WalkDayEntry entry in state.day.entries) entry.storyId,
        ],
        <int>[2],
      );
    });

    test('auf dem nächsten Spaziergang meldet sich dieselbe nicht wieder', () {
      final (WalkState state, _) = play(begun(), <WalkEvent>[
        ...walking(to: 200),
        WalkStopped(sec(200)),
        WalkStarted(sec(600)),
      ]);
      final (_, List<WalkNotice> notices) = play(
        state,
        located(straight(from: 600, to: 800)),
      );
      expect(notices, isEmpty);
    });
  });

  group('Das Ziel', () {
    test('ist von Anfang an da und meldet selbst nichts', () {
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        located(<WalkFix>[fix(0, 0)]),
      );
      expect(state.targetId, 1);
      expect(notices, isEmpty);
    });

    test('nach der Ankunft ist es die nächste noch offene', () {
      final (WalkState state, _) = play(begun(), walking(to: 200));
      expect(state.targetId, 3);
    });

    test('überspringt, was zu einer gemeldeten Stelle gehört', () {
      // Die 2 kam erst dazu, als sich die Stelle schon gemeldet hatte.
      final List<WalkStory> later = <WalkStory>[story(2, 160), story(3, 900)];
      final (WalkState state, _) = play(begun(), <WalkEvent>[
        ...located(straight(from: 0, to: 100), <WalkStory>[story(1, 150)]),
        ...located(straight(from: 105, to: 110, startEast: 131), later),
      ]);
      expect(state.targetId, 3);
    });

    test('gibt es nichts mehr, gibt es auch kein Ziel', () {
      final (WalkState state, _) = play(
        begun(),
        located(straight(from: 0, to: 110), <WalkStory>[story(1, 150)]),
      );
      expect(state.targetId, isNull);
    });

    test('eingesammelt ist es keins mehr, auch ohne Meldung', () {
      final (WalkState state, _) = play(begun(), located(<WalkFix>[fix(0, 0)]));
      expect(state.targetId, 1);
      expect(
        state.after(WalkStoryCollected(sec(1), 1), munich).state.targetId,
        isNull,
      );
      expect(
        state.after(WalkStoryCollected(sec(1), 2), munich).state.targetId,
        1,
      );
    });

    test('gelesen bleibt es das Ziel: erledigt ist erst, was eingesammelt '
        'ist', () {
      // Lesen geht überall, auch zu Hause. Wer viel liest, soll draußen
      // trotzdem hingeführt werden.
      final (WalkState state, _) = play(begun(), located(<WalkFix>[fix(0, 0)]));
      expect(state.targetId, 1);
      for (final int read in <int>[1, 2]) {
        final WalkState after = state
            .after(WalkStoryRead(sec(1), read), munich)
            .state;
        expect(after.targetId, 1);
        // Auch nach der nächsten Ortung, mit der gelesenen weiter in der Liste.
        expect(
          after.after(WalkLocated(fix(5, 6), street), munich).state.targetId,
          1,
        );
      }
    });

    test('ein Wechsel meldet nichts', () {
      // Er steht zwischen beiden und geht dann zurück zur 1.
      final List<WalkStory> two = <WalkStory>[
        story(1, -200, north: 100),
        story(2, 190, north: 100),
      ];
      final (WalkState before, _) = play(
        begun(),
        located(<WalkFix>[fix(0, 0)], two),
      );
      expect(before.targetId, 2);
      final (WalkState state, List<WalkNotice> notices) = play(
        before,
        located(straight(from: 5, to: 125, speed: -1.25), two),
      );
      expect(state.targetId, 1);
      expect(notices, isEmpty);
    });

    test('ohne Spaziergang gibt es keins', () {
      final (WalkState state, _) = play(begun(), <WalkEvent>[
        ...walking(to: 50),
        WalkStopped(sec(51)),
      ]);
      expect(state.targetId, isNull);
    });
  });

  group('Nach einer Meldung bleibt ihr Ort das Ziel', () {
    // Die Meldung zu einer Geschichte bei 150 Metern kommt nach 80 Sekunden,
    // 50 Meter vorher.
    const int notified = 80;

    /// Bis zur Meldung, danach [then].
    WalkState told(
      List<WalkStory> stories, [
      Iterable<WalkFix> then = const <WalkFix>[],
    ]) => play(begun(), <WalkEvent>[
      ...located(straight(from: 0, to: notified), stories),
      ...located(then, stories),
    ]).$1;

    /// Wer nach der Meldung bis [seconds] Sekunden an der Stelle bleibt.
    List<WalkFix> staying(int seconds) => <WalkFix>[
      for (int t = 5; t <= seconds; t += 5) fix(notified + t, 100),
    ];

    test('bis er da ist, auch wenn eine andere näher liegt', () {
      final List<WalkStory> two = <WalkStory>[
        story(1, 150),
        story(2, 60, north: 45),
      ];
      expect(told(two).targetId, 1);
      expect(
        told(two, straight(from: 85, to: 105, startEast: 106.25)).targetId,
        1,
      );
      // Nach 110 Sekunden sind es noch 12 Meter.
      expect(
        told(two, straight(from: 85, to: 110, startEast: 106.25)).targetId,
        2,
      );
    });

    test('mindestens eine halbe Minute, auch wer schon davorsteht', () {
      final List<WalkStory> two = <WalkStory>[story(1, 105), story(2, 900)];
      expect(told(two, staying(25)).targetId, 1);
      expect(told(two, staying(30)).targetId, 2);
    });

    test('nicht länger, wenn er schon da war und daneben stehen bleibt', () {
      // Nach 15 Sekunden ist er 15 Meter davor, nach 30 steht er 22 dahinter.
      final List<WalkStory> two = <WalkStory>[story(1, 115), story(2, 900)];
      final List<WalkFix> on = <WalkFix>[
        for (int t = 5; t <= 30; t += 5)
          fix(notified + t, math.min(100 + t * 1.25, 137)),
        for (int t = 35; t <= 90; t += 5) fix(notified + t, 137),
      ];
      expect(told(two, on.take(5)).targetId, 1);
      expect(told(two, on.take(6)).targetId, 2);
      // Auch gespeichert, und auch wenn danach keine Ortung mehr kommt.
      final WalkState loaded = WalkState.tryFromPayload(
        jsonDecode(jsonEncode(told(two, on.take(5)).toPayload())),
      )!;
      expect(
        loaded.after(WalkTimePassed(sec(notified + 30)), munich).state.targetId,
        2,
      );
    });

    test('bis er 25 Meter vorbei ist', () {
      // Der Weg führt 28 Meter daran vorbei, „da“ ist er nie.
      final List<WalkStory> two = <WalkStory>[
        story(1, 150, north: 28),
        story(2, 900),
      ];
      final List<WalkFix> on = straight(from: 85, to: 300, startEast: 106.25);
      WalkState at(int second) => told(
        two,
        on.where((WalkFix fix) => !fix.measuredAt.isAfter(sec(second))),
      );
      expect(at(150).targetId, 1);
      expect(at(160).targetId, 2);
    });

    test('bis er 25 Meter weg ist, wenn er umkehrt', () {
      final List<WalkStory> two = <WalkStory>[story(1, 150), story(2, 900)];
      final List<WalkFix> back = straight(
        from: 85,
        to: 145,
        startEast: 93.75,
        speed: -1.25,
      );
      expect(told(two, back.take(3)).targetId, 1);
      expect(told(two, back).targetId, 2);
    });

    test('höchstens drei Minuten, wenn er stehen bleibt', () {
      final List<WalkStory> two = <WalkStory>[story(1, 150), story(2, 900)];
      expect(told(two, staying(175)).targetId, 1);
      expect(told(two, staying(180)).targetId, 2);
    });

    test('das Ende kommt auch, wenn die Ortung schläft oder nichts taugt', () {
      final WalkState state = told(<WalkStory>[story(1, 150), story(2, 900)]);
      int? after(WalkEvent event) => state.after(event, munich).state.targetId;
      expect(after(WalkTimePassed(sec(notified + 179))), 1);
      expect(after(WalkTimePassed(sec(notified + 180))), 2);
      expect(
        after(WalkLocated(fix(notified + 180, 100, error: 90), <WalkStory>[])),
        2,
      );
    });

    test('kommt vorher die nächste Meldung, gilt die neue', () {
      final List<WalkStory> two = <WalkStory>[story(1, 150), story(2, 195)];
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        located(straight(from: 0, to: 85), two),
      );
      expect(firsts(notices), <int>[1]);
      expect(state.targetId, 1);
      final (WalkState next, List<WalkNotice> second) = play(
        state,
        located(straight(from: 90, to: 115, startEast: 112.5), two),
      );
      expect(firsts(second), <int>[2]);
      expect(next.targetId, 2);
    });

    test('auch nach einer stillen Meldung', () {
      final (WalkState state, List<WalkNotice> notices) = play(
        begun().after(WalkQuietRequested(sec(0)), munich).state,
        located(straight(from: 0, to: notified), <WalkStory>[
          story(1, 150),
          story(2, 60, north: 45),
        ]),
      );
      expect(notices.single.vibrates, isFalse);
      expect(state.targetId, 1);
    });

    test('Lesen ändert daran nichts, Einsammeln beendet es', () {
      final WalkState state = told(<WalkStory>[story(1, 150), story(2, 900)]);
      expect(state.after(WalkStoryRead(sec(81), 1), munich).state.targetId, 1);
      expect(
        state.after(WalkStoryCollected(sec(81), 2), munich).state.targetId,
        1,
      );
      expect(
        state.after(WalkStoryCollected(sec(81), 1), munich).state.targetId,
        2,
      );
    });

    test('ein Neustart mitten in der Annäherung ändert es nicht', () {
      // Einmal kommt er an, einmal geht er daran vorbei. Neu gestartet wird
      // vor dem Ort und dahinter.
      for (final WalkStory first in <WalkStory>[
        story(1, 150),
        story(1, 150, north: 28),
        story(1, 180, extent: 30),
      ]) {
        final List<WalkStory> two = <WalkStory>[first, story(2, 900)];
        List<int?> targets({int? restartAt}) {
          WalkState state = begun();
          return <int?>[
            for (final WalkFix fix in straight(from: 0, to: 200))
              () {
                state = state.after(WalkLocated(fix, two), munich).state;
                if (fix.measuredAt == sec(restartAt ?? -1)) {
                  state = WalkState.tryFromPayload(
                    jsonDecode(jsonEncode(state.toPayload())),
                  )!;
                }
                return state.targetId;
              }(),
          ];
        }

        final List<int?> whole = targets();
        expect(whole.last, 2);
        expect(targets(restartAt: 80), whole);
        expect(targets(restartAt: 130), whole);
      }
    });
  });

  group('Ruhe', () {
    List<bool> vibrations(List<WalkNotice> notices) => <bool>[
      for (final WalkNotice notice in notices) notice.vibrates,
    ];

    test('nach fünf ohne Reaktion vibriert es nicht mehr, sammelt aber', () {
      final (WalkState state, List<WalkNotice> notices) = play(
        begun(),
        walking(to: 620),
      );
      expect(vibrations(notices), <bool>[
        true,
        true,
        true,
        true,
        true,
        false,
        false,
      ]);
      expect(state.vibrates, isFalse);
      expect(state.day.entries.length, 7);
      expect(state.day.entries.last.hasVibrated, isFalse);
    });

    test('FACT öffnen oder eine Meldung antippen setzt auf null', () {
      for (final WalkEvent reaction in <WalkEvent>[
        WalkAppOpened(sec(331)),
        WalkStoryRead(sec(331), 3),
      ]) {
        final (WalkState state, List<WalkNotice> notices) = play(
          begun(),
          <WalkEvent>[
            ...walking(to: 330),
            reaction,
            ...walking(from: 335, to: 620),
          ],
        );
        expect(vibrations(notices), List<bool>.filled(7, true));
        expect(state.vibrates, isTrue);
      }
    });

    test('auch danach noch: einmal öffnen, und es vibriert wieder', () {
      final (WalkState quiet, _) = play(begun(), walking(to: 530));
      expect(quiet.vibrates, isFalse);
      expect(
        quiet.after(WalkAppOpened(sec(531)), munich).state.vibrates,
        isTrue,
      );
    });

    test('Einsammeln allein ist keine Reaktion', () {
      // Es kann von einem anderen Gerät kommen.
      final (WalkState state, _) = play(begun(), <WalkEvent>[
        ...walking(to: 330),
        WalkStoryCollected(sec(331), 1),
        ...walking(from: 335, to: 530),
      ]);
      expect(state.vibrates, isFalse);
      expect(state.day.entries.first.isCollected, isTrue);
    });

    test('„Ruhe für heute“ bleibt auch beim Öffnen, bis man sie aufhebt', () {
      final (
        WalkState state,
        List<WalkNotice> notices,
      ) = play(begun(), <WalkEvent>[
        WalkQuietRequested(sec(0)),
        ...walking(to: 200),
        WalkAppOpened(sec(201)),
        WalkStoryRead(sec(201), 1),
      ]);
      expect(vibrations(notices), <bool>[false, false]);
      expect(state.vibrates, isFalse);
      expect(
        state.after(WalkVibrationRequested(sec(202)), munich).state.vibrates,
        isTrue,
      );
    });

    test('„Wieder vibrieren“ hebt auch die Ruhe nach fünf auf', () {
      final (WalkState quiet, _) = play(begun(), walking(to: 530));
      expect(
        quiet.after(WalkVibrationRequested(sec(531)), munich).state.vibrates,
        isTrue,
      );
    });

    test('die Ruhe nach fünf endet mit dem Spaziergang, „für heute“ nicht', () {
      final (WalkState next, _) = play(begun(), <WalkEvent>[
        ...walking(to: 530),
        WalkStopped(sec(531)),
        WalkStarted(sec(600)),
      ]);
      expect(next.vibrates, isTrue);
      final (WalkState quiet, _) = play(begun(), <WalkEvent>[
        WalkQuietRequested(sec(0)),
        WalkStopped(sec(1)),
        WalkStarted(sec(2)),
      ]);
      expect(quiet.vibrates, isFalse);
    });

    test('morgen gilt „Ruhe für heute“ nicht mehr', () {
      final (WalkState state, _) = play(begun(), <WalkEvent>[
        WalkQuietRequested(sec(0)),
        WalkStopped(sec(1)),
        WalkStarted(DateTime.utc(2026, 12, 26, 9)),
      ]);
      expect(state.vibrates, isTrue);
    });
  });

  group('Ende', () {
    const Duration moment = Duration(seconds: 1);

    test('mit dem Knopf', () {
      final WalkState state = begun().after(WalkStopped(sec(5)), munich).state;
      expect(state.isRunning, isFalse);
      expect(state.endedBy, WalkEnd.button);
    });

    test('um Mitternacht in der Stadt, dann beginnt eine neue Liste', () {
      final DateTime midnight = DateTime.utc(2026, 12, 25, 23);
      final DateTime late = midnight.subtract(const Duration(hours: 1));
      final (WalkState walked, _) = play(begun(), walking(to: 200));
      final WalkState before = walked
          .after(WalkStopped(sec(200)), munich)
          .state
          .after(WalkStarted(late), munich)
          .state
          .after(WalkTimePassed(midnight.subtract(moment)), munich)
          .state;
      expect(before.isRunning, isTrue);
      expect(before.day.entries, isNotEmpty);
      final WalkState after = before
          .after(WalkTimePassed(midnight), munich)
          .state;
      expect(after.endedBy, WalkEnd.midnight);
      expect(after.day.entries, isEmpty);
      expect(after.day.endsAt, DateTime.utc(2026, 12, 26, 23));
    });

    test('nach Mitternacht kommt keine Meldung mehr, auch nicht sofort', () {
      final DateTime start = DateTime.utc(2026, 12, 25, 22, 58, 20);
      final Duration shift = start.difference(walkStartedAt);
      final (
        WalkState state,
        List<WalkNotice> notices,
      ) = play(begun(start), <WalkEvent>[
        for (final WalkFix fix in straight(from: 0, to: 300))
          WalkLocated(
            WalkFix(
              position: fix.position,
              errorInMeters: fix.errorInMeters,
              measuredAt: fix.measuredAt.add(shift),
            ),
            street,
          ),
      ]);
      expect(firsts(notices), <int>[1]);
      expect(state.endedBy, WalkEnd.midnight);
    });

    test('nach drei Stunden Stillsitzen, nicht vorher', () {
      const Duration limit = Duration(hours: 3);
      final WalkState start = begun();
      WalkState at(Duration after) =>
          start.after(WalkTimePassed(walkStartedAt.add(after)), munich).state;
      expect(at(limit - moment).isRunning, isTrue);
      expect(at(limit).endedBy, WalkEnd.satStill);
    });

    test('gezählt ab dem letzten Vorankommen, mit und ohne Ortung', () {
      // Er geht 200 Sekunden und setzt sich dann.
      final (WalkState walked, _) = play(begun(), walking(to: 200));
      final WalkState almost = walked
          .after(WalkTimePassed(sec(3 * 3600)), munich)
          .state;
      expect(almost.isRunning, isTrue);
      expect(
        almost.after(WalkTimePassed(sec(3 * 3600 + 200)), munich).state.endedBy,
        WalkEnd.satStill,
      );
      final (WalkState sat, _) = play(
        walked,
        located(resting(from: 205, to: 3 * 3600 + 400, east: 250, wobble: 20)),
      );
      expect(sat.endedBy, WalkEnd.satStill);
    });

    test('langsam gehen ist kein Stillsitzen und meldet sich auch', () {
      // Mit Kleinkind oder Rollator, dreieinhalb Stunden lang.
      final List<WalkStory> many = <WalkStory>[
        for (int id = 1; id <= 80; id++) story(id, 100.0 * id),
      ];
      for (final (double speed, int stories) in <(double, int)>[
        (0.3, 0),
        (0.55, 69),
      ]) {
        final (WalkState state, List<WalkNotice> notices) = play(
          begun(),
          located(straight(from: 0, to: 3.5 * 3600, speed: speed), many),
        );
        expect(state.isRunning, isTrue, reason: '$speed');
        expect(notices.length, stories, reason: '$speed');
      }
    });

    test('eine lange Fahrt ist kein Stillsitzen', () {
      final (WalkState state, _) = play(
        begun(),
        located(straight(from: 0, to: 4 * 3600, speed: 20)),
      );
      expect(state.isRunning, isTrue);
    });

    test('unter 15 Prozent Akku, bei genau 15 noch nicht', () {
      final WalkState start = begun();
      expect(
        start.after(WalkBatteryReported(sec(1), 15), munich).state.isRunning,
        isTrue,
      );
      expect(
        start.after(WalkBatteryReported(sec(1), 14), munich).state.endedBy,
        WalkEnd.battery,
      );
    });

    test('ein Akkustand, den es nicht gibt, beendet nichts', () {
      for (final int percent in <int>[-1, 101]) {
        expect(
          begun()
              .after(WalkBatteryReported(sec(1), percent), munich)
              .state
              .isRunning,
          isTrue,
        );
      }
      expect(
        begun().after(WalkBatteryReported(sec(1), 0), munich).state.endedBy,
        WalkEnd.battery,
      );
    });

    test('der Grund bleibt stehen, bis jemand wieder losgeht', () {
      WalkState state = begun()
          .after(WalkBatteryReported(sec(1), 5), munich)
          .state
          .after(WalkStopped(sec(2)), munich)
          .state
          .after(WalkTimePassed(sec(9 * 3600)), munich)
          .state;
      expect(state.endedBy, WalkEnd.battery);
      state = state.after(WalkStarted(sec(9 * 3600)), munich).state;
      expect(state.endedBy, isNull);
      expect(state.isRunning, isTrue);
    });
  });

  group('Eine verstellte Uhr', () {
    test('ging sie lange vor, beginnt danach ein neuer Tag', () {
      for (final int days in <int>[1, 40]) {
        final DateTime wrong = walkStartedAt.add(Duration(days: days));
        final (WalkState state, _) = play(
          begun(wrong).after(WalkQuietRequested(wrong), munich).state,
          <WalkEvent>[WalkStarted(walkStartedAt), ...walking(to: 200)],
        );
        expect(state.day.endsAt, DateTime.utc(2026, 12, 25, 23));
        expect(state.vibrates, isTrue);
        expect(state.day.entries.length, 2);
        expect(
          state.day.isReminderDueAt(DateTime.utc(2026, 12, 25, 19)),
          isTrue,
        );
      }
    });

    test('ein paar Sekunden oder eine Stunde zurück kosten nichts', () {
      for (final int back in <int>[30, 3600]) {
        final (WalkState state, List<WalkNotice> notices) = play(
          begun().after(WalkQuietRequested(sec(0)), munich).state,
          <WalkEvent>[
            ...walking(to: 200),
            for (int t = 205; t <= 620; t += 5)
              WalkLocated(fix(t - back, t * 1.25), street),
          ],
        );
        expect(firsts(notices), <int>[1, 2, 3, 4, 5, 6, 7], reason: '$back');
        expect(state.day.entries.length, 7);
        expect(state.vibrates, isFalse);
      }
    });

    test('auch nicht, wenn es dadurch wieder vor Mitternacht ist', () {
      final DateTime start = DateTime.utc(2026, 12, 25, 23, 5);
      final Duration shift = start.difference(walkStartedAt);
      WalkLocated at(int second, {int back = 0}) => WalkLocated(
        WalkFix(
          position: spot(second * 1.25),
          errorInMeters: 10,
          measuredAt: sec(second - back).add(shift),
        ),
        street,
      );
      final (
        WalkState state,
        List<WalkNotice> notices,
      ) = play(begun(start), <WalkEvent>[
        for (int t = 0; t <= 200; t += 5) at(t),
        for (int t = 205; t <= 400; t += 5) at(t, back: 3600),
      ]);
      expect(state.isRunning, isTrue);
      expect(firsts(notices), <int>[1, 2, 3, 4, 5]);
      expect(state.day.entries.length, 5);
    });
  });

  test('was noch zu gestern gehört, ändert den neuen Tag nicht', () {
    // Getippt um 23:59:50, angekommen nach dem Tageswechsel.
    final DateTime midnight = DateTime.utc(2026, 12, 25, 23);
    final DateTime late = midnight.subtract(const Duration(seconds: 10));
    final WalkState today = begun(midnight);
    for (final WalkEvent event in <WalkEvent>[
      WalkQuietRequested(late),
      WalkEveningReminded(late),
    ]) {
      expect(today.after(event, munich).state.toPayload(), today.toPayload());
    }
    final WalkState quiet = today
        .after(WalkQuietRequested(midnight), munich)
        .state;
    expect(quiet.vibrates, isFalse);
    expect(
      quiet.after(WalkVibrationRequested(late), munich).state.vibrates,
      isFalse,
    );
  });

  test('die Erinnerung kommt einmal und auch nach dem Spaziergang', () {
    final DateTime evening = DateTime.utc(2026, 12, 25, 19);
    final (WalkState state, _) = play(begun(), <WalkEvent>[
      ...walking(to: 200),
      WalkStopped(sec(201)),
    ]);
    expect(state.day.isReminderDueAt(evening), isTrue);
    expect(
      state
          .after(WalkEveningReminded(evening), munich)
          .state
          .day
          .isReminderDueAt(evening),
      isFalse,
    );
  });

  group('Speichern und wieder laden', () {
    WalkState reloaded(WalkState state) =>
        WalkState.tryFromPayload(jsonDecode(jsonEncode(state.toPayload())))!;

    test('der Stand kommt so zurück, wie er war', () {
      final (WalkState walked, _) = play(begun(), walking(to: 200));
      final WalkState ended = walked.after(WalkStopped(sec(201)), munich).state;
      for (final WalkState state in <WalkState>[
        WalkState.fresh(walkStartedAt, munich),
        begun(),
        walked,
        ended,
      ]) {
        final WalkState loaded = reloaded(state);
        expect(loaded.toPayload(), state.toPayload());
        expect(loaded.isRunning, state.isRunning);
        expect(loaded.targetId, state.targetId);
        expect(loaded.endedBy, state.endedBy);
      }
    });

    test('danach kommt nichts doppelt, und die Zählung läuft weiter', () {
      final (WalkState before, _) = play(begun(), walking(to: 430));
      final (WalkState state, List<WalkNotice> notices) = play(
        reloaded(before),
        walking(from: 435, to: 620),
      );
      expect(firsts(notices), <int>[6, 7]);
      expect(notices.first.vibrates, isFalse);
      expect(state.day.entries.length, 7);
    });

    test('auch keine neue Geschichte an einer Stelle von vorhin', () {
      final List<WalkStory> first = <WalkStory>[story(1, 150)];
      final (WalkState before, _) = play(
        begun(),
        located(straight(from: 0, to: 85), first),
      );
      final (_, List<WalkNotice> notices) = play(
        reloaded(before),
        // Er kommt noch einmal von vorn die Straße entlang.
        located(straight(from: 300, to: 600, startEast: -100), <WalkStory>[
          ...first,
          story(2, 160),
          story(3, 250),
        ]),
      );
      expect(firsts(notices), <int>[3]);
    });

    test('der eigene Weg wird nicht gespeichert', () {
      final (WalkState state, _) = play(begun(), walking(to: 60));
      final String stored = jsonEncode(state.toPayload());
      expect(stored, isNot(contains('48.1')));
    });

    test('nach drei Stunden aus ist der Spaziergang vorbei', () {
      final (WalkState before, _) = play(begun(), walking(to: 200));
      final (WalkState state, _) = play(
        reloaded(before),
        located(<WalkFix>[fix(200 + 3 * 3600, 250)]),
      );
      expect(state.endedBy, WalkEnd.satStill);
    });

    test('Kaputtes ergibt nichts', () {
      final (WalkState walked, _) = play(begun(), walking(to: 160));
      final Map<String, Object?> good = walked.toPayload();
      final Map<String, Object?> walk = good['walk']! as Map<String, Object?>;
      expect(WalkState.tryFromPayload(good), isNotNull);
      expect(WalkState.tryFromPayload(null), isNull);
      for (final String key in good.keys) {
        expect(
          WalkState.tryFromPayload(<String, Object?>{...good, key: 'kaputt'}),
          isNull,
          reason: key,
        );
      }
      for (final String key in walk.keys) {
        expect(
          WalkState.tryFromPayload(<String, Object?>{
            ...good,
            'walk': <String, Object?>{...walk, key: 'kaputt'},
          }),
          isNull,
          reason: 'walk.$key',
        );
      }
      final Map<String, Object?> approach =
          walk['approach']! as Map<String, Object?>;
      for (final String key in approach.keys) {
        expect(
          WalkState.tryFromPayload(<String, Object?>{
            ...good,
            'walk': <String, Object?>{
              ...walk,
              'approach': <String, Object?>{...approach, key: 'kaputt'},
            },
          }),
          isNull,
          reason: 'approach.$key',
        );
      }
      // So liest `jsonDecode` eine zu große Zahl.
      final Object? endless = jsonDecode('1e999');
      for (final MapEntry<String, Object?> bad in <String, Object?>{
        'closest': endless,
        'extent': endless,
        'position': <Object?>[endless, 11],
      }.entries) {
        expect(
          WalkState.tryFromPayload(<String, Object?>{
            ...good,
            'walk': <String, Object?>{
              ...walk,
              'approach': <String, Object?>{...approach, bad.key: bad.value},
            },
          }),
          isNull,
          reason: bad.key,
        );
      }
      expect(
        WalkState.tryFromPayload(<String, Object?>{
          ...good,
          'walk': <String, Object?>{
            ...walk,
            'reported': <Object?>[
              <Object?>[48, endless],
            ],
          },
        }),
        isNull,
      );
      expect(
        WalkState.tryFromPayload(<String, Object?>{...good, 'version': 2}),
        isNull,
      );
    });
  });
}
