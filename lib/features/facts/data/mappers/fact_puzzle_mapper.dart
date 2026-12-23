import 'package:fact_app/features/facts/data/mappers/raw_record_reader.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/kernel/puzzle_operand.dart';

/// Baut ein `FactPuzzle` aus einem Element von `facts.puzzle_fit`.
///
/// ## Das echte Schema der Rätselobjekte
///
/// Nicht geraten, sondern aus drei Quellen zusammengetragen:
///
/// 1. `04_Datenpipeline/prompts/puzzle_classifier.md`, Abschnitt
///    „Ausgabe-Format": `type`, `difficulty`, `why`, `question`, `expected`,
///    `hint`, `confidence`.
/// 2. Der ausgelieferte Bestand in `02_Frontend/app/*-data*.jsx`: zusätzlich
///    `explanation`, `hints`, `gpsRadius`, `source`, `choices`, `operandA`,
///    `operandB`, `formula`, `expectedResult`.
/// 3. Die Lesestellen der PWA: `puzzle-sheet.jsx` liest zusätzlich
///    `expectedCount` (:461), `tolerance` (:462) und `puzzle_photo` (:168),
///    `hunt-generator.jsx` liest `findability` (:185) und `quality` (:197).
///
/// Alle davon werden abgebildet. Der alte Flutter-Port bildete vier ab, und
/// deshalb fiel dort jedes Rätsel auf ein Textfeld zurück.
///
/// ## Was absichtlich passiert
///
/// Der Mapper **entfernt** ein Generierungs-Artefakt aus der Frage. Ein Teil
/// des Bestands endet auf `\n\n→ ANTWORT_KURZ: 18`, also mit der Lösung im
/// Aufgabentext. Das darf ein Spieler nie sehen. Der alte Port hatte diese
/// Bereinigung schon, sie ist übernommen und nicht neu erfunden
/// (`08_Flutter/lib/models/fact.dart:329`).
///
/// Der Mapper **bewertet nichts**: keine Antwortprüfung, keine Punkte, kein
/// Ersatzwert für eine fehlende Schwierigkeit, keine Zuordnung von `type` zu
/// einer Eingabemaske. Das ist Sache der Domäne `puzzles`.
class FactPuzzleMapper {
  /// Zustandslos.
  const FactPuzzleMapper();

  /// Was die Rätsel-Seite ohne Bild auswerten lassen kann. `null`, weil der
  /// Server das Feld heute nicht nennt.
  static const Set<Object?> _playableKinds = <Object?>{
    null,
    'text',
    'number',
    'count',
    'estimate',
    'choice',
  };

  /// Baut ein Rätsel aus [raw].
  ///
  /// Gibt `null` zurück, wenn das Element unbrauchbar ist: kein Objekt, oder
  /// ohne Frage. Beides wird über [reader] gemeldet, [path] ist der Pfad für
  /// den Bericht, etwa `puzzle_fit[1]`.
  FactPuzzle? mapPuzzle(
    Object? raw, {
    required RawRecordReader reader,
    required String path,
  }) {
    final element = RawRecordReader(raw);
    if (!element.isRecord) {
      reader.recordDefect(path, RawRecordReader.typeNameOf(raw));
      return null;
    }

    // Der Server lässt Bildrätsel hier weg (F10). Kommt doch eins, kann die
    // Schnitzeljagd es nicht stellen.
    if (element.rawValue('image') != null ||
        !_playableKinds.contains(element.rawValue('evaluation_type'))) {
      reader.recordDefect('$path.evaluation_type', 'nicht spielbar');
      return null;
    }

    final question = puzzleQuestionWithoutAnswer(
      element.optionalString('question'),
    );
    if (question == null) {
      reader.recordDefect('$path.question', 'fehlt');
      _forward(element, reader, path);
      return null;
    }

    final puzzle = FactPuzzle(
      question: question,
      type: element.optionalString('type'),
      difficulty: _difficulty(element, reader, path),
      expectedAnswer: element.optionalString('expected'),
      hint: element.optionalString('hint'),
      hints: element.stringList('hints'),
      explanation: element.optionalString('explanation'),
      rationale: element.optionalString('why'),
      confidence: element.optionalString('confidence'),
      provenance: element.optionalString('source'),
      findability: element.optionalString('findability'),
      quality: element.optionalInt('quality'),
      gpsRadiusMeters: element.optionalInt('gpsRadius'),
      choices: element.stringList('choices'),
      expectedCount: element.optionalInt('expectedCount'),
      countTolerance: element.optionalInt('tolerance'),
      operandA: _operand(element, 'operandA'),
      operandB: _operand(element, 'operandB'),
      formula: element.optionalString('formula'),
      expectedResult: element.optionalNum('expectedResult'),
      photoUrl: element.optionalString('puzzle_photo'),
      id: element.optionalString('puzzle_id'),
      versionId: element.optionalString('puzzle_version_id'),
      choiceIds: element.stringList('choice_ids'),
      languageCodes: element.rawValue('languages') == null
          ? null
          : element.stringList('languages'),
    );

    _forward(element, reader, path);
    return puzzle;
  }

  static PuzzleDifficulty? _difficulty(
    RawRecordReader element,
    RawRecordReader reader,
    String path,
  ) {
    final code = element.optionalString('difficulty');
    if (code == null) {
      return null;
    }
    final difficulty = PuzzleDifficulty.fromCode(code);
    if (difficulty == null) {
      reader.recordDefect('$path.difficulty', 'unbekannte Stufe');
    }
    return difficulty;
  }

  static PuzzleOperand? _operand(RawRecordReader element, String field) {
    final raw = element.optionalObject(field);
    if (raw == null) {
      return null;
    }
    final operandReader = RawRecordReader(raw);
    final operand = PuzzleOperand(
      label: operandReader.optionalString('hint'),
      description: operandReader.optionalString('description'),
    );
    return operand.isEmpty ? null : operand;
  }

  /// Übernimmt die Befunde des Elements in den Bericht des Fakts, mit Pfad.
  static void _forward(
    RawRecordReader element,
    RawRecordReader reader,
    String path,
  ) {
    for (final defect in element.defects) {
      reader.recordDefect('$path.${defect.field}', defect.encounteredType);
    }
  }
}
