/// „Losspazieren“ als Ganzes: Ein Ereignis kommt herein, heraus kommen der neue
/// Stand und höchstens eine Meldung (P147, `docs/rebuild/p147-walk-notices.md`).
///
/// Reine Rechnung ohne Uhr, Ortung und Speicher. Das System kann FACT unterwegs
/// jederzeit beenden, deshalb steht alles Nötige in [WalkState.toPayload].
library;

import 'package:fact_app/features/walk/domain/walk_approach.dart';
import 'package:fact_app/features/walk/domain/walk_arrival.dart';
import 'package:fact_app/features/walk/domain/walk_city_clock.dart';
import 'package:fact_app/features/walk/domain/walk_day.dart';
import 'package:fact_app/features/walk/domain/walk_event.dart';
import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_target.dart';
import 'package:fact_app/features/walk/domain/walk_track.dart';

/// Nach so vielen Meldungen in Folge ohne Reaktion vibriert es nicht mehr
/// (J355). Die Zahl ist vertretbar und nicht bewiesen: Rechnen lässt sich nur,
/// dass zehn zu spät ist. Echte Menschen müssen sie prüfen.
const int walkNoticesUntilQuiet = 5;

/// Nach so langer Zeit am selben Fleck endet der Spaziergang. Sonst ginge ein
/// vergessener abends beim Einkaufen wieder los. Die Zahl ist geschätzt.
const Duration walkLongestRest = Duration(hours: 3);

/// Unter so viel Prozent Akku endet er: Der Rest gehört dem Heimweg.
const int walkLowestBatteryPercent = 15;

/// Warum ein Spaziergang zu Ende ist.
enum WalkEnd {
  /// Jemand hat ihn beendet.
  button('button'),

  /// Der Tag in der Stadt ist vorbei.
  midnight('midnight'),

  /// Drei Stunden am selben Fleck, siehe [walkSameSpotInMeters].
  satStill('sat_still'),

  /// Der Akku ist fast leer.
  battery('battery');

  const WalkEnd(this.code);

  /// So steht der Grund im Gerätespeicher. Umbenennen heißt neue Version.
  final String code;
}

/// Eine Meldung.
final class WalkNotice {
  /// Erzeugt die Meldung.
  const WalkNotice({required this.storyIds, required this.vibrates});

  /// Die Geschichten der Stelle. Vorn steht die, an der jemand zuerst
  /// vorbeikommt.
  final List<int> storyIds;

  /// Ob das Handy vibriert. Sonst landet sie nur in der Liste.
  final bool vibrates;
}

/// Was ein Ereignis ergibt.
typedef WalkStep = ({WalkState state, WalkNotice? notice});

/// Der Stand: der Tag und, wenn gerade einer läuft, der Spaziergang.
/// Unveränderlich.
final class WalkState {
  const WalkState._({required this.day, this._walk, this.endedBy});

  /// Ein neuer Tag, an dem noch niemand losgegangen ist.
  WalkState.fresh(DateTime at, WalkCityClock clock)
    : this._(day: WalkDay.startingAt(at, clock));

  /// Liest einen gespeicherten Stand, `null` bei jeder kaputten Form.
  static WalkState? tryFromPayload(Object? payload) {
    if (payload case <Object?, Object?>{
      'version': _version,
      'day': final Object? storedDay,
      'walk': final Object? storedWalk,
      'endedBy': final Object? code,
    }) {
      final WalkDay? day = WalkDay.tryFromPayload(storedDay);
      final _Walk? walk = _Walk.tryFromPayload(storedWalk);
      final WalkEnd? endedBy = WalkEnd.values
          .where((WalkEnd end) => end.code == code)
          .firstOrNull;
      final bool isBroken =
          (storedWalk != null && walk == null) ||
          (code != null && endedBy == null);
      return day == null || isBroken
          ? null
          : WalkState._(day: day, walk: walk, endedBy: endedBy);
    }
    return null;
  }

  static const int _version = 1;

  /// Die Liste des Tages.
  final WalkDay day;

  final _Walk? _walk;

  /// Warum der letzte Spaziergang zu Ende ist, `null` solange einer läuft.
  final WalkEnd? endedBy;

  /// Ob gerade ein Spaziergang läuft.
  bool get isRunning => _walk != null;

  /// Das Ziel: nach einer Meldung deren vorderste Geschichte, bis jemand da
  /// oder vorbei ist, sonst die nächste noch offene. `null` ohne Spaziergang,
  /// vor der ersten Ortung und wenn es keine mehr gibt.
  int? get targetId => _walk?.approach?.story.id ?? _walk?.nextId;

  /// Ob die nächste Meldung vibriert.
  bool get vibrates =>
      !day.isQuiet && (_walk?.unanswered ?? 0) < walkNoticesUntilQuiet;

