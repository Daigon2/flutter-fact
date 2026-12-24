part of 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';

/// Was der Kompass-Knopf zeigt und tut, `screen-map.jsx:4989-4991`, `:5116-5137`.
enum MapCompassSymbol {
  /// Fadenkreuz: die Karte steht nicht bei dir, der Tipp holt zurück.
  recenter('map.myLocation', 22),

  /// Kompassnadel: Norden oben, sie dreht mit der Karte. Der Tipp lässt die
  /// Karte mit der Blickrichtung drehen.
  needle('map.compass.toHeading', 24),

  /// Navigationspfeil: die Karte dreht mit. Der Tipp stellt Norden nach oben.
  heading('map.compass.toNorth', 22);

  const MapCompassSymbol(this.labelKey, this.size);

  /// Schlüssel der Beschriftung (`translations.jsx:147-149`).
  final String labelKey;

  /// Kantenlänge des gezeichneten Symbols.
  final double size;
}

/// Zeichnet ein [MapCompassSymbol] im Raster 24 × 24 der Quelle.
@visibleForTesting
class MapCompassSymbolPainter extends CustomPainter {
  /// Erzeugt den Zeichner.
  const MapCompassSymbolPainter({required this.symbol, required this.ink});

  /// Welches Symbol.
  final MapCompassSymbol symbol;

  /// Farbe des Fadenkreuzes, `#F5F0E8` dunkel, `#1A1208` hell.
  final Color ink;

  static const Color _red = Color(0xFFE8380D);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24);
    const Offset middle = Offset(12, 12);
    switch (symbol) {
      case MapCompassSymbol.recenter:
        final Paint line = Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas
          ..drawCircle(middle, 6.5, line)
          ..drawCircle(middle, 1.8, Paint()..color = _red)
          ..drawLine(const Offset(12, 2.5), const Offset(12, 5.5), line)
          ..drawLine(const Offset(12, 18.5), const Offset(12, 21.5), line)
          ..drawLine(const Offset(2.5, 12), const Offset(5.5, 12), line)
          ..drawLine(const Offset(18.5, 12), const Offset(21.5, 12), line);
      case MapCompassSymbol.needle:
        canvas
          ..drawPath(
            Path()
              ..moveTo(12, 2.5)
              ..lineTo(16.2, 12)
              ..lineTo(7.8, 12)
              ..close(),
            Paint()..color = _red,
          )
          ..drawPath(
            Path()
              ..moveTo(12, 21.5)
              ..lineTo(7.8, 12)
              ..lineTo(16.2, 12)
              ..close(),
            Paint()..color = const Color(0xFFA79F95),
          )
          ..drawCircle(middle, 1.7, Paint()..color = const Color(0xFFFFFFFF));
      case MapCompassSymbol.heading:
        final Path arrow = Path()
          ..moveTo(12, 3)
          ..lineTo(19.5, 20.5)
          ..lineTo(12, 16.5)
          ..lineTo(4.5, 20.5)
          ..close();
        canvas
          ..drawPath(arrow, Paint()..color = _red)
          ..drawPath(
            arrow,
            Paint()
              ..color = const Color(0xFFB82E0A)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..strokeJoin = StrokeJoin.round,
          );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MapCompassSymbolPainter old) =>
      old.symbol != symbol || old.ink != ink;
}

