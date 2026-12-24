/// Was der gespielte Server über ein Rätsel weiß und die App nicht.
library;

import 'package:fact_app/features/rally/data/in_memory/answer_check.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Wie der Server eine Antwort auswertet.
enum PuzzleGrading {
  /// Eine der vorgegebenen Antworten.
  choice,

  /// Getippter Text, auch eine Himmelsrichtung.
  text,

  /// Eine Zahl.
  number,

  /// Gezählt, ohne Angabe darf man sich um eins vertun.
  count,

  /// Eine Schätzung. Nicht für den Schnellstart.
  estimate,

  /// Ein Foto. Nicht für eine Runde.
  photo,
}

/// Ein Rätsel in einer Sprache.
final class RallyPuzzleText {
  /// Erzeugt einen Text.
  const RallyPuzzleText({
    required this.place,
    required this.question,
    required this.explanation,
    this.choices = const <RoundChoice>[],
    this.accepted = const <String>[],
    this.hint,
  });

  /// Der Ort.
  final String place;

  /// Die Frage.
  final String question;

  /// Die Erklärung nach einer richtigen Antwort.
  final String explanation;

  /// Die Auswahl.
  final List<RoundChoice> choices;

  /// Was bei [PuzzleGrading.text] gilt.
  final List<String> accepted;

  /// Der erste Hinweis.
  final String? hint;
}

/// Eine Rätselfassung mit Lösung.
final class RallyPuzzle {
  /// Erzeugt ein Rätsel.
  const RallyPuzzle({
    required this.puzzleId,
    required this.versionId,
    required this.factId,
    required this.cityId,
    required this.point,
    required this.grading,
    required this.texts,
    this.type,
    this.correctChoiceId,
    this.expectedNumber,
    this.tolerance,
    this.isFindable = true,
  }) : estimate = null;

  /// Eine Schätzfrage, die die Leitung an den Ort eines Fakts geschrieben hat.
  /// FACT selbst stellt in einer Runde keine (`nv1-rallye-faelle.md` 2.6).
  const RallyPuzzle.ownEstimate({
    required PlanNumber this.estimate,
    required this.factId,
    required this.cityId,
    required this.point,
    required this.texts,
  }) : puzzleId = '',
       versionId = '',
       grading = PuzzleGrading.estimate,
       type = 'schaetzung',
       correctChoiceId = null,
       expectedNumber = null,
       tolerance = null,
       isFindable = true;

  /// Das Rätsel über alle Fassungen hinweg. Ein Plan zeigt hierauf.
  final String puzzleId;

  /// Die Fassung.
  final String versionId;

  /// Der Fakt dahinter.
  final int factId;

  /// Seine Stadt.
  final CityId cityId;

  /// Wo er liegt.
  final RoundPoint point;

  /// Wie ausgewertet wird.
  final PuzzleGrading grading;

  /// Die Texte je Sprachkürzel.
  final Map<String, RallyPuzzleText> texts;

  /// Der rohe Typ für das Eingabefeld, etwa `kompass`.
  final String? type;

  /// Die richtige Auswahl.
  final String? correctChoiceId;

  /// Die richtige Zahl.
  final num? expectedNumber;

  /// So weit daneben gilt noch.
  final num? tolerance;

  /// Der echte Wert einer eigenen Schätzfrage.
  final PlanNumber? estimate;

  /// Hat die Leitung die Frage geschrieben?
  bool get isOwn => estimate != null;

  /// `false`, wenn die Redaktion es als unauffindbar markiert hat.
  final bool isFindable;

  /// Auswahl und Kompass rät man nur einmal, wie beim Rätsel allein.
  bool get allowsSecondTry =>
      grading != PuzzleGrading.choice && type != 'kompass';

  /// Taugt es in allen [languages] für einen Schnellstart?
  bool isEligible(Iterable<String> languages) =>
      fitIn(languages) == PuzzleFit.good;

  /// Taugt es in allen [languages], und wenn nicht, woran liegt es?
  PuzzleFit fitIn(Iterable<String> languages) {
    if (!isFindable ||
        grading == PuzzleGrading.estimate ||
        grading == PuzzleGrading.photo) {
      return PuzzleFit.notForRounds;
    }
    return languages.every(texts.containsKey)
        ? PuzzleFit.good
        : PuzzleFit.missingLanguage;
  }

  /// Die Texte in [languageCode], sonst in irgendeiner Sprache.
  RallyPuzzleText textIn(String languageCode) =>
      texts[languageCode] ?? texts.values.first;

  /// Stimmt [answer] in [languageCode]? `null` heißt: So kann man auf dieses
  /// Rätsel nicht antworten, das kostet keinen Versuch. Dieselbe Prüfung wie
  /// `private.puzzle_is_correct`.
  bool? check(String languageCode, String answer) {
    final RallyPuzzleText? text = texts[languageCode];
    if (text == null) {
      return null;
    }
    switch (grading) {
      case PuzzleGrading.choice:
        return text.choices.any((RoundChoice c) => c.id == answer)
            ? answer == correctChoiceId
            : null;
      case PuzzleGrading.text:
        final String given = normalizeAnswer(answer);
        if (given.isEmpty) {
          return null;
        }
        final String? direction = type == 'kompass'
            ? compassCode(answer)
            : null;
        return text.accepted.any(
          (String accepted) =>
              normalizeAnswer(accepted) == given ||
              (direction != null && compassCode(accepted) == direction),
        );
      case PuzzleGrading.number || PuzzleGrading.count:
        final num? given = readNumber(answer, languageCode);
        if (given == null) {
          return null;
        }
        final num allowed =
            tolerance ?? (grading == PuzzleGrading.count ? 1 : 0);
        return (given - expectedNumber!).abs() <= allowed;
      case PuzzleGrading.estimate || PuzzleGrading.photo:
        return null;
    }
  }
}
