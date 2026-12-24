/// Welche Station eine Person gerade vor sich hat.
///
/// Der Stand des Servers springt, sobald jemand antwortet. Die Person soll ihr
/// Ergebnis trotzdem in Ruhe lesen und auch ohne Netz weitergehen können.
/// Diese Klasse merkt sich nur, was sie auf diesem Bildschirm schon gesehen
/// hat, und überlebt ihn nicht.
library;

import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';

/// Was die Person vor sich hat.
sealed class WalkStep {
  const WalkStep();
}

/// Eine Station mit etwas zu tun.
final class AtStation extends WalkStep {
  /// Erzeugt den Schritt.
  const AtStation(this.station, this.step);

  /// Welche.
  final RoundStation station;

  /// Was zu tun ist, nie [StationStep.done].
  final StationStep step;
}

/// Das Ergebnis einer Station, bis die Person weitergeht.
final class ReadingResult extends WalkStep {
  /// Erzeugt den Schritt.
  const ReadingResult(this.station);

  /// Welche.
  final RoundStation station;
}

/// Alles getan.
final class AllDone extends WalkStep {
  /// Erzeugt den Schritt.
  const AllDone();
}

/// Der Weg einer Person durch eine Runde.
final class RoundWalk {
  int? _at;
  int? _result;

  /// Das Ergebnis, wie es zuletzt dastand.
  RoundStation? _shown;
  bool _teamMovedOn = false;

  /// Hier ging die Person weiter, bevor es ein Ergebnis gab.
  final Set<int> _left = <int>{};

  /// Hier hat sie selbst ausgelassen.
  final Set<int> _skipped = <int>{};

  /// Diese späten Ergebnisse hat sie gelesen.
  final Set<int> _read = <int>{};

  /// Der Schritt zu [round]. [waiting] ist die Reihe dieser Runde.
  ///
  /// Mehrmals mit demselben Stand gefragt, sagt sie dasselbe.
  WalkStep follow(RoundSnapshot round, List<StationAction> waiting) {
    RoundStation? find(int? no) => round.stations
        .where((RoundStation station) => station.no == no)
        .firstOrNull;

    final RoundStation? at = find(_at);
    if (_result == null && at != null && !_left.contains(at.no)) {
      switch (at.state) {
        case StationState.right ||
            StationState.wrong ||
            StationState.guessed ||
            StationState.visited:
          _result = at.no;
        // Ohne Netz: Ohne Frage gibt es nichts abzuwarten, nur zu lesen.
        case StationState.ahead
            when at.question == null &&
                waiting.any(
                  (StationAction action) =>
                      action is ReportArrival && action.station == at.no,
                ):
          _result = at.no;
        case StationState.skipped when !_skipped.contains(at.no):
          _teamMovedOn = true;
          _skipped.add(at.no);
        default:
      }
    }
    // Was die Leitung geschlossen hat, zählt nicht mehr. Ein Ergebnis dazu
    // wäre falsch.
    if (find(_result) case final RoundStation station
        when station.state != StationState.closed) {
      _shown = station;
      return ReadingResult(station);
    }
    for (final RoundStation station in round.stations) {
      final StationStep step = stepOf(round, station, waiting);
      if (step != StationStep.done && !_left.contains(station.no)) {
        _at = station.no;
        return AtStation(station, step);
      }
    }
    _at = null;
    return const AllDone();
  }

  /// „Weiter“: das Ergebnis ist gelesen. Fehlte noch die Ankunft beim Server,
  /// kommt vielleicht noch eine Nachricht nach.
  void next() {
    if (_shown case RoundStation(:final int no, state: StationState.ahead)) {
      _left.add(no);
    }
    _shown = null;
    if (_result == _at) {
      _at = null;
    }
    _result = null;
  }

  /// Weiter, obwohl die Antwort an [station] noch wartet.
  void walkOnFrom(int station) => _left.add(station);

  /// Zurück zur Frage an [station], von der die Person schon weg war.
  void goBackTo(int station) {
    _left.remove(station);
    _at = station;
  }

  /// Die Person lässt [station] selbst aus.
  void skip(int station) => _skipped.add(station);

  /// Zeigt das Ergebnis an [station] noch einmal.
  void show(int station) {
    _read.add(station);
    _result = station;
  }

  /// Das späte Ergebnis an [station] ist gelesen.
  void read(int station) => _read.add(station);

  /// Ergebnisse und Nachrichten, die erst kamen, als die Person schon weiter
  /// war. An einer Station, die noch offen ist, kann sie zurück.
  List<AtStation> late(RoundSnapshot round, List<StationAction> waiting) =>
      <AtStation>[
        for (final RoundStation station in round.stations)
          if (_isUnread(station))
            if (stepOf(round, station, waiting) case final StationStep step
                when station.state == StationState.right ||
                    station.state == StationState.wrong ||
                    station.state == StationState.guessed ||
                    station.note != null ||
                    step == StationStep.read ||
                    step == StationStep.open ||
                    step == StationStep.secondTry)
              AtStation(station, step),
      ];

  bool _isUnread(RoundStation station) =>
      !_read.contains(station.no) &&
      _result != station.no &&
      (_left.contains(station.no) ||
          station.state == StationState.skipped &&
              _skipped.contains(station.no));

  /// Hat jemand anderes die Station geschlossen, vor der die Person stand?
  /// Sagt es einmal.
  bool takeTeamMovedOn() {
    final bool moved = _teamMovedOn;
    _teamMovedOn = false;
    return moved;
  }
}
