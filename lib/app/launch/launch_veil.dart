import 'dart:async';

import 'package:fact_app/app/launch/fact_glyph.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:flutter/widgets.dart';

/// Der Lade-Splash, der erste Flutter-Frame der App, P34.
///
/// ## Was die PWA tut
///
/// `02_Frontend/app/index.html:229-234` legt einen festen Splash über alles:
/// Grund `#15171A`, mittig die orange Kachel mit „!“. `316af1c` (23.10.2026,
/// „Startbildschirm blinkt beim ersten Start nicht mehr“) hat zwei Dinge
/// festgelegt, und beide gelten hier:
///
/// 1. **Kein Einblenden** (`index.html:179-180`). Vorher blendete sich der
///    Splash von unsichtbar ein; nach dem Startbild des Systems verschwand das
///    Logo dadurch kurz und kam wieder. Der Schleier steht deshalb ab seinem
///    ersten Frame voll da, mit derselben Kachel an derselben Stelle wie das
///    Startbild von Android und iOS (`launch_mark.png`, beide aus
///    `tool/generate_launcher_icon.py`).
/// 2. **Weicher Abgang** (`index.html:183-192`): der Grund wird in 0,45 s
///    durchsichtig, das Logo wächst auf 1,12 und verschwindet in 0,3 s.
///    Darunter steht der fertige erste Bildschirm. Mit „Bewegung reduzieren“
///    entfällt nur das Wachsen, das Ausblenden bleibt, genau wie in der
///    `@media (prefers-reduced-motion)`-Regel der Quelle.
///
/// ## Wie lange er steht
///
/// Die PWA wartet auf drei Dinge (`index.html:287-300`): React steht, 1200 ms
/// seit dem Start sind vorbei (`MIN_MS`), die Webschriften sind geladen. Hier
/// steht der erste Bildschirm mit dem ersten Frame, und die Schriften liegen
/// im Paket. Bleibt die Mindestzeit, gezählt ab dem Beginn von `bootstrap()`,
/// siehe [holdAfter]. Die Lade-Hinweise nach 8 und 60 s und der
/// Neu-laden-Knopf der Quelle gehören zum Babel-Lauf im Browser und fehlen
/// hier mit Absicht.
///
/// ## Warum über dem Router und nur aus `bootstrap()`
///
/// Der Schleier liegt im `builder` von `MaterialApp.router`, also über jedem
/// ersten Bildschirm, ob Startbildschirm oder Karte. `FactApp` setzt ihn nur,
/// wenn `bootstrap()` eine Haltezeit übergibt; Tests, die `FactApp` direkt
/// pumpen, sehen ihn nicht und müssen nicht auf ihn warten.
class LaunchVeil extends StatefulWidget {
  /// Erzeugt den Schleier über [child].
  const LaunchVeil({required this.hold, required this.child, super.key});

  /// Grund des Splashs, `#splash { background: #15171A }`
  /// (`index.html:174`). Gleich `fact_splash_background` in
  /// `android/app/src/main/res/values/colors.xml` und dem Grund von
  /// `ios/Runner/Base.lproj/LaunchScreen.storyboard`; ein Test vergleicht.
  static const Color background = Color(0xFF15171A);

  /// Kantenlänge der Kachel in logischen Pixeln, `lx, ly, size, r = cx - 32,
  /// top, 64, 19` in `make_brand_images.py:113`.
  static const double markExtent = 64;

  /// Schlagschatten der Kachel nach unten, `0 4px 0 #A82508`.
  static const double markShadowOffset = 4;

  /// Wie lange der Grund zum Durchsichtigwerden braucht,
  /// `transition: background-color 0.45s ease`.
  static const Duration leaveDuration = Duration(milliseconds: 450);

  /// Wie lange das Logo zum Verschwinden braucht, `opacity 0.3s ease`.
  static const Duration markFadeDuration = Duration(milliseconds: 300);

  /// Endgröße des Logos beim Abgang, `transform: scale(1.12)`.
  static const double markEndScale = 1.12;

  /// `MIN_MS = 1200` der Quelle.
  static const Duration minimumVisible = Duration(milliseconds: 1200);

  /// Untergrenze der Haltezeit nach dem ersten Frame.
  ///
  /// Länger als die 220 ms, mit denen sich `SplashPage` einschiebt: der
  /// Schleier geht erst, wenn der Bildschirm darunter steht, sonst sähe man
  /// beim Abgang ihn noch von unsichtbar einblenden. Das ist der zweite Weg zu
  /// genau dem Blinken, das `316af1c` behoben hat.
  static const Duration minimumHold = Duration(milliseconds: 250);

  /// Die Haltezeit, wenn seit dem Beginn von `bootstrap()` schon [elapsed]
  /// vergangen ist.
  static Duration holdAfter(Duration elapsed) {
    final Duration rest = minimumVisible - elapsed;
    return rest > minimumHold ? rest : minimumHold;
  }