  /// Der Stand nach [event]. [clock] ist die Uhr der Stadt.
  WalkStep after(WalkEvent event, WalkCityClock clock) =>
      _onDayOf(event.at, clock)._apply(event);

  WalkStep _apply(WalkEvent event) => switch (event) {
    // „Ruhe für heute“ von kurz vor Mitternacht meint den Tag davor.
    WalkQuietRequested() ||
    WalkVibrationRequested() ||
    WalkEveningReminded() when event.at.isBefore(day.startsAt) => _silent(this),
    WalkStarted(:final DateTime at) => _silent(_restedUntil(at)._begun(at)),
    WalkStopped() => _silent(_ended(WalkEnd.button)),
    WalkLocated() => _located(event),
    WalkTimePassed(:final DateTime at) => _silent(
      _with(walk: _walk?._approaching(at))._restedUntil(at),
    ),
    WalkBatteryReported(:final int percent) => _silent(
      // Ein unbekannter Stand kommt je nach Gerät als negative Zahl.
      percent >= 0 && percent < walkLowestBatteryPercent
          ? _ended(WalkEnd.battery)
          : this,
    ),
    WalkAppOpened() => _silent(_reacted()),
    WalkStoryRead(:final int storyId) => _silent(
      _with(
        day: day.withRead(storyId),
        walk: _walk?._with(unanswered: 0)._read(storyId),
      ),
    ),
    WalkStoryCollected(:final int storyId) => _silent(
      _with(day: day.withCollected(storyId), walk: _walk?._collected(storyId)),
    ),
    WalkQuietRequested() => _silent(_with(day: day.withQuiet(true))),
    WalkVibrationRequested() => _silent(
      _reacted()._with(day: day.withQuiet(false)),
    ),
    WalkEveningReminded() => _silent(_with(day: day.afterReminder())),
  };

  WalkState _begun(DateTime at) => isRunning
      ? this
      : WalkState._(
          day: day,
          walk: _Walk(lastMovedAt: at),
        );

  WalkStep _located(WalkLocated event) {
    final _Walk? before = _walk;
    if (before == null) {
      return _silent(this);
    }
    final WalkTrack track = before.track.after(event.fix);
    final _Walk walk = before
        ._with(track: track, lastMovedAt: track.hasMovedOn ? event.at : null)
        ._approaching(event.at, here: track.position);
    final WalkState moved = _with(walk: walk)._restedUntil(event.at);
    final WalkPosition? here = track.position;
    if (here == null || !moved.isRunning) {
      return _silent(moved);
    }
    final List<WalkStory> open = <WalkStory>[
      for (final WalkStory story in event.open)
        if (story.isPlaced && !day.contains(story.id)) story,
    ];
    final List<WalkStory> reached = storiesReached(
      track: track,
      open: open,
      reported: walk.reported,
    );
    if (reached.isEmpty) {
      return _silent(moved._with(walk: walk._heading(here, open)));
    }
    final List<int> ids = <int>[
      for (final WalkStory story in reached) story.id,
    ];
    return (
      state: WalkState._(
        day: day.withNoticed(ids, at: event.at, vibrated: vibrates),
        walk: walk
            ._with(
              reported: <WalkPosition>[
                ...walk.reported,
                reached.first.position,
              ],
              unanswered: walk.unanswered + 1,
            )
            ._headingFor(
              WalkApproach.starting(reached.first, since: event.at, here: here),
            )
            ._heading(here, <WalkStory>[
              for (final WalkStory story in open)
                if (!ids.contains(story.id)) story,
            ]),
      ),
      notice: WalkNotice(storyIds: ids, vibrates: vibrates),
    );
  }

  /// Um Mitternacht endet beides: der Spaziergang und die Liste.
  WalkState _onDayOf(DateTime at, WalkCityClock clock) => day.isOverAt(at)
      ? WalkState._(
          day: WalkDay.startingAt(at, clock),
          endedBy: isRunning ? WalkEnd.midnight : endedBy,
        )
      : this;

  WalkState _restedUntil(DateTime at) {
    final _Walk? walk = _walk;
    return walk != null && at.difference(walk.lastMovedAt) >= walkLongestRest
        ? _ended(WalkEnd.satStill)
        : this;
  }

  WalkState _ended(WalkEnd reason) =>
      isRunning ? WalkState._(day: day, endedBy: reason) : this;

  WalkState _reacted() => _with(walk: _walk?._with(unanswered: 0));

  WalkState _with({WalkDay? day, _Walk? walk}) =>
      WalkState._(day: day ?? this.day, walk: walk ?? _walk, endedBy: endedBy);

  static WalkStep _silent(WalkState state) => (state: state, notice: null);

