// Was an einer Station zu tun ist, auch mit einer Reihe, die noch wartet.
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

RoundStation _station(
  int no, {
  StationState state = StationState.ahead,
  bool asks = true,
}) => RoundStation(
  no: no,
  place: 'Ort $no',
  point: const RoundPoint(48, 11),
  state: state,
  question: asks ? const RoundQuestion(text: 'Was?', hasHint: false) : null,
);

RoundSnapshot _round(List<RoundStation> stations, {bool opensOnSite = true}) =>
    RoundSnapshot(
      id: const RoundId('r'),
      version: 1,
      serverNow: DateTime.utc(2027),
      state: RoundState.running,
      cityId: const CityId('m'),
      startPoint: const RoundPoint(48, 11),
      limit: null,
      teamCount: 2,
      stationCount: stations.length,
      createdAt: DateTime.utc(2027),
      members: const <RoundMember>[],
      stations: stations,
      planned: PlannedRound(
        settings: const RoundSettings(title: 'Rallye', teamCount: 2),
        place: '',
        cityOffset: Duration.zero,
        opensOnSite: opensOnSite,
      ),
    );

void main() {
  StationStep at(
    RoundStation station, {
    bool opensOnSite = true,
    List<StationAction> waiting = const <StationAction>[],
  }) => stepOf(
    _round(<RoundStation>[station, _station(2)], opensOnSite: opensOnSite),
    station,
    waiting,
  );

  test('Vor Ort: erst hingehen, dann antworten', () {
    expect(at(_station(1)), StationStep.ahead);
    expect(
      at(
        _station(1),
        waiting: const <StationAction>[ReportArrival(1, ArrivalKind.located)],
      ),
      StationStep.open,
    );
  });

  test('Ohne Frage ist mit der Ankunft alles getan, auch ohne Netz', () {
    expect(at(_station(1, asks: false)), StationStep.ahead);
    expect(
      at(
        _station(1, asks: false),
        waiting: const <StationAction>[ReportArrival(1, ArrivalKind.located)],
      ),
      StationStep.done,
    );
    expect(
      at(_station(1, asks: false, state: StationState.visited)),
      StationStep.done,
    );
  });

  test('Überall offen: Die Frage ist gleich da, ein Text zum Lesen auch', () {
    expect(at(_station(1), opensOnSite: false), StationStep.open);
    expect(at(_station(1, asks: false), opensOnSite: false), StationStep.read);
    expect(
      at(
        _station(1),
        opensOnSite: false,
        waiting: const <StationAction>[
          AnswerStation(1, attempt: 1, languageCode: 'de', answer: '7'),
        ],
      ),
      StationStep.sent,
    );
    expect(
      at(
        _station(1, asks: false),
        opensOnSite: false,
        waiting: const <StationAction>[ReportArrival(1, ArrivalKind.reported)],
      ),
      StationStep.done,
    );
  });
}
