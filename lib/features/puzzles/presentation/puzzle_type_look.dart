/// Symbol und Beschriftung eines Rätseltyps, wie die Kopfzeile des Sheets sie
/// auflöst.
///
/// Abschrift von `PSZ_TYPE_META` aus `02_Frontend/app/puzzle-sheet.jsx:36-48`,
/// Reihenfolge wie dort. Bauform und Kopfkommentar folgen
/// `features/facts/presentation/fact_category_look.dart`.
///
/// ## Der Rückfall ist der Normalfall, nicht die Ausnahme
///
/// `puzzle-sheet.jsx:67-68`:
///
/// ```js
/// const metaRaw = PSZ_TYPE_META[puzzle.type] || { icon: '❓', labelKey: null };
/// const meta = { icon: metaRaw.icon,
///                label: metaRaw.labelKey ? t(metaRaw.labelKey, lang) : puzzle.type };
/// ```
///
/// Die Beschriftung eines unbekannten Typs ist also **der rohe `type`-String**
/// und kein Ersatztext. Das sieht nach einem Notnagel aus und ist der häufige
/// Weg: in den Live-Daten stehen elf Werte in `type`, und sechs davon kennt
/// diese Tabelle nicht (`vor-ort` 761, `inschrift` 277, `mcq` 246,
/// `perspektive` 95, `zaehlen` 82, `sinne` 8, zusammen 1469; Beleg in
/// `features/facts/domain/entities/fact_puzzle.dart:90-93`). Wer hier einen
/// freundlicheren Ersatztext einsetzt, ändert das Verhalten für die Mehrheit
/// der Rätsel.
///
/// ## Warum die Tabelle in `presentation` liegt
///
/// Sie trägt Anzeigedaten: ein Zeichen und einen i18n-Schlüssel. Die Form eines
/// Rätsels hängt nicht daran, die entscheidet der Übersetzer in
/// `puzzles/application/`. Ein Typ ohne Eintrag hier bleibt spielbar, er
/// bekommt nur ein Fragezeichen in die Kopfzeile.
///
/// Alle elf Schlüssel `puzzle.type.*` stehen in den erzeugten Sprachdateien,
/// `lib/core/localization/generated/app_strings_de.g.dart:637-647` und die
/// englische Schwester. Ein Test nagelt das fest, damit ein umbenannter
/// Schlüssel nicht als nackter Schlüsseltext auf dem Bildschirm landet, wie es
/// bei `audio.dialog.volumeHint` (E-28) passiert.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:flutter/foundation.dart';

/// Wie ein Rätseltyp in der Kopfzeile aussieht.
@immutable
final class PuzzleTypeLook {
  /// Erzeugt einen Eintrag der Typtabelle.
  const PuzzleTypeLook({
    required this.type,
    required this.symbol,
    required this.labelKey,
  });

  /// Der Wert, wie er in `puzzle_fit[].type` steht.
  final String type;

  /// Das Zeichen rechts in der Kopfzeile, eigene Zeichnung statt des Emojis in
  /// `PSZ_TYPE_META` (P140).
  final AppSymbol symbol;

  /// Der i18n-Schlüssel der Beschriftung, `labelKey` in `PSZ_TYPE_META`.
  final String labelKey;

  @override
  bool operator ==(Object other) =>
      other is PuzzleTypeLook &&
      other.type == type &&
      other.symbol == symbol &&
      other.labelKey == labelKey;

  @override
  int get hashCode => Object.hash(type, symbol, labelKey);

  @override
  String toString() => 'PuzzleTypeLook($type, ${symbol.name})';
}

/// Das Zeichen für einen Typ, den die Tabelle nicht kennt,
/// `puzzle-sheet.jsx:67`.
const AppSymbol unknownPuzzleTypeSymbol = AppSymbols.questionMark;

