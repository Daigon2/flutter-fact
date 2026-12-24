import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_view.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _now = DateTime.utc(2027, 1, 16, 14);
const RoundPoint _point = RoundPoint(48, 11);

RoundSnapshot _round(
  RoundState state, {
  List<StationState> stations = const <StationState>[],
  Duration left = const Duration(minutes: 10),
  int? team = 1,
}) => RoundSnapshot(
  id: const RoundId('r'),
  version: 1,
  serverNow: _now,
  state: state,
  cityId: const CityId('c'),
  startPoint: _point,
  limit: const Duration(minutes: 30),
  teamCount: 1,
  stationCount: 3,
  createdAt: _now.subtract(const Duration(minutes: 25)),
  endsAt: state == RoundState.running ? _now.add(left) : null,
  members: <RoundMember>[
    RoundMember(
      id: const MemberId('m'),
      name: 'Lea',
      team: team,
      isLead: true,
      isMe: true,
      isPresent: true,
      lastSeen: _now,
    ),
  ],
  stations: <RoundStation>[
    for (final (int i, StationState s) in stations.indexed)
      RoundStation(no: i + 1, place: 'Ort', point: _point, state: s),
  ],
);

/// Ohne `default`: Eine neue Ansicht bricht hier den Bau, und bei jeder Seite,
/// die sie zeichnen müsste.
String _name(RoundView view) => switch (view) {
  WaitingRoomView() => 'Warteraum',
  OnTheWayView(:final RoundStation station) => 'Weg ${station.no}',
  QuestionView(:final RoundStation station) => 'Frage ${station.no}',
  TeamDoneView() => 'fertig',
  LastAnswersView() => 'letzte Antworten',
  NoTeamView() => 'ohne Team',
  RevealingView() => 'Finale',
  ResultView() => 'Ergebnis',
  CancelledView() => 'abgesagt',
};

void main() {
  String view(RoundSnapshot round) => _name(RoundView.of(round, _now));

  test('T3: vor und nach dem Spiel entscheidet der Zustand allein', () {
    expect(view(_round(RoundState.open)), 'Warteraum');
    expect(view(_round(RoundState.revealing)), 'Finale');
    expect(view(_round(RoundState.cancelled)), 'abgesagt');
    for (final StationState state in StationState.values) {
      expect(
        view(_round(RoundState.finished, stations: <StationState>[state])),
        'Ergebnis',
      );
    }
  });

  test('T3: unterwegs entscheidet die erste nicht erledigte Station', () {
    String running(List<StationState> stations) =>
        view(_round(RoundState.running, stations: stations));
    const Map<StationState, String> expected = <StationState, String>{
      StationState.ahead: 'Weg 2',
      StationState.open: 'Frage 2',
      StationState.secondTry: 'Frage 2',
      StationState.right: 'Weg 3',
      StationState.wrong: 'Weg 3',
      StationState.guessed: 'Weg 3',
      StationState.visited: 'Weg 3',
      StationState.skipped: 'Weg 3',
      StationState.closed: 'Weg 3',
    };
    for (final StationState second in StationState.values) {
      expect(
        running(<StationState>[StationState.wrong, second, StationState.ahead]),
        expected[second],
        reason: second.name,
      );
    }
    expect(running(<StationState>[StationState.right]), 'fertig');
  });

  test('T3: ist die Zeit um, spielt niemand weiter', () {
    for (final StationState state in StationState.values) {
      expect(
        view(
          _round(
            RoundState.running,
            stations: <StationState>[state],
            left: Duration.zero,
          ),
        ),
        'letzte Antworten',
      );
    }
  });

  test('wer kein Team hat, sieht keinen Weg und nicht „fertig“', () {
    expect(view(_round(RoundState.running, team: null)), 'ohne Team');
  });
}
