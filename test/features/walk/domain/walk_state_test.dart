import 'dart:convert';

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

    test('nach der Meldung ist es die nächste noch offene', () {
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
        located(straight(from: 0, to: 100), <WalkStory>[story(1, 150)]),
      );
      expect(state.targetId, isNull);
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
      final (WalkState walked, _) = play(begun(), walking(to: 200));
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
      expect(
        WalkState.tryFromPayload(<String, Object?>{...good, 'version': 2}),
        isNull,
      );
    });
  });
}