  /// Wie lange der Schleier ab seinem ersten Frame voll steht.
  final Duration hold;

  /// Der Inhalt darunter, die ganze App.
  final Widget child;

  @override
  State<LaunchVeil> createState() => _LaunchVeilState();
}

enum _Phase { holding, leaving, gone }

class _LaunchVeilState extends State<LaunchVeil>
    with SingleTickerProviderStateMixin {
  late final AnimationController _leave = AnimationController(
    duration: LaunchVeil.leaveDuration,
    vsync: this,
  )..addStatusListener(_onStatus);
  Timer? _holdTimer;
  _Phase _phase = _Phase.holding;

  // `ease` und `cubic-bezier(0.2, 0, 0, 1)` aus `index.html:186-188`.
  static const Curve _markGrowth = Cubic(0.2, 0, 0, 1);
  static final Curve _markFade = Interval(
    0,
    LaunchVeil.markFadeDuration.inMicroseconds /
        LaunchVeil.leaveDuration.inMicroseconds,
    curve: Curves.ease,
  );

  @override
  void initState() {
    super.initState();
    _holdTimer = Timer(widget.hold, _startLeaving);
  }

  void _startLeaving() {
    if (!mounted) {
      return;
    }
    setState(() => _phase = _Phase.leaving);
    // Das Ende meldet der Status-Hörer; das `TickerFuture` interessiert nicht
    // und scheitert nur, wenn das Widget vorher entsorgt wird.
    unawaited(_leave.forward());
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _phase = _Phase.gone);
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.topLeft,
      children: <Widget>[
        // Immer an erster Stelle, damit der Inhalt seinen Zustand behält,
        // wenn der Schleier geht.
        widget.child,
        if (_phase != _Phase.gone)
          Positioned.fill(
            // Solange er steht, schluckt er jeden Tipp, wie der Splash der
            // Quelle mit `z-index: 9999`. Im Abgang lässt er durch,
            // `pointer-events: none` in `#splash.is-leaving`.
            child: IgnorePointer(
              ignoring: _phase == _Phase.leaving,
              child: AbsorbPointer(
                // Für Bildschirmleser gibt es nichts zu sagen: das Logo ist
                // Schmuck, der Bildschirm darunter steht schon.
                child: ExcludeSemantics(
                  child: AnimatedBuilder(
                    animation: _leave,
                    builder: (context, _) =>
                        _veil(_leave.value, reduceMotion: reduceMotion),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _veil(double t, {required bool reduceMotion}) {
    final double markScale = reduceMotion
        ? 1
        : 1 + (LaunchVeil.markEndScale - 1) * _markGrowth.transform(t);
    return ColoredBox(
      color: LaunchVeil.background.withValues(
        alpha: 1 - Curves.ease.transform(t),
      ),
      child: Center(
        child: Opacity(
          opacity: 1 - _markFade.transform(t),
          child: Transform.scale(scale: markScale, child: const LaunchMark()),
        ),
      ),
    );
  }
}

/// Die Kachel mit „!“ und Schlagschatten, 64 x 64 logische Pixel.
///
/// Gezeichnet wie `draw_mark()` in `make_brand_images.py:111-125`, aber nur
/// die Kachel, ohne Schriftzug: das native Startbild hat ihn nicht, siehe den
/// Kopf von `tool/generate_launcher_icon.py`. Der Schatten liegt außerhalb der
/// Layoutgröße, so steht die Mitte der Kachel in der Mitte des Bildschirms,
/// genau wie im System-Startbild.
class LaunchMark extends StatelessWidget {
  /// Erzeugt die Marke.
  const LaunchMark({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size.square(LaunchVeil.markExtent),
      painter: _LaunchMarkPainter(),
    );
  }
}

class _LaunchMarkPainter extends CustomPainter {
  const _LaunchMarkPainter();

  static const Color _shadow = Color(0xFFA82508);
  static const List<Color> _gradient = <Color>[
    Color(0xFFFF6B3D),
    Color(0xFFE8380D),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double extent = size.width;
    final Radius radius = Radius.circular(
      extent * factGlyphTileRadius / factGlyphTileExtent,
    );
    final Rect tile = Offset.zero & Size.square(extent);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        tile.shift(const Offset(0, LaunchVeil.markShadowOffset)),
        radius,
      ),
      Paint()..color = _shadow,
    );
    // 145 Grad wie `gradient()` in `make_brand_images.py:56-67` und
    // `FactWordmark`.
    final ends = cssLinearGradientEnds(angleDegrees: 145, box: tile.size);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(tile, radius),
        Paint()
          ..shader = LinearGradient(
            begin: ends.begin,
            end: ends.end,
            colors: _gradient,
          ).createShader(tile),
      )
      ..drawPath(
        factGlyphPath(tileExtent: extent),
        Paint()..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_LaunchMarkPainter oldDelegate) => false;
}