/// Der Kompass-Knopf, `screen-map.jsx:3152-3199`. Trägt den Anker `compass`.
@visibleForTesting
class MapCompassButton extends StatelessWidget {
  /// Erzeugt den Kompass-Knopf.
  const MapCompassButton({
    required this.palette,
    required this.symbol,
    required this.bearingDegrees,
    required this.isDead,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  /// Das gezeichnete Symbol, für Maßtests.
  static const Key symbolKey = Key('map-compass-symbol');

  /// Farben der aktiven Fassung.
  final MapChromePalette palette;

  /// Welches Symbol gerade gilt.
  final MapCompassSymbol symbol;

  /// Blickrichtung der Karte in Grad; die Nadel dreht dagegen.
  final double bearingDegrees;

  /// Ob der Gerätekompass stumm ist.
  final bool isDead;

  /// Beschriftung für die Sprachausgabe, `title` in der Quelle (`:3189`).
  final String tooltip;

  /// Kurzer Tipp.
  final VoidCallback? onTap;

  /// Unsichtbarer Rand um die 44er Kachel (J46, P57): die Tippfläche misst
  /// 48, wie Android verlangt. Der Rand liegt oben und unten je 2 Pixel,
  /// links 4 und rechts keiner: rechts endet die Spalte, ein Rand dort läge
  /// außerhalb und nähme keinen Tipp an. `MapTopRightColumn` zieht den
  /// oberen Rand vom Abstand darüber ab, so bleibt die sichtbare Kachel genau
  /// dort, wo die Quelle sie hat (Oberkante 148, rechte Kante am Seitenrand).
  /// Der Anker `compass` sitzt auf der sichtbaren Kachel, damit Tutorial und
  /// Tests sie und nicht den Rand sehen.
  static const double tapInset = 2;

  /// Der Erkenner entsteht nur, wenn es einen Rückruf gibt.
  ///
  /// `RawGestureDetector` leitet seine Semantik-Aktionen aus den vorhandenen
  /// Erkennern ab und nicht aus deren Rückrufen
  /// (`flutter/lib/src/widgets/gesture_detector.dart:1711-1727`). Ohne die
  /// Bedingung böte die Sprachausgabe eine Bedienung an, die nichts tut;
  /// zugesichert in `map_top_chrome_test.dart`. Den langen Druck gibt es seit
  /// P26d nicht mehr, die PWA hat ihn abgeschafft.
  Map<Type, GestureRecognizerFactory> _gestures() {
    return <Type, GestureRecognizerFactory>{
      if (onTap != null)
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (recognizer) => recognizer.onTap = onTap,
            ),
    };
  }

  @override
  Widget build(BuildContext context) {
    Widget drawn = CustomPaint(
      key: symbolKey,
      size: Size.square(symbol.size),
      painter: MapCompassSymbolPainter(symbol: symbol, ink: palette.text),
    );
    if (symbol == MapCompassSymbol.needle) {
      // `rotate(${-map.getBearing()}deg)`, `:1792`: Rot zeigt nach Norden.
      drawn = Transform.rotate(
        angle: -bearingDegrees * math.pi / 180,
        child: drawn,
      );
    }
    if (isDead) {
      // `filter: grayscale(1)`, `:3192`. Die Koeffizienten sind die der
      // CSS-Filter-Spezifikation (Rec. 709).
      drawn = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0, 0, 0, 1, 0, //
        ]),
        child: drawn,
      );
    }

    return Semantics(
      container: true,
      button: true,
      label: tooltip,
      child: KeyTap(
        onTap: onTap,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: _gestures(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              2 * tapInset,
              tapInset,
              0,
              tapInset,
            ),
            child: AnchorTarget(
              anchorId: DiscoveryAnchors.compass,
              child: Opacity(
                // `opacity: compassDead ? 0.55 : 1`, `:3190`.
                opacity: isDead ? 0.55 : 1,
                child: _Blurred(
                  // 44x44, `borderRadius: 14`, `btnStyle` in `:3027`.
                  radius: 14,
                  sigma: _blurStrong,
                  background: palette.background,
                  border: palette.border,
                  size: const Size.square(MapTopChrome.compassSize),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: <Widget>[
                      drawn,
                      if (isDead)
                        Positioned(
                          // `top: 3, right: 5`, 8x8, `:3195`.
                          top: 3,
                          right: 5,
                          child: MapNotificationDot(
                            size: 8,
                            // `boxShadow: '0 0 0 2px ' + pill.bg`, `:3196`.
                            ringWidth: 2,
                            ringColor: palette.background,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
