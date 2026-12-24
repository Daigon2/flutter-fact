/// Der Rallyeplan: eine vorbereitete Route, privat und wiederverwendbar.
///
/// Ein Plan ist keine Runde. Wer ihn ändert, ändert keine, die schon angelegt
/// ist. Ort und Frage einer Station sind unabhängig: Am häufigsten hängt eine
/// eigene Frage an einem Fakt (`nv1-rallye-faelle.md` 2.6).
library;

import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Zwei mit gleichem Inhalt sind gleich. Daran erkennt der Server eine
/// Wiederholung und der Editor, ob es etwas zu speichern gibt.
abstract base class _Content {
  const _Content();

  List<Object?> get _parts;

  @override
  bool operator ==(Object other) =>
      other is _Content &&
      other.runtimeType == runtimeType &&
      _same(other._parts, _parts);

  @override
  int get hashCode => Object.hash(runtimeType, _hash(_parts));

  static bool _same(Object? a, Object? b) {
    if (a is! List<Object?> || b is! List<Object?>) {
      return a == b;
    }
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (!_same(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  static int _hash(Object? value) => value is List<Object?>
      ? Object.hashAll(value.map(_hash))
      : value.hashCode;
}

/// Was jemand geplant hat. Darf unfertig sein: Gespeichert wird immer, erst
/// eine Runde braucht einen Plan ohne Fehler (`RallyPlanCheck`).
final class RallyPlan extends _Content {
  /// Erzeugt einen Plan.
  const RallyPlan({
    required this.cityId,
    required this.languageCode,
    required this.start,
    this.finish,
    this.title = '',
    this.occasion,
    this.audience = RallyAudience.adults,
    this.duration = PlanDuration.ninety,
    this.stations = const <PlanStation>[],
    this.settings = const PlanSettings(),
  });

  /// Die Stadt, in der alle Fakten liegen.
  final CityId cityId;

  /// Die eine Sprache der eigenen Texte.
  final String languageCode;

  /// Der Treffpunkt.
  final OwnPlace start;

  /// Das Ziel, ohne geht es zurück zum Start.
  final OwnPlace? finish;

  /// Der Titel.
  final String title;

  /// Der Anlass, `null`, wenn ihn niemand gesagt hat.
  final PlanOccasion? occasion;

  /// Für wen.
  final RallyAudience audience;

  /// Wie lang sie werden sollte, als der Vorschlag entstand.
  final PlanDuration duration;

  /// Die Stationen in der Reihenfolge des Weges.
  final List<PlanStation> stations;

  /// Womit die nächste Runde vorbelegt ist.
  final PlanSettings settings;

  /// Derselbe Plan, wo nicht anders angegeben.
  RallyPlan copyWith({
    CityId? cityId,
    OwnPlace? start,
    String? title,
    PlanOccasion? occasion,
    RallyAudience? audience,
    PlanDuration? duration,
    List<PlanStation>? stations,
    PlanSettings? settings,
  }) => RallyPlan(
    cityId: cityId ?? this.cityId,
    languageCode: languageCode,
    start: start ?? this.start,
    finish: finish,
    title: title ?? this.title,
    occasion: occasion ?? this.occasion,
    audience: audience ?? this.audience,
    duration: duration ?? this.duration,
    stations: stations ?? this.stations,
    settings: settings ?? this.settings,
  );

  @override
  List<Object?> get _parts => <Object?>[
    cityId,
    languageCode,
    start,
    finish,
    title,
    occasion,
    audience,
    duration,
    stations,
    settings,
  ];
}

/// Die Einstellungen der letzten Runde aus diesem Plan. Die Gästeliste gehört
/// nie dazu, die gilt nur für eine Runde.
final class PlanSettings extends _Content {
  /// Erzeugt Einstellungen.
  const PlanSettings({
    this.teamCount = PlanRules.defaultTeams,
    this.limit,
    this.speed = SpeedBonus.low,
    this.opensOnSite = true,
    this.people,
    this.appointment,
    this.naming = RoundNaming.teams,
  });

  /// Wie viele Teams.
  final int teamCount;

  /// Das Zeitlimit, `null` heißt ohne.
  final Duration? limit;

  /// Wie viel Tempo zählt.
  final SpeedBonus speed;

  /// Öffnen sich die Fragen erst vor Ort?
  final bool opensOnSite;

  /// Wie viele Leute etwa kommen, `null`, wenn niemand gefragt hat.
  final int? people;

  /// Wann, `null` heißt: steht noch nicht fest.
  final RoundAppointment? appointment;

  /// Wer ein Handy braucht.
  final RoundNaming naming;

  /// Dieselben, wo nicht anders angegeben.
  PlanSettings copyWith({
    int? teamCount,
    int? people,
    RoundAppointment? Function()? appointment,
    RoundNaming? naming,
  }) => PlanSettings(
    teamCount: teamCount ?? this.teamCount,
    limit: limit,
    speed: speed,
    opensOnSite: opensOnSite,
    people: people ?? this.people,
    appointment: appointment == null ? this.appointment : appointment(),
    naming: naming ?? this.naming,
  );

  @override
  List<Object?> get _parts => <Object?>[
    teamCount,
    limit,
    speed,
    opensOnSite,
    people,
    appointment,
    naming,
  ];
}

/// Eine Station im Plan. Ihre Nummer ist ihr Platz in der Liste, ab 1.
final class PlanStation extends _Content {
  /// Erzeugt eine Station.
  const PlanStation({
    required this.place,
    this.question,
    this.text = '',
    this.playerNote = '',
  });

  /// Wo.
  final PlanPlace place;

  /// Was gefragt wird, `null` für eine Station ohne Frage.
  final PlanQuestion? question;

  /// Was die Teams dort lesen.
  final String text;

  /// Was sie erst nach ihrer Antwort lesen.
  final String playerNote;

  /// Hat hier jemand etwas Eigenes hineingesteckt: Frage, Ort oder Text?
  bool get isOwn =>
      place is OwnPlace ||
      question is OwnQuestion ||
      text.isNotEmpty ||
      playerNote.isNotEmpty;

  /// Dieselbe, wo nicht anders angegeben.
  PlanStation copyWith({
    PlanPlace? place,
    PlanQuestion? Function()? question,
    String? text,
    String? playerNote,
  }) => PlanStation(
    place: place ?? this.place,
    question: question == null ? this.question : question(),
    text: text ?? this.text,
    playerNote: playerNote ?? this.playerNote,
  );

  @override
  List<Object?> get _parts => <Object?>[place, question, text, playerNote];
}

/// Der Ort einer Station.
sealed class PlanPlace extends _Content {
  const PlanPlace();
}

/// Der Ort eines Fakts. Name und Lage kommen vom Fakt.
final class FactPlace extends PlanPlace {
  /// Erzeugt den Ort.
  const FactPlace(this.factId);

  /// Der Fakt.
  final int factId;

  @override
  List<Object?> get _parts => <Object?>[factId];
}

/// Ein selbst gesetzter Punkt.
final class OwnPlace extends PlanPlace {
  /// Erzeugt den Ort.
  const OwnPlace(this.point, {this.name = ''});

  /// Wo er liegt.
  final RoundPoint point;

  /// Wie er heißt.
  final String name;

  @override
  List<Object?> get _parts => <Object?>[point, name];
}

/// Die Frage einer Station.
sealed class PlanQuestion extends _Content {
  const PlanQuestion();
}

/// Ein Rätsel von FACT, das zum Fakt der Station gehört.
///
/// Der Plan nennt das Rätsel und keine Fassung, sonst wäre er nach jeder
/// Korrektur der Redaktion kaputt. Die Fassung friert erst die Runde ein.
final class FactQuestion extends PlanQuestion {
  /// Erzeugt den Verweis.
  const FactQuestion(this.puzzleId);

  /// Das Rätsel.
  final String puzzleId;

  @override
  List<Object?> get _parts => <Object?>[puzzleId];
}

/// Eine selbst geschriebene Frage samt Lösung. Lesen darf sie nur, wer den Plan
/// geschrieben hat.
final class OwnQuestion extends PlanQuestion {
  /// Erzeugt eine Frage.
  const OwnQuestion({
    required this.question,
    required this.solution,
    this.hint = '',
    this.explanation = '',
  });

  /// Die Frage.
  final String question;

  /// Was richtig ist, daraus ergibt sich die Art.
  final OwnSolution solution;

  /// Ein Hinweis. Gibt es bei [EstimateSolution] nicht.
  final String hint;

  /// Die Auflösung.
  final String explanation;

  /// Wie geantwortet wird, `null`, solange das niemand gesagt hat.
  AnswerKind? get kind => solution.kind;

  /// Steht noch gar nichts da?
  bool get isBlank =>
      question.isEmpty &&
      hint.isEmpty &&
      explanation.isEmpty &&
      solution.answers.isEmpty &&
      solution.number == null;

  /// Dieselbe, wo nicht anders angegeben. Eine Schätzfrage hat keinen Hinweis.
  OwnQuestion copyWith({
    String? question,
    OwnSolution? solution,
    String? hint,
    String? explanation,
  }) => OwnQuestion(
    question: question ?? this.question,
    solution: solution ?? this.solution,
    hint: (solution ?? this.solution) is EstimateSolution
        ? ''
        : hint ?? this.hint,
    explanation: explanation ?? this.explanation,
  );

  @override
  List<Object?> get _parts => <Object?>[question, solution, hint, explanation];
}

/// Wie Teams auf eine eigene Frage antworten.
enum AnswerKind {
  /// Eine von mehreren Antworten.
  choice,

  /// Ein getipptes Wort.
  text,

  /// Eine Zahl, die stimmen muss.
  number,

  /// Eine Zahl, bei der die nächste gewinnt.
  estimate,
}

/// Die Lösung einer eigenen Frage.
sealed class OwnSolution extends _Content {
  const OwnSolution();

  /// Solange niemand gesagt hat, wie man antwortet.
  static const OwnSolution unset = TextSolution(<String>[]);

  /// Die Art, `null` für [unset].
  AnswerKind? get kind => switch (this) {
    TextSolution(accepted: <String>[]) => null,
    TextSolution() => AnswerKind.text,
    ChoiceSolution() => AnswerKind.choice,
    NumberSolution() => AnswerKind.number,
    EstimateSolution() => AnswerKind.estimate,
  };

  /// Was an Antworten getippt ist, die richtige zuerst. Eine Zahl steht nicht
  /// dabei, die kennt [number].
  List<String> get answers => <String>[
    for (final String text in switch (this) {
      TextSolution(:final List<String> accepted) => accepted,
      ChoiceSolution(:final List<String> choices, :final int? correct) =>
        <String>[
          if (correct != null && correct < choices.length) choices[correct],
          for (final (int i, String choice) in choices.indexed)
            if (i != correct) choice,
        ],
      NumberSolution() || EstimateSolution() => const <String>[],
    })
      if (text.isNotEmpty) text,
  ];

  /// Die richtige Zahl oder der echte Wert.
  PlanNumber? get number => switch (this) {
    NumberSolution(:final PlanNumber? value) => value,
    EstimateSolution(:final PlanNumber? value) => value,
    TextSolution() || ChoiceSolution() => null,
  };

  /// Dieselbe Lösung für eine andere Art zu antworten, soweit das geht: Wer
  /// aus einem Wort eine Auswahl macht, soll das Wort nicht noch einmal tippen.
  OwnSolution as(AnswerKind kind) => kind == this.kind
      ? this
      : switch (kind) {
          AnswerKind.text => TextSolution(<String>[answers.firstOrNull ?? '']),
          AnswerKind.choice => ChoiceSolution(<String>[
            answers.firstOrNull ?? '',
            '',
          ], correct: 0),
          AnswerKind.number => NumberSolution(number),
          AnswerKind.estimate => EstimateSolution(number),
        };
}

/// Eine getippte Antwort.
final class TextSolution extends OwnSolution {
  /// Erzeugt die Lösung.
  const TextSolution(this.accepted);

  /// Was gilt, jede Schreibweise einzeln.
  final List<String> accepted;

  @override
  List<Object?> get _parts => <Object?>[accepted];
}

/// Eine Auswahl mit genau einer richtigen Antwort.
final class ChoiceSolution extends OwnSolution {
  /// Erzeugt die Lösung.
  const ChoiceSolution(this.choices, {this.correct});

  /// Die Antworten.
  final List<String> choices;

  /// Die Stelle der richtigen in [choices], `null`, solange keine markiert
  /// ist.
  final int? correct;

  @override
  List<Object?> get _parts => <Object?>[choices, correct];
}

/// Eine Zahl.
final class NumberSolution extends OwnSolution {
  /// Erzeugt die Lösung.
  const NumberSolution(this.value, {this.tolerance});

  /// Die richtige Zahl, `null`, solange sie fehlt.
  final PlanNumber? value;

  /// So weit daneben gilt noch, `null` heißt genau.
  final PlanNumber? tolerance;

  @override
  List<Object?> get _parts => <Object?>[value, tolerance];
}

/// Eine Schätzfrage: Das nächste Team gewinnt, aufgelöst wird im Finale.
final class EstimateSolution extends OwnSolution {
  /// Erzeugt die Lösung.
  const EstimateSolution(this.value);

  /// Der echte Wert, `null`, solange er fehlt.
  final PlanNumber? value;

  @override
  List<Object?> get _parts => <Object?>[value];
}

/// Eine Zahl mit höchstens drei Nachkommastellen.
///
/// In ganzen Tausendsteln, nicht als Fließkommazahl: Nur so kommen App und
/// Datenbank zum selben Gleichstand (`nv1-rallye-faelle.md` 2.5).
final class PlanNumber extends _Content {
  /// Erzeugt die Zahl aus [thousandths] Tausendsteln.
  const PlanNumber.thousandths(this.thousandths);

  /// Erzeugt eine ganze Zahl.
  const PlanNumber.whole(int value) : thousandths = value * 1000;

  /// Der Wert in Tausendsteln.
  final int thousandths;

  /// Ist es eine ganze Zahl?
  bool get isWhole => thousandths % 1000 == 0;

  @override
  List<Object?> get _parts => <Object?>[thousandths];

  @override
  String toString() => 'PlanNumber(${thousandths / 1000})';
}
