/// Eine Station, wie die Runde sie beim Anlegen einfriert: Ort, Frage und Texte.
/// Ändert sich danach der Plan oder das Rätsel, merkt die Runde nichts davon.
library;

import 'dart:math';

import 'package:fact_app/features/rally/data/in_memory/answer_check.dart';
import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Die Station. Orte von FACT heißen je Sprache anders, eigene Texte haben eine.
final class RoundStop {
  /// Erzeugt eine geplante Station.
  const RoundStop({
    required this.point,
    required this.question,
    required this._places,
    required this.languageCode,
    this.factId,
    this.text = '',
    this.note = '',
  });

  /// Eine Station aus dem Schnellstart: ein Rätsel an seinem Ort.
  RoundStop.fact(RallyPuzzle puzzle)
    : this(
        point: puzzle.point,
        question: FactStopQuestion(puzzle),
        places: <String, String>{
          for (final MapEntry<String, RallyPuzzleText>(
                :String key,
                :RallyPuzzleText value,
              )
              in puzzle.texts.entries)
            key: value.place,
        },
        languageCode: null,
        factId: puzzle.factId,
      );

  /// Wo sie liegt.
  final RoundPoint point;

  /// Was gefragt wird, `null` ohne Frage.
  final StopQuestion? question;

  /// Der Fakt, `null` an einem eigenen Ort.
  final int? factId;

  /// Was die Leitung dazu geschrieben hat.
  final String text;

  /// Ihre Nachricht für danach.
  final String note;

  /// Die Sprache des Plans, `null` im Schnellstart.
  final String? languageCode;

  final Map<String, String> _places;

  /// Wie der Ort in [language] heißt. Ein eigener heißt überall gleich.
  String placeIn(String language) =>
      _places[language] ?? _places.values.firstOrNull ?? '';

  /// Der echte Wert einer Schätzfrage.
  PlanNumber? get estimate => switch (question) {
    OwnStopQuestion(own: OwnQuestion(:final EstimateSolution solution)) =>
      solution.value,
    _ => null,
  };

  /// Die eigene Frage samt Lösung.
  OwnQuestion? get own => switch (question) {
    OwnStopQuestion(:final OwnQuestion own) => own,
    _ => null,
  };

  /// Alles, was die Leitung hier geschrieben hat, eine Zeile je Text. So geht
  /// es mit einer Meldung an die Moderation. Leer heißt: Alles ist von FACT.
  String get wording => <String>[
    if (factId == null) ..._places.values,
    text,
    if (own case OwnQuestion(
      :final String question,
      :final OwnSolution solution,
      :final String hint,
      :final String explanation,
    )) ...<String>[
      question,
      if (solution case ChoiceSolution(:final List<String> choices)) ...choices,
      hint,
      explanation,
    ],
    note,
  ].where((String line) => line.isNotEmpty).join('\n');
}

/// Die Frage einer Station, samt dem, was nur der Server weiß.
sealed class StopQuestion {
  const StopQuestion();

  /// Der rohe Typ für das Eingabefeld.
  String? get type;

  /// Darf man es nach einer falschen Antwort noch einmal versuchen?
  bool get allowsSecondTry;

  /// Die Frage in [language].
  String wordingIn(String language);

  /// Die Auswahl in [language], sonst leer.
  List<RoundChoice> choicesIn(String language);

  /// Der Hinweis, `null` ohne einen.
  String? hintIn(String language);

  /// Die Erklärung nach einer richtigen Antwort.
  String explanationIn(String language);

  /// Stimmt [answer], getippt in [language]? `null` heißt: So kann man hier
  /// nicht antworten, das kostet keinen Versuch.
  bool? check(String language, String answer);
}

/// Ein Rätsel von FACT.
final class FactStopQuestion extends StopQuestion {
  /// Fragt [puzzle].
  const FactStopQuestion(this.puzzle);

  /// Das Rätsel in der Fassung vom Anlegen.
  final RallyPuzzle puzzle;

