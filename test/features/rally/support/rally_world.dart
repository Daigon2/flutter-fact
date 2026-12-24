/// Die Welt, gegen die der Vertrag der Runde läuft: einmal die Attrappe, einmal
/// die lokale Datenbank (`nv1-rallye-faelle.md` 1.11).
///
/// Der Vertrag spielt nur über `RallyRounds`. Hier steht, was er sonst noch
/// braucht und was es in der App nicht gibt: Lösungen kennen, Zeit vergehen
/// lassen, ein Konto schließen.
library;

import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Eine Person. Jedes Objekt ist eine andere, auch bei gleichem Namen.
final class Person {
  /// Mit Konto.
  Person.account(this.name) : isGuest = false;

  /// Als Gast.
  Person.guest(this.name) : isGuest = true;

  /// Unter diesem Namen spielt sie mit.
  final String name;

  /// Kam sie ohne Konto?
  final bool isGuest;
}

/// Welche Art Frage eine Station stellt.
enum StationKind {
  /// Ein Wort. Zwei Versuche.
  text,

  /// Eine Zahl über tausend, je Sprache anders getippt: „1.002“ und „1,002“.
  /// Zwei Versuche.
  number,

  /// Eine Auswahl. Ein Versuch.
  choice,

  /// Eine Himmelsrichtung. Ein Versuch.
  compass,
}

/// Eine Station samt dem, was nur der Server weiß. Texte je Sprache, `de` und
/// `en`.
final class TestStation {
  /// Erzeugt eine Station.
  const TestStation({
    required this.factId,
    required this.puzzleId,
    required this.versionId,
    required this.kind,
    required this.right,
    required this.wrong,
    required this.explanation,
    this.hint,
  });

  /// Der Fakt, an dem sie hängt.
  final int factId;

  /// Das Rätsel über alle Fassungen hinweg.
  final String puzzleId;

  /// Die Rätselfassung.
  final String versionId;

  /// Die Art.
  final StationKind kind;

  /// Eine richtige Antwort, so wie man sie in der Sprache tippt.
  final Map<String, String> right;

  /// Eine falsche, aber lesbare.
  final Map<String, String> wrong;

  /// Die Erklärung.
  final Map<String, String> explanation;

  /// Der erste Hinweis.
  final Map<String, String>? hint;
}

/// Was eine Welt vielleicht noch nicht kann, etwa Gäste vor R9.
enum RallyAbility {
  /// [RallyWorld.elapse].
  time,

  /// Personen ohne Konto.
  guests,

  /// [RallyWorld.upgrade].
  upgrading,

  /// [RallyWorld.block].
  blocking,

  /// [RallyWorld.archiveFactOf].
  archiving,

  /// [RallyWorld.closeAccount].
  closingAccounts,

  /// Bonus und Abruf (R11).
  rewards,
}

/// Eine frische Welt je Test.
abstract interface class RallyWorld {
  /// Die Stadt aller Stationen.
  CityId get city;

  /// Wo jede Runde startet.
  RoundPoint get start;

  /// So viel echte Zeit kann zwischen zwei Schritten vergehen, ohne dass der
  /// Vertrag es merkt. Null bei einer gestellten Uhr, dann prüft er Grenzen auf
  /// die Millisekunde; sonst hält er so viel Abstand.
  Duration get blur;

  /// `null`, wenn die Welt [ability] kann, sonst der Grund. Der Vertrag
  /// überspringt den Test damit, sichtbar im Protokoll.
  String? whyNot(RallyAbility ability);

  /// Ein Handy dieser Person. Zweimal gerufen: zwei Handys.
  Future<RallyRounds> phone(Person person, {String languageCode = 'de'});

  /// Neue Stationen. Die erste liegt [legMeters] vom [start] entfernt, jede
  /// weitere ebenso weit von der vorigen, alle auf einer Geraden.
  Future<List<TestStation>> stations(
    int count, {
    StationKind kind = StationKind.text,
    double legMeters = 150,
    bool hasHint = true,
  });

  /// Für die Runde [round] vergeht Zeit.
  Future<void> elapse(RoundId round, Duration by);

  /// [by] blockiert [whom] (Art `player`).
  Future<void> block(Person by, Person whom);

  /// Die Redaktion archiviert den Fakt hinter [station].
  Future<void> archiveFactOf(TestStation station);

  /// [person] löscht ihr Konto.
  Future<void> closeAccount(Person person);

  /// Der Gast [guest] legt ein Konto an und behält seine Kennung.
  Future<void> upgrade(Person guest);
}

/// Was der Vertrag der Pläne dazu braucht (Stufe 2).
abstract interface class PlanWorld implements RallyWorld {
  /// Der Zugang dieser Person zu ihren Plänen. Zweimal gerufen: zwei Geräte.
  Future<RallyPlans> plans(Person person, {String languageCode = 'de'});

  /// Die Redaktion veröffentlicht das Rätsel von [station] mit der Frage
  /// [question] in einer neuen Fassung.
  Future<void> revisePuzzleOf(TestStation station, {required String question});

  /// Ein Fakt mit einer Schätzfrage von FACT. In eine Runde darf sie nicht.
  Future<TestStation> estimateOfFact();

  /// Der Wortlaut der gemeldeten Stationen, die älteste zuerst.
  Future<List<String>> reportedTexts();
}
