/// Malt die eigenen Zeichen (P140): als Widget und direkt auf eine `Canvas`,
/// weil die Ballons der Karte als Bilder entstehen.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:flutter/widgets.dart';

/// Kantenlänge des Zeichens im Verhältnis zum Ballon. Zu sehen ist davon etwa
/// der halbe Durchmesser.
const double symbolInBalloon = 0.62;

/// Die Farben, in denen ein Zeichen gemalt wird.
@immutable
final class SymbolColors {
  /// Erzeugt sie. Ohne [third] nimmt der dritte Ton [light].
  const SymbolColors({required this.main, required this.light, Color? third})
    : third = third ?? light;

  /// Aus zwei Farbzahlen, wie sie eine Kategorie trägt.
  SymbolColors.argb(({int main, int light}) tones)
    : this(main: Color(tones.main), light: Color(tones.light));

  /// Einfarbig in [ink] neben Schrift derselben Farbe, der helle Ton blasser.
  SymbolColors.ink(Color ink)
    : this(
        main: ink,
        light: ink.withValues(alpha: ink.a * 0.6),
      );

  /// Der Hauptton.
  final Color main;

  /// Der helle Ton.
  final Color light;

  /// Der dritte Ton.
  final Color third;

  /// Die Farbe zu [tone].
  Color of(SymbolTone tone) => switch (tone) {
    SymbolTone.main => main,
    SymbolTone.light => light,
    SymbolTone.third => third,
  };

  @override
  bool operator ==(Object other) =>
      other is SymbolColors &&
      other.main == main &&
      other.light == light &&
      other.third == third;

  @override
  int get hashCode => Object.hash(main, light, third);
}

/// Malt [symbol] mittig um [center], [size] Punkte im Quadrat.
void paintSymbol(
  Canvas canvas,
  AppSymbol symbol, {
  required Offset center,
  required double size,
  required SymbolColors colors,
}) {
  canvas
    ..save()
    ..translate(center.dx - size / 2, center.dy - size / 2)
    ..scale(size / symbolGrid);
  for (final SymbolPart part in symbol.parts) {
    final Paint paint = Paint()..color = colors.of(part.tone);
    if (part.strokeWidth case final double width) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(symbolPath(part.path), paint);
  }
  canvas.restore();
}

/// Ein Zeichen als Widget, [size] Punkte im Quadrat.
///
/// Schmuck und deshalb stumm: was es bedeutet, sagt der Text daneben. [size]
/// wächst nicht mit der Schriftgröße, das entscheidet der Aufrufer.
class SymbolIcon extends StatelessWidget {
  /// Erzeugt es.
  const SymbolIcon(
    this.symbol, {
    required this.size,
    required this.colors,
    super.key,
  });

  /// Welches Zeichen.
  final AppSymbol symbol;

  /// Kantenlänge.
  final double size;

  /// Die Farben.
  final SymbolColors colors;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _SymbolPainter(symbol, colors),
  );
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.symbol, this.colors);

  final AppSymbol symbol;
  final SymbolColors colors;

  @override
  void paint(Canvas canvas, Size size) => paintSymbol(
    canvas,
    symbol,
    center: size.center(Offset.zero),
    size: size.shortestSide,
    colors: colors,
  );

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.symbol != symbol || old.colors != colors;
}

/// Die gelesenen Pfade. Es gibt so viele wie Teile in `AppSymbols`, der
/// Speicher wächst also nicht. Nahe Ballons malen in jedem Bild neu.
final Map<String, Path> _paths = <String, Path>{};

/// Der Pfad zu [data], einmal gelesen und dann behalten. Nicht verändern.
Path symbolPath(String data) => _paths[data] ??= parseSymbolPath(data);

final RegExp _token = RegExp(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)');

/// Liest einen SVG-Pfad mit den absoluten Befehlen M, L, H, V, C, S, A und Z.
///
/// Alles andere ist ein Zeichenfehler und wirft eine [FormatException].
Path parseSymbolPath(String data) {
  final List<String> tokens = <String>[
    for (final RegExpMatch match in _token.allMatches(data)) match[0]!,
  ];
  final Path path = Path()..fillType = PathFillType.evenOdd;
  int next = 0;
  double number() {
    final double? value = next < tokens.length
        ? double.tryParse(tokens[next])
        : null;
    if (value == null) {
      throw FormatException('Zahl erwartet an Stelle $next', data);
    }
    next++;
    return value;
  }

  Offset point() => Offset(number(), number());

  Offset at = Offset.zero;
  Offset start = Offset.zero;
  // Der letzte Griff einer Kurve, den `S` spiegelt.
  Offset? handle;
  String command = '';
  while (next < tokens.length) {
    if (double.tryParse(tokens[next]) == null) {
      command = tokens[next++];
    } else if (command == 'Z' || command.isEmpty) {
      throw FormatException('Befehl erwartet an Stelle $next', data);
    }
    Offset? newHandle;
    switch (command) {
      case 'M':
        start = at = point();
        path.moveTo(at.dx, at.dy);
        // Weitere Punkte nach `M` sind Linien.
        command = 'L';
      case 'L':
        at = point();
        path.lineTo(at.dx, at.dy);
      case 'H':
        at = Offset(number(), at.dy);
        path.lineTo(at.dx, at.dy);
      case 'V':
        at = Offset(at.dx, number());
        path.lineTo(at.dx, at.dy);
      case 'C' || 'S':
        final Offset first = command == 'C' ? point() : at * 2 - (handle ?? at);
        final Offset second = newHandle = point();
        at = point();
        path.cubicTo(first.dx, first.dy, second.dx, second.dy, at.dx, at.dy);
      case 'A':
        final Radius radius = Radius.elliptical(number(), number());
        final double rotation = number();
        final bool isLarge = number() != 0;
        final bool isClockwise = number() != 0;
        at = point();
        path.arcToPoint(
          at,
          radius: radius,
          rotation: rotation,
          largeArc: isLarge,
          clockwise: isClockwise,
        );
      case 'Z':
        path.close();
        at = start;
      default:
        throw FormatException('Befehl "$command" gibt es hier nicht', data);
    }
    handle = newHandle;
  }
  return path;
}
