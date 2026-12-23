import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';

/// Wie ein Rätsel beantwortet wird.
enum PuzzleForm {
  /// Eine von mehreren vorgegebenen Antworten.
  choice,

  /// Eine der acht Himmelsrichtungen.
  compass,

  /// Antippen und mitzählen.
  counter,

  /// Die richtige Stelle im Bild, ersatzweise aus einer Liste (F5).
  region,

  /// Getippte Antwort, Wort oder Zahl.
  text,
}

/// Eine vorgegebene Antwort.
final class PuzzleChoice {
  /// Erzeugt eine Antwort.
  const PuzzleChoice({required this.id, required this.label});

  /// Was an den Server geht. In jeder Sprache gleich.
  final String id;

  /// Was der Spieler liest.
  final String label;
}

/// Ein Rätsel, wie `get_fact_puzzles` es liefert.
///
/// **Ohne Lösung, und zwar ohne ein Feld dafür.** Bis P21 trug diese Klasse
/// erwartete Antwort, Tipps und Erklärung, weil die PWA im Gerät auswertet.
/// Der Server gibt die Lösung nicht mehr heraus (P13): die Erklärung kommt erst
/// nach der richtigen Antwort, ein Tipp erst, wenn man ihn aufdeckt. Foto- und
/// Kombirätsel fehlen, weil der Server sie nicht veröffentlichen lässt.
final class Puzzle {
  /// Erzeugt ein Rätsel.
  const Puzzle({
    required this.id,
    required this.versionId,
    required this.languageCode,
    required this.question,
    this.type,
    this.difficulty,
    this.choices = const <PuzzleChoice>[],
    this.image,
    this.asksForSpot = false,
  }) : assert(!asksForSpot || image != null, 'ohne Bild gibt es keine Stelle');

  /// Die Kennung über alle Fassungen und Sprachen hinweg.
  final String id;

  /// Die Fassung, gegen die der Server prüft.
  final String versionId;

  /// In welcher Sprache Frage und Antworten stehen.
  final String languageCode;

  /// Die Aufgabe.
  final String question;

  /// Der rohe Typ. Er bestimmt Symbol und Name im Kopf, siehe [form].
  final String? type;

  /// Wie schwer es ist.
  final PuzzleDifficulty? difficulty;

  /// Die vorgegebenen Antworten, bei einer Bildstelle die Liste, sonst leer.
  final List<PuzzleChoice> choices;

  /// Das Bild über der Frage, `null` bei allen anderen Rätseln.
  final PuzzleImage? image;

  /// Ob man die Stelle im [image] antippt (F5).
  final bool asksForSpot;

  /// Die Eingabeform, `puzzle-sheet.jsx:334-376`.
  ///
  /// Antworten schlagen den Typ: der wird in der Pipeline geraten und sagt
  /// nicht zuverlässig, dass es etwas auszuwählen gibt. Ein unbekannter Typ
  /// bekommt das Textfeld, damit kein Rätsel ohne Eingabe dasteht.
  PuzzleForm get form {
    if (asksForSpot) {
      return PuzzleForm.region;
    }
    if (choices.isNotEmpty) {
      return PuzzleForm.choice;
    }
    return switch (type) {
      'kompass' => PuzzleForm.compass,
      'tap-counter' => PuzzleForm.counter,
      _ => PuzzleForm.text,
    };
  }
}
