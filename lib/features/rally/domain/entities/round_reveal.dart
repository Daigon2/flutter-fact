/// Das Finale einer geplanten Rallye (R18, `nv1-rallye.md` 6.12).
///
/// Die Leitung blättert, der Server zählt, alle Handys zeigen denselben
/// Schritt. Was noch nicht dran ist, steht in keinem Stand.
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';

/// Wo die Auflösung gerade steht.
final class RoundReveal {
  /// Erzeugt sie.
  const RoundReveal(this.step, this.stage);

  /// Zählt ab 0. `RevealNext` nennt den Schritt, den man vor sich hat.
  final int step;

  /// Was dieser Schritt zeigt.
  final RevealStage stage;

  /// Darf die Leitung noch Punkte ändern? Bis der erste Platz aufgedeckt ist:
  /// Danach verschöbe sie Plätze, die alle schon gesehen haben (J317).
  bool get canCorrect => stage is! RevealPlaces;

  /// Liegt alles offen? Dann darf jede Person abschließen (J318).
  bool get isComplete => switch (stage) {
    RevealPlaces(:final int hidden) => hidden == 0,
    RevealStart() || RevealEstimate() => false,
  };
}

/// Ein Schritt der Auflösung.
sealed class RevealStage {
  const RevealStage();
}

/// „Gleich wird aufgelöst“: Alle sind da, die Leitung kann noch korrigieren.
final class RevealStart extends RevealStage {
  /// Erzeugt den Schritt.
  const RevealStart({required this.estimates});

  /// So viele Schätzfragen kommen.
  final int estimates;
}

/// Eine Schätzfrage, erst nur mit den Tipps, dann mit dem echten Wert.
final class RevealEstimate extends RevealStage {
  /// Erzeugt den Schritt.
  const RevealEstimate(this.result, {required this.no, required this.count});

  /// Die Frage und was die Teams getippt haben.
  final EstimateResult result;

  /// Die wievielte Schätzfrage, ab 1.
  final int no;

  /// Von wie vielen.
  final int count;
}

/// Die Siegerehrung, von hinten nach vorn. Wer sich einen Platz teilt, kommt
/// zusammen dran.
final class RevealPlaces extends RevealStage {
  /// Erzeugt den Schritt.
  const RevealPlaces({required this.shown, required this.hidden});

  /// Was schon aufgedeckt ist, bester zuerst. Teams außer Wertung stehen von
  /// Anfang an am Schluss.
  final List<RoundRank> shown;

  /// So viele Teams sind noch geheim.
  final int hidden;

  /// Die Teams auf Platz 1, sobald sie aufgedeckt sind.
  List<RoundRank> get winners => <RoundRank>[
    for (final RoundRank rank in shown)
      if (rank.rank == 1) rank,
  ];
}

/// Eine Schätzfrage mit den Tipps aller Teams.
final class EstimateResult {
  /// Erzeugt sie.
  const EstimateResult({
    required this.station,
    required this.place,
    required this.question,
    required this.guesses,
    this.value,
  });

  /// Die Nummer der Station.
  final int station;

  /// Ihr Ort.
  final String place;

  /// Die Frage.
  final String question;

  /// Die Tipps, nach Teamnummer. Wer keinen abgegeben hat, fehlt.
  final List<TeamGuess> guesses;

  /// Der echte Wert, erst wenn er dran ist.
  final PlanNumber? value;

  /// Die Tipps, der kleinste zuerst.
  List<TeamGuess> get bySize =>
      <TeamGuess>[...guesses]..sort((TeamGuess a, TeamGuess b) {
        final int order = a.value.thousandths.compareTo(b.value.thousandths);
        return order != 0 ? order : a.team.compareTo(b.team);
      });

  /// Die Tipps, der beste zuerst, Teams außer Wertung zuletzt.
  List<TeamGuess> get byCloseness =>
      <TeamGuess>[...guesses]..sort((TeamGuess a, TeamGuess b) {
        if (a.isExcluded != b.isExcluded) {
          return a.isExcluded ? 1 : -1;
        }
        final int order = offBy(a).thousandths.compareTo(offBy(b).thousandths);
        return order != 0 ? order : a.team.compareTo(b.team);
      });

  /// Wie weit [guess] daneben liegt.
  PlanNumber offBy(TeamGuess guess) => PlanNumber.thousandths(
    (guess.value.thousandths - (value?.thousandths ?? 0)).abs(),
  );
}

/// Der Tipp eines Teams.
final class TeamGuess {
  /// Erzeugt ihn.
  const TeamGuess({
    required this.team,
    required this.value,
    this.points = 0,
    this.isExcluded = false,
  });

  /// Welches Team.
  final int team;

  /// Was es getippt hat.
  final PlanNumber value;

  /// Was das bringt, erst mit dem echten Wert.
  final int points;

  /// Spielt es außer Wertung?
  final bool isExcluded;
}

/// Wie eine Station für alle Teams ausging. Nur in einer beendeten Rallye.
///
/// Die Lösung eines FACT-Rätsels steht nicht hier: Wer es nicht gelöst hat,
/// kann es am Ort noch allein versuchen (E-440).
final class StationSummary {
  /// Erzeugt sie.
  const StationSummary({
    required this.no,
    required this.place,
    required this.question,
    required this.right,
    required this.teams,
    this.isClosed = false,
    this.estimate,
    this.own,
  });

  /// Ihre Nummer im Plan.
  final int no;

  /// Ihr Ort.
  final String place;

  /// Die Frage, leer an einer Station ohne.
  final String question;

  /// So viele Teams wussten es.
  final int right;

  /// Von so vielen.
  final int teams;

  /// Hat die Leitung sie geschlossen?
  final bool isClosed;

  /// Bei einer Schätzfrage die Tipps und der echte Wert.
  final EstimateResult? estimate;

  /// Eine Frage der Leitung samt Lösung. Mit ihr lässt sich nichts verdienen,
  /// darum darf am Ende jeder nachlesen, was richtig war.
  final OwnQuestion? own;
}