  @override
  String? get type => puzzle.type;

  @override
  bool get allowsSecondTry => puzzle.allowsSecondTry;

  @override
  String wordingIn(String language) => puzzle.textIn(language).question;

  @override
  List<RoundChoice> choicesIn(String language) =>
      puzzle.textIn(language).choices;

  @override
  String? hintIn(String language) => puzzle.textIn(language).hint;

  @override
  String explanationIn(String language) => puzzle.textIn(language).explanation;

  @override
  bool? check(String language, String answer) => puzzle.check(language, answer);
}

/// [number], wie man sie auf Deutsch tippt: „12“, „1,5“.
String germanNumber(PlanNumber number) => number.isWhole
    ? '${number.thousandths ~/ 1000}'
    : '${number.thousandths / 1000}'.replaceFirst('.', ',');

/// Eine Frage der Leitung.
final class OwnStopQuestion extends StopQuestion {
  /// Fragt [own]. [random] mischt die Auswahl, einmal für alle Teams. Die
  /// Kennungen folgen der gemischten Reihenfolge, sonst verriete „a“ die
  /// Antwort, die man im Planer zuerst eintippt.
  OwnStopQuestion(this.own, Random random)
    : _order = switch (own.solution) {
        ChoiceSolution(:final List<String> choices) => <int>[
          for (int i = 0; i < choices.length; i++) i,
        ]..shuffle(random),
        _ => const <int>[],
      };

  /// Die Frage, wie sie im Plan steht.
  final OwnQuestion own;

  final List<int> _order;

  @override
  String? get type => switch (own.solution) {
    EstimateSolution() => 'schaetzung',
    NumberSolution() => RoundQuestion.numberType,
    _ => null,
  };

  @override
  bool get allowsSecondTry => switch (own.solution) {
    TextSolution() || NumberSolution() => true,
    ChoiceSolution() || EstimateSolution() => false,
  };

  @override
  String wordingIn(String language) => own.question;

  @override
  List<RoundChoice> choicesIn(String language) => switch (own.solution) {
    ChoiceSolution(:final List<String> choices) => <RoundChoice>[
      for (final (int spot, int i) in _order.indexed)
        RoundChoice(id: _idOf(spot), label: choices[i]),
    ],
    _ => const <RoundChoice>[],
  };

  static String _idOf(int spot) => String.fromCharCode(0x61 + spot);

  /// Was man auf Deutsch tippt, um richtigzuliegen. Nur für die Gespielten im
  /// Probebetrieb, im Stand steht das nie.
  String get rightAnswer => switch (own.solution) {
    ChoiceSolution(:final int? correct) => _idOf(_order.indexOf(correct!)),
    TextSolution(:final List<String> accepted) => accepted.first,
    NumberSolution(:final PlanNumber? value) => germanNumber(value!),
    EstimateSolution(:final PlanNumber? value) => germanNumber(value!),
  };

  @override
  String? hintIn(String language) => own.hint.isEmpty ? null : own.hint;

  @override
  String explanationIn(String language) => own.explanation;

  @override
  bool? check(String language, String answer) {
    switch (own.solution) {
      case ChoiceSolution(:final int? correct):
        for (final (int spot, int i) in _order.indexed) {
          if (_idOf(spot) == answer) {
            return i == correct;
          }
        }
        return null;
      case TextSolution(:final List<String> accepted):
        return fitsOwnAnswer(accepted, answer);
      case NumberSolution(
        :final PlanNumber? value,
        :final PlanNumber? tolerance,
      ):
        final num? given = readNumber(answer, language);
        if (given == null) {
          return null;
        }
        // In Tausendsteln. Der kleine Rest gleicht das Fließkomma aus.
        return (given * 1000 - value!.thousandths).abs() <=
            (tolerance?.thousandths ?? 0) + 1e-6;
      case EstimateSolution():
        return null;
    }
  }
}
