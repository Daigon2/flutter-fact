import 'dart:math' as math;

/// Was auf einem Blatt steht. Davon hängt ab, wie hoch es werden darf.
enum StepSheetKind {
  /// Eine Frage oder die Übersicht.
  question(0.66),

  /// Eine längere Liste, etwa Orte oder Stopps.
  list(0.58),

  /// Die feste Nadel, unter der man die Karte bewegt.
  pin(0.45);

  const StepSheetKind(this.share);

  /// Höchster Anteil an der nutzbaren Höhe.
  final double share;
}

/// Wie viel Platz ein `StepSheet` hat und wie dicht sein Inhalt steht.
///
/// Die Regeln stehen in `docs/rebuild/p133-einrichten.md`, Abschnitt 3. Hier
/// wird nur gerechnet, ohne `BuildContext`, damit jede Zahl prüfbar ist.
class StepSheetRoom {
  /// Rechnet mit den Maßen des Bildschirms.
  const StepSheetRoom({
    required this.height,
    required this.mapTop,
    required this.textScale,
    this.aboveKeyboard,
  });

  /// Die nutzbare Höhe: ohne Statusleiste und ohne den Rand unten.
  final double height;

  /// Wie viel davon oben über der Karte liegt, etwa ein Umschalter.
  final double mapTop;

  /// Die Schriftgröße des Geräts, 1 ist normal.
  final double textScale;

  /// Was bei offener Tastatur über ihr zu sehen ist, sonst `null`.
  final double? aboveKeyboard;

  /// Ab hier ist genug Platz für die lockeren Maße und [_roomyMap].
  static const double _roomyHeight = 700;
  static const double _roomyMap = 170;
  static const double _smallestMap = 110;

  static const double _largeText = 1.3;
  static const double _largeTextShare = 0.78;

  /// Darunter bliebe zwischen Kopf und Knopf nichts übrig. Kein Handy ist für
  /// sich so niedrig, ein geteilter Bildschirm schon.
  static const double _smallestSheet = 240;

  /// Was über dem Blatt frei bleibt, wenn die Tastatur offen ist.
  static const double _keyboardGap = 12;

  /// Ob die Schrift so groß ist, dass Nebeneinander nicht mehr geht. Dann geht
  /// das Blatt vor, die Karte darf klein werden.
  bool get isLargeText => textScale >= _largeText;

  /// Ob Überschrift und Zeilen enger stehen.
  bool get isDense => height < _roomyHeight;

  /// Schriftgröße der Überschrift.
  double get titleSize => isDense ? 25 : 28;

  /// Mindesthöhe eines Felds in zwei Spalten, etwa eines Themas.
  double get tileHeight => isDense ? 44 : 50;

  /// Mindesthöhe einer Zeile über die ganze Breite, etwa eines Startpunkts.
  double get rowHeight => isDense ? 52 : 58;

  /// So hoch darf ein Blatt der Art [kind] höchstens sein, ohne den Rand unter
  /// ihm.
  double maxHeight(StepSheetKind kind) {
    if (aboveKeyboard case final double visible) {
      return math.max(0, visible - _keyboardGap);
    }
    final double most = height * _largeTextShare;
    if (isLargeText) {
      return most;
    }
    final double besidesMap =
        height - mapTop - (isDense ? _smallestMap : _roomyMap);
    return math.max(
      math.min(height * kind.share, besidesMap),
      math.min(most, _smallestSheet),
    );
  }
}
