/// Der Ausschnitt eines Fotos, als reine Rechnung ohne Flutter (P127, F6).
library;

import 'dart:math' as math;

/// So lang muss die kurze Seite nach dem Zuschnitt mindestens sein. Darunter
/// wirkt ein Bild auf dem Handy unscharf, und der Server nimmt es nicht.
const int photoShortestSide = 600;

/// So lang ist die lange Seite des fertigen Bildes höchstens.
const int photoLongestSide = 1600;

/// Welcher Teil eines Fotos bleibt, nach Viertel-Drehungen.
///
/// Der Rahmen ist 4:3 quer. Gibt das Bild das nicht her, ohne dass die kurze
/// Seite unter [photoShortestSide] fällt, ist er hoch oder quadratisch: ein
/// Hochbild mit 600 mal 900 Punkten soll niemand verlieren, nur weil es schmal
/// ist.
///
/// Alle Maße sind Punkte des gedrehten Bildes.
final class PhotoCrop {
  const PhotoCrop._({
    required this.pictureWidth,
    required this.pictureHeight,
    required this.turns,
    required this.left,
    required this.top,
    required this.width,
  });

  /// So viel vom Bild wie möglich, aus der Mitte.
  factory PhotoCrop.whole(
    int pictureWidth,
    int pictureHeight, {
    int turns = 0,
  }) {
    final PhotoCrop crop = PhotoCrop._(
      pictureWidth: pictureWidth,
      pictureHeight: pictureHeight,
      turns: turns % 4,
      left: 0,
      top: 0,
      width: 0,
    );
    return crop._around(crop.turnedWidth / 2, crop.turnedHeight / 2, 1);
  }

  /// Ob ein Bild zu klein für jeden Ausschnitt ist.
  static bool isTooSmall(int width, int height) =>
      math.min(width, height) < photoShortestSide;

  /// Breite des ungedrehten Bildes.
  final int pictureWidth;

  /// Höhe des ungedrehten Bildes.
  final int pictureHeight;

  /// Viertel-Drehungen im Uhrzeigersinn, 0 bis 3.
  final int turns;

  /// Linker Rand.
  final double left;

  /// Oberer Rand.
  final double top;

  /// Breite.
  final double width;

  /// Breite des gedrehten Bildes.
  int get turnedWidth => turns.isEven ? pictureWidth : pictureHeight;

  /// Höhe des gedrehten Bildes.
  int get turnedHeight => turns.isEven ? pictureHeight : pictureWidth;

  /// Breite durch Höhe des Rahmens.
  double get ratio {
    const double wide = photoShortestSide * 4 / 3;
    if (turnedWidth >= wide && turnedHeight >= photoShortestSide) {
      return 4 / 3;
    }
    return turnedHeight >= wide && turnedWidth >= photoShortestSide ? 3 / 4 : 1;
  }

  /// Höhe.
  double get height => width / ratio;

  /// Wie weit hineingezoomt ist, 1 am Anfang.
  double get zoom => _widest / width;

  /// Weiter geht es nicht, sonst wäre die kurze Seite zu kurz.
  double get maxZoom => math.max(1, _widest / _narrowest);

  double get _widest => math.min(turnedWidth.toDouble(), turnedHeight * ratio);

  double get _narrowest =>
      photoShortestSide * (ratio > 1 ? ratio : 1).toDouble();

  /// Um [factor] näher heran. Die Stelle [x], [y] im Rahmen (0 bis 1) bleibt
  /// unter dem Finger.
  PhotoCrop zoomedBy(double factor, {double x = 0.5, double y = 0.5}) {
    final double next = (zoom * factor).clamp(1, maxZoom).toDouble();
    final double width = _widest / next;
    return _at(
      left + (this.width - width) * x,
      top + (height - width / ratio) * y,
      width,
    );
  }

  /// Verschoben um Anteile des Rahmens, nach rechts und unten.
  PhotoCrop movedBy(double x, double y) =>
      _at(left + x * width, top + y * height, width);

  /// Eine Viertel-Drehung im Uhrzeigersinn. Die Mitte des Ausschnitts bleibt
  /// die Mitte, soweit der Rand es zulässt.
  PhotoCrop turned() {
    final double x = left + width / 2;
    final double y = top + height / 2;
    final PhotoCrop next = PhotoCrop._(
      pictureWidth: pictureWidth,
      pictureHeight: pictureHeight,
      turns: (turns + 1) % 4,
      left: 0,
      top: 0,
      width: width,
    );
    return next._around(turnedHeight - y, x, zoom);
  }

  PhotoCrop _around(double x, double y, double zoom) {
    final double width = _widest / zoom.clamp(1, maxZoom);
    return _at(x - width / 2, y - width / ratio / 2, width);
  }

  PhotoCrop _at(double left, double top, double width) => PhotoCrop._(
    pictureWidth: pictureWidth,
    pictureHeight: pictureHeight,
    turns: turns,
    left: left.clamp(0, math.max(0, turnedWidth - width)).toDouble(),
    top: top.clamp(0, math.max(0, turnedHeight - width / ratio)).toDouble(),
    width: width,
  );

  /// Größe des fertigen Bildes.
  ({int width, int height}) get output {
    final double longest = math.max(width, height);
    final double scale = math.min(1, photoLongestSide / longest);
    return (width: (width * scale).round(), height: (height * scale).round());
  }

  @override
  bool operator ==(Object other) =>
      other is PhotoCrop &&
      other.pictureWidth == pictureWidth &&
      other.pictureHeight == pictureHeight &&
      other.turns == turns &&
      other.left == left &&
      other.top == top &&
      other.width == width;

  @override
  int get hashCode =>
      Object.hash(pictureWidth, pictureHeight, turns, left, top, width);
}