/// Die elf Einträge aus `puzzle-sheet.jsx:37-47`, Reihenfolge wie dort.
const List<PuzzleTypeLook> puzzleTypeLooks = <PuzzleTypeLook>[
  PuzzleTypeLook(
    type: 'detektiv-zaehlen',
    symbol: PlaySymbols.tally,
    labelKey: 'puzzle.type.detektiv',
  ),
  PuzzleTypeLook(
    type: 'inschrift-decoder',
    symbol: PlaySymbols.plaque,
    labelKey: 'puzzle.type.inschrift',
  ),
  PuzzleTypeLook(
    type: 'foto-beweis',
    symbol: AppSymbols.camera,
    labelKey: 'puzzle.type.foto',
  ),
  PuzzleTypeLook(
    type: 'local-fragen',
    symbol: AppSymbols.speechBubble,
    labelKey: 'puzzle.type.local',
  ),
  PuzzleTypeLook(
    type: 'perspektiven',
    symbol: AppSymbols.eye,
    labelKey: 'puzzle.type.perspektive',
  ),
  PuzzleTypeLook(
    type: 'kombi',
    symbol: PlaySymbols.abacus,
    labelKey: 'puzzle.type.kombi',
  ),
  PuzzleTypeLook(
    type: 'kompass',
    symbol: AppSymbols.compass,
    labelKey: 'puzzle.type.kompass',
  ),
  PuzzleTypeLook(
    type: 'verstecktes-detail',
    symbol: BookSymbols.magnifier,
    labelKey: 'puzzle.type.detail',
  ),
  PuzzleTypeLook(
    type: 'klang-sinnes-check',
    symbol: PlaySymbols.ear,
    labelKey: 'puzzle.type.sinnes',
  ),
  PuzzleTypeLook(
    type: 'tap-counter',
    symbol: PlaySymbols.tapFinger,
    labelKey: 'puzzle.type.tap',
  ),
  PuzzleTypeLook(
    type: 'zeitreise',
    symbol: PlaySymbols.clockBack,
    labelKey: 'puzzle.type.zeitreise',
  ),
  // Die Namen aus der Pipeline, seit Oktober auch in der PWA (`:127-134`).
  PuzzleTypeLook(
    type: 'vor-ort',
    symbol: AppSymbols.pin,
    labelKey: 'puzzle.type.vorort',
  ),
  PuzzleTypeLook(
    type: 'mcq',
    symbol: AppSymbols.questionMark,
    labelKey: 'puzzle.type.quiz',
  ),
  PuzzleTypeLook(
    type: 'zaehlen',
    symbol: PlaySymbols.tally,
    labelKey: 'puzzle.type.detektiv',
  ),
  PuzzleTypeLook(
    type: 'inschrift',
    symbol: PlaySymbols.plaque,
    labelKey: 'puzzle.type.inschrift',
  ),
  PuzzleTypeLook(
    type: 'perspektive',
    symbol: AppSymbols.eye,
    labelKey: 'puzzle.type.perspektive',
  ),
  PuzzleTypeLook(
    type: 'sinne',
    symbol: PlaySymbols.ear,
    labelKey: 'puzzle.type.sinnes',
  ),
  PuzzleTypeLook(
    type: 'symbologie-check',
    symbol: BookSymbols.magnifier,
    labelKey: 'puzzle.type.detail',
  ),
  // Die Bildstelle (F5), so heißt sie in der Pipeline.
  PuzzleTypeLook(
    type: 'hotspot',
    symbol: PlaySymbols.spot,
    labelKey: 'puzzle.type.spot',
  ),
];

/// Die Einträge nach ihrem Typ-Wert.
final Map<String, PuzzleTypeLook> puzzleTypeLooksByType =
    Map<String, PuzzleTypeLook>.unmodifiable(<String, PuzzleTypeLook>{
      for (final PuzzleTypeLook look in puzzleTypeLooks) look.type: look,
    });

/// Symbol und Beschriftung für [type], mit dem Rückfall der Quelle.
///
/// Genau `puzzle-sheet.jsx:67-68`, einschließlich der beiden Eigenheiten:
///
///  * Ein unbekannter Typ bekommt [unknownPuzzleTypeSymbol] und **den rohen
///    Typ-String** als Beschriftung.
///  * Fehlt der Typ ganz, ist die Beschriftung **leer**. In JavaScript
///    liefert der Ausdruck dann `undefined`, und React zeichnet nichts. Ein
///    Ersatztext an dieser Stelle wäre erfunden; `FactPuzzle.type` ist
///    nullbar, der Fall kann also vorkommen.
///
/// Der Vergleich ist genau und nicht geglättet, wie bei `KAT_MAP` in der
/// Fakt-Akte: die Quelle greift mit dem Rohtext in ihr Objekt.
({AppSymbol symbol, String label}) puzzleTypeMetaOf(
  String? type,
  AppStrings strings,
) {
  final PuzzleTypeLook? look = type == null
      ? null
      : puzzleTypeLooksByType[type];
  if (look == null) {
    return (
      symbol: unknownPuzzleTypeSymbol,
      label: strings.text('puzzle.type.quiz'),
    );
  }
  return (symbol: look.symbol, label: strings.text(look.labelKey));
}