  /// Die gespeicherte Form.
  ///
  /// Der eigene Weg fehlt darin absichtlich (Abschnitt 7 des Konzepts). Nach
  /// dem Laden muss jemand deshalb noch einmal eine Minute gehen und 80 Meter
  /// vorankommen, bis sich wieder etwas meldet.
  Map<String, Object?> toPayload() => <String, Object?>{
    'version': _version,
    'day': day.toPayload(),
    'walk': _walk?.toPayload(),
    'endedBy': endedBy?.code,
  };
}

/// Was nur für einen Spaziergang gilt.
final class _Walk {
  const _Walk({
    required this.lastMovedAt,
    this.track = WalkTrack.empty,
    this.reported = const <WalkPosition>[],
    this.nextId,
    this.approach,
    this.unanswered = 0,
  });

  static _Walk? tryFromPayload(Object? payload) {
    if (payload case <Object?, Object?>{
      'lastMovedAt': final String at,
      'reported': final List<Object?> stored,
      'next': final int? nextId,
      'approach': final Object? storedApproach,
      'unanswered': final int unanswered,
    }) {
      final DateTime? lastMovedAt = DateTime.tryParse(at);
      final WalkApproach? approach = WalkApproach.tryFromPayload(
        storedApproach,
      );
      final List<WalkPosition> reported = stored
          .map(WalkPosition.tryFromPayload)
          .nonNulls
          .toList();
      if (lastMovedAt != null &&
          reported.length == stored.length &&
          (storedApproach == null || approach != null)) {
        return _Walk(
          lastMovedAt: lastMovedAt,
          reported: reported,
          nextId: nextId,
          approach: approach,
          unanswered: unanswered,
        );
      }
    }
    return null;
  }

  /// Wann jemand zuletzt an eine neue Stelle kam, am Anfang der Start. Die
  /// Stelle selbst bleibt im [track] und wird nie gespeichert.
  final DateTime lastMovedAt;

  final WalkTrack track;

  /// Die Stellen, die sich schon gemeldet haben. Es sind die Orte der
  /// Geschichten, nicht die Standorte des Nutzers.
  final List<WalkPosition> reported;

  /// Die nächste noch offene Geschichte. Sie läuft unter [approach] weiter.
  final int? nextId;

  /// Der gemeldete Ort, auf den jemand gerade zugeht.
  final WalkApproach? approach;

  /// Meldungen in Folge, auf die niemand reagiert hat.
  final int unanswered;

  /// Mit der offenen Geschichte, die von [here] aus die nächste ist.
  _Walk _heading(WalkPosition here, Iterable<WalkStory> open) => _aiming(
    nextTarget(
      here: here,
      open: <WalkStory>[
        for (final WalkStory story in open)
          if (!isAtReportedSpot(story, reported)) story,
      ],
      shownId: nextId,
    )?.id,
    approach,
  );

  _Walk _with({
    DateTime? lastMovedAt,
    WalkTrack? track,
    List<WalkPosition>? reported,
    int? unanswered,
  }) => _Walk(
    lastMovedAt: lastMovedAt ?? this.lastMovedAt,
    track: track ?? this.track,
    reported: reported ?? this.reported,
    nextId: nextId,
    approach: approach,
    unanswered: unanswered ?? this.unanswered,
  );

  /// Um [at] an [here]: Vielleicht ist die Annäherung damit vorbei.
  _Walk _approaching(DateTime at, {WalkPosition? here}) =>
      _headingFor(approach?.after(at, here: here));

  /// Wer [storyId] gelesen hat, sucht sie nicht mehr. Eine gemeldete bleibt
  /// das Ziel, bis er da ist: Gelesen wird auch auf dem Weg dorthin.
  _Walk _read(int storyId) =>
      _aiming(nextId == storyId ? null : nextId, approach);

  /// Wer [storyId] eingesammelt hat, war da.
  _Walk _collected(int storyId) => _aiming(
    nextId == storyId ? null : nextId,
    approach?.story.id == storyId ? null : approach,
  );

  _Walk _headingFor(WalkApproach? approach) => _aiming(nextId, approach);

  _Walk _aiming(int? nextId, WalkApproach? approach) => _Walk(
    lastMovedAt: lastMovedAt,
    track: track,
    reported: reported,
    nextId: nextId,
    approach: approach,
    unanswered: unanswered,
  );

  Map<String, Object?> toPayload() => <String, Object?>{
    'lastMovedAt': lastMovedAt.toUtc().toIso8601String(),
    'reported': <Object?>[
      for (final WalkPosition spot in reported) spot.toPayload(),
    ],
    'next': nextId,
    'approach': approach?.toPayload(),
    'unanswered': unanswered,
  };
}
