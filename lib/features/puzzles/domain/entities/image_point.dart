/// Eine Stelle in einem Bild, in ganzen Promille der Seiten (F5).
///
/// So hängt sie weder an der Größe des Handys noch an der geladenen Fassung.
final class ImagePoint {
  /// Erzeugt die Stelle.
  const ImagePoint(this.x, this.y)
    : assert(
        x >= 0 && x <= max && y >= 0 && y <= max,
        'außerhalb des Bildes liegt keine Stelle',
      );

  /// Rechter und unterer Rand.
  static const int max = 1000;

  static final RegExp _pattern = RegExp(r'^(\d{1,4});(\d{1,4})$');

  /// Liest [wire] zurück, `null` für alles, was keine Stelle ist.
  static ImagePoint? tryParse(String text) {
    final RegExpMatch? match = _pattern.firstMatch(text);
    if (match == null) {
      return null;
    }
    final int x = int.parse(match[1]!);
    final int y = int.parse(match[2]!);
    return x > max || y > max ? null : ImagePoint(x, y);
  }

  /// Von links.
  final int x;

  /// Von oben.
  final int y;

  /// Was an den Server geht.
  String get wire => '$x;$y';

  @override
  bool operator ==(Object other) =>
      other is ImagePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'ImagePoint($wire)';
}
