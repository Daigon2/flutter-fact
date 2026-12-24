/// Ein gezeichnetes Zeichen als Daten: Teile, Töne, Pfade (P140).
///
/// Ohne Flutter, damit auch `application` darauf zeigen kann. Gemalt wird in
/// `symbol_painter.dart`.
library;

/// Kantenlänge des Rasters, in dem alle Zeichen gezeichnet sind.
const double symbolGrid = 24;

/// Welche Farbe ein Teil bekommt.
enum SymbolTone {
  /// Der Hauptton. Das Zeichen muss auch mit ihm allein zu erkennen sein.
  main,

  /// Der zweite, hellere Ton.
  light,

  /// Selten, etwa für das Band der Medaille.
  third,
}

/// Ein Teil eines Zeichens: eine Fläche oder eine Linie.
final class SymbolPart {
  /// Eine Fläche. Innere Umrisse sind Löcher (`evenodd`).
  const SymbolPart(this.tone, this.path) : strokeWidth = null;

  /// Eine Linie dieser Breite, Enden und Ecken rund.
  const SymbolPart.line(this.tone, this.path, double this.strokeWidth);

  /// Der Ton.
  final SymbolTone tone;

  /// Ein SVG-Pfad mit den absoluten Befehlen M, L, H, V, C, S, A und Z.
  final String path;

  /// Die Linienbreite, `null` für eine Fläche.
  final double? strokeWidth;
}

/// Ein Zeichen, gezeichnet im Raster von [symbolGrid] mal [symbolGrid].
final class AppSymbol {
  /// Erzeugt es.
  const AppSymbol(this.name, this.parts);

  /// Der Name des Motivs, für Fehlermeldungen und Tests.
  final String name;

  /// Die Teile, das letzte liegt obenauf.
  final List<SymbolPart> parts;

  @override
  String toString() => 'AppSymbol($name)';
}
