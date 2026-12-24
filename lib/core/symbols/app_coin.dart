import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:flutter/widgets.dart';

/// Die Münze von FACT: goldene Scheibe mit dem Ausrufezeichen des Logos.
///
/// Überall dieselbe, ob in der Pille oben, an einem Betrag oder im Münzflug.
/// Schmuck und stumm wie jedes Zeichen, das Wort dazu sagt der Aufrufer.
class AppCoin extends StatelessWidget {
  /// Erzeugt sie mit [size] Punkten Durchmesser.
  const AppCoin({required this.size, super.key});

  /// Durchmesser der Scheibe. Die Kante darunter kommt dazu.
  final double size;

  /// Die Prägung.
  static const Color stampColor = Color(0xFF7A5C00);

  static const SymbolColors _stamp = SymbolColors(
    main: stampColor,
    // Die Scheibe des Zeichens malt hier der Verlauf.
    light: Color(0x00000000),
  );

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      // `linear-gradient(145deg,#FFE066,#F5C518)`, `screen-map.jsx:721`.
      gradient: const LinearGradient(
        begin: Alignment(-0.574, -0.819),
        end: Alignment(0.574, 0.819),
        colors: <Color>[Color(0xFFFFE066), Color(0xFFF5C518)],
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(color: const Color(0xFFC49A0A), offset: Offset(0, size / 11)),
      ],
    ),
    child: SymbolIcon(AppSymbols.coin, size: size, colors: _stamp),
  );
}
