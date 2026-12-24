/// Die eingeklappte Karte „Nächster Fakt“, P27c. `screen-map.jsx:5953-5980`,
/// der PWA-Stand steht in `docs/rebuild/p27-ballon-tipp.md`.
///
/// Ein Knopf rechts unten: Ballonkopf des nächsten Fakts, Entfernung, Pfeil
/// nach oben. „Bewusst als Knopf gestaltet (weiße Fläche, Pfeil nach oben),
/// damit er nicht wie ein Ballon auf der Karte wirkt“ (`:5957-5958`). Ein Tipp
/// klappt die Karte auf; was dann dort steht, entscheidet der Aufrufer
/// (`fact_collect_overlay.dart`).
///
/// ## Abweichungen von der Quelle
///
/// * **Nur die helle Fassung.** Die dunkle (`mapDark`) gibt es im Neubau
///   nicht, `mapDark` wird in der Quelle nie wahr (siehe
///   `MapTopChrome.isDark`).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:flutter/widgets.dart';

/// Die Pille selbst. Liest keinen Provider, wie [FactTeaserCard].
class FactNextPill extends StatelessWidget {
  /// Erzeugt die Pille.
  const FactNextPill({
    required this.style,
    required this.distance,
    required this.semanticLabel,
    required this.onTap,
    super.key,
  });

  /// `right: 12`, `screen-map.jsx:5963`.
  static const double rightInset = 12;

  /// `bottom: calc(max(24px, env(safe-area-inset-bottom, 0px)) + 74px)`,
  /// `:5963`. Vier Pixel höher als die aufgeklappte Karte.
  static double bottomOffsetFor(double safeAreaBottom) =>
      math.max(24, safeAreaBottom) + 74;

  /// `minHeight: 48`, `:5964`.
  static const double minHeight = 48;

  /// `size={34}` des Ballonkopfs, `:5975`.
  static const double headSize = 34;

  /// So hoch ist sie bei gewohnter Schrift: Kopf, Innenabstand und Rand.
  static const double usualHeight = headSize + 2 * 6 + 2 * 1.5;

  /// Dauer von `nfbPillIn`, `0.26s` (`:5972`).
  static const Duration popIn = Duration(milliseconds: 260);

  /// `rgba(255,253,249,0.96)`, die helle Fläche (`:5966`).
  static const Color background = Color.fromRGBO(255, 253, 249, 0.96);

  /// `#1A1208`, Schrift und Pfeil (`:5968`).
  static const Color foreground = Color(0xFF1A1208);

  /// `0 6px 18px rgba(0,0,0,0.22)`, `:5969`.
  static const BoxShadow shadow = BoxShadow(
    color: Color.fromRGBO(0, 0, 0, 0.22),
    offset: Offset(0, 6),
    blurRadius: 18,
  );

  /// `rgba(255,255,255,0.9)`, der Ring des Ballonkopfs (`ring` ist hier
  /// wahr, `:1986`).
  static const Color headRing = Color.fromRGBO(255, 255, 255, 0.9);

  /// Schlüssel des Ballonkopfs, für Maßprüfungen im Test.
  static const Key balloonHeadKey = ValueKey<String>('fact-next-pill-head');

  /// Schlüssel der Skalierung von `nfbPillIn`, für den Test.
  static const Key entranceKey = ValueKey<String>('fact-next-pill-entrance');

  /// Farbe und Zeichen des nächsten Fakts.
  final FactCategoryStyle style;

  /// Die fertig geschriebene Entfernung, `formatDist(d)`, oder leer.
  final String distance;

  /// `map.nfb.expand` mit eingesetzter Entfernung (`:5961`).
  final String semanticLabel;

  /// Klappt die Karte auf.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const BorderRadius radius = BorderRadius.all(Radius.circular(999));
    final Widget pill = Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: radius,
            boxShadow: <BoxShadow>[shadow],
          ),
          child: ClipRRect(
            borderRadius: radius,
            // `backdropFilter: 'blur(8px)'`, `:5970`.
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                constraints: const BoxConstraints(minHeight: minHeight),
                // `padding: '6px 12px 6px 7px'`, `:5964`.
                padding: const EdgeInsets.fromLTRB(7, 6, 12, 6),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: radius,
                  // `border: 1.5px solid ${cs.color}`, `:5967`.
                  border: Border.all(color: style.color, width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _balloonHead(),
                    // `gap: 8`.
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        distance,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        // `JetBrains Mono, 700, 13, letterSpacing .04em`.
                        style: FactTypography.mono.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 13 * 0.04,
                          color: foreground,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const CustomPaint(
                      size: Size(14, 14),
                      painter: _ChevronUpPainter(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // `.nfb-anim` fällt bei `prefers-reduced-motion: reduce` weg
    // (`index.html:84`).
    if (MediaQuery.disableAnimationsOf(context)) {
      return pill;
    }
    // `nfbPillIn`: `from { transform: scale(0.6); opacity: 0 }`
    // (`index.html:82`), `transformOrigin: '100% 100%'`.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: popIn,
      curve: FactTeaserCard.nfbCurve,
      builder: (BuildContext context, double t, Widget? child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(
          key: entranceKey,
          scale: 0.6 + 0.4 * t,
          alignment: Alignment.bottomRight,
          child: child,
        ),
      ),
      child: pill,
    );
  }

  /// `NFBBalloonHead` mit `size={34}` und Ring (`:1981-1991`, `:5975`).
  Widget _balloonHead() => Container(
    key: balloonHeadKey,
    width: headSize,
    height: headSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: style.color,
      border: Border.all(color: headRing, width: 2),
      boxShadow: <BoxShadow>[
        // `0 2px 0 ${dk}, 0 3px 8px rgba(0,0,0,0.18)`.
        BoxShadow(color: style.darkColor, offset: const Offset(0, 2)),
        const BoxShadow(
          color: FactTeaserPalette.headSoftShadow,
          offset: Offset(0, 3),
          blurRadius: 8,
        ),
      ],
    ),
    child: Text(
      style.emoji,
      // `Math.round(34 * 0.52)`, ohne Skalierung wie in der Karte.
      textScaler: TextScaler.noScaling,
      style: const TextStyle(fontSize: 18, height: 1),
    ),
  );
}

/// `<path d="M3 9l4-4 4 4"/>` in einem 14er-Feld, Strich 2, runde Enden.
class _ChevronUpPainter extends CustomPainter {
  const _ChevronUpPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / 14;
    final Path path = Path()
      ..moveTo(3 * s, 9 * s)
      ..lineTo(7 * s, 5 * s)
      ..lineTo(11 * s, 9 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = FactNextPill.foreground
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronUpPainter oldDelegate) => false;
}
