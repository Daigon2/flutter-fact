import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Die Marken-Blase über dem Schnitzeljagd-Assistenten, `ChalBubble` in
/// `02_Frontend/app/screen-challenge.jsx:964-1041`.
///
/// ## Der Zähler steht auf zwei
///
/// Einstellen, dann Startpunkt. Mit dem Schalter `rally` (P126) steht davor die
/// Frage „Alleine oder mit Freunden?“, und es sind drei wie in der Quelle
/// (`:1634`).
///
/// ## Was von der Quelle fehlt
///
/// Der `kicker` (`:1001-1007`), die kleine Zeile über dem Titel. Der Assistent
/// setzt ihn nicht, damit ist in der Quelle auch `marginTop` des Titels 0
/// (`:1010`). Ein Parameter, den der einzige Aufrufer nie füllt, wäre hier
/// ungeprüfter Code. Der Zurück-Knopf (`:989-1000`) steht unter der Blase, dort
/// ist er auch bei großer Schrift 48 Pixel hoch.
class ChallengeBubble extends StatelessWidget {
  /// Erzeugt die Blase.
  const ChallengeBubble({
    required this.title,
    required this.subtitle,
    required this.step,
    this.totalSteps = defaultTotalSteps,
    super.key,
  });

  /// Siehe den Klassenkopf.
  static const int defaultTotalSteps = 2;

  /// `margin: '8px 16px 0'`, `:967`.
  static const EdgeInsets margin = EdgeInsets.only(left: 16, top: 8, right: 16);

  /// `borderRadius: 22`, `:967`.
  static const double cornerRadius = 22;

  /// `padding: '16px 18px 18px'`, `:970`.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(18, 16, 18, 18);

  /// `0 12px 28px rgba(168,37,8,0.32)`, `:971`.
  ///
  /// Als Literal und **nicht** als [FactColors.stampGlow]: die Quelle schreibt
  /// hier eine feste Farbe statt `var(--stamp-glow)`, und das Token trägt
  /// einen anderen Ton (`rgba(232,56,13,…)`). Das Rätsel-Sheet nimmt an
  /// derselben Stelle das Token, weil es dort `var(--stamp-glow)` heißt.
  static const Color shadowColor = Color.fromRGBO(168, 37, 8, 0.32);

  /// `inset 0 1px 0 rgba(255,255,255,0.12)`, `:971`.
  ///
  /// `BoxShadow` kann kein `inset`; ohne Weichzeichner und um ein Pixel nach
  /// unten versetzt ist das genau eine ein Pixel hohe Lichtkante oben innen.
  static const Color innerHighlight = Color.fromRGBO(255, 255, 255, 0.12);

  /// Die drei Zierkreise als `[links, oben, Größe]`, `:974`.
  ///
  /// Die ersten beiden Werte sind Prozent der Blasenfläche, der dritte ist
  /// absolut. Deshalb werden sie unten in einem `LayoutBuilder` ausgewertet.
  static const List<(double left, double top, double size)> decorCircles =
      <(double, double, double)>[
        (0.88, 0.08, 36),
        (0.92, 0.60, 22),
        (0.78, 0.88, 14),
      ];

  /// `background: 'rgba(255,255,255,0.14)'` an den Zierkreisen, `:978`.
  static const Color decorCircleColor = Color.fromRGBO(255, 255, 255, 0.14);

  /// `top: -40`, `right: -30`, `width/height: 140` am Schimmer, `:982`.
  static const double glowTop = -40;

  /// Siehe [glowTop].
  static const double glowRight = -30;

  /// Siehe [glowTop].
  static const double glowSize = 140;

  /// `rgba(255,224,102,0.30)` im Schimmer, `:984`.
  static const Color glowColor = Color.fromRGBO(255, 224, 102, 0.30);

  /// `textShadow: '0 2px 0 rgba(120,20,2,0.4)'` am Titel, `:1014`.
  static const Shadow titleShadow = Shadow(
    color: Color.fromRGBO(120, 20, 2, 0.4),
    offset: Offset(0, 2),
  );

  /// Die Quelle setzt `rgba(255,255,255,0.7)` am Zähler, `:1019`. Hier
  /// deckendes Weiß (P67): die kleine Schrift maß mit 70 Prozent auf
  /// dem Rot hinter ihr (`#DB340C`) 2,9 : 1, deckend 4,7.
  static const Color counterColor = Color(0xFFFFFFFF);

  /// Die Quelle setzt `rgba(255,255,255,0.88)` an der Unterzeile, `:1024`.
  /// Hier deckendes Weiß (P68, E-198): die Unterzeile reicht in den Verlauf
  /// hinein, und mit 88 Prozent maß die 13 Pixel große Schrift dort auf
  /// `#DC350C` 3,86 : 1.
  static const Color subtitleColor = Color(0xFFFFFFFF);

  /// `#FFE066` an einem erledigten Fortschrittsbalken, `:1033`.
  static const Color progressDoneColor = Color(0xFFFFE066);

  /// `rgba(255,255,255,0.25)` an einem offenen Balken, `:1033`.
  static const Color progressOpenColor = Color.fromRGBO(255, 255, 255, 0.25);

  /// `height: 3`, `gap: 5`, `marginTop: 14` an der Fortschrittszeile,
  /// `:1029-1032`.
  static const double progressHeight = 3;

  /// Siehe [progressHeight].
  static const double progressGap = 5;

  /// Siehe [progressHeight].
  static const double progressTopSpacing = 14;

  /// Der Zähler „1/3", für Tests.
  static const Key counterKey = Key('challenge-bubble-counter');

  /// Die Fortschrittszeile, für Tests.
  static const Key progressKey = Key('challenge-bubble-progress');

  /// Der Titel, `:1011-1015`.
  final String title;

  /// Die Unterzeile, `:1023-1027`. Sie sagt, was der aktuelle Schritt fragt.
  final String subtitle;

  /// Der laufende Schritt, einsbasiert.
  final int step;

  /// Wie viele Positionen der Zähler zeigt. Bei einer gibt es nichts zu
  /// zählen, dann fehlen Zähler und Balken.
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: DecoratedBox(
        // Der Schlagschatten liegt außerhalb der Beschneidung: `overflow:
        // hidden` in CSS beschneidet Kinder, keinen Schatten.
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: shadowColor,
              offset: Offset(0, 12),
              blurRadius: 28,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(cornerRadius)),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) =>
                            _backdrop(context, constraints.biggest),
                  ),
                ),
              ),
              Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _titleRow(),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        subtitle,
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 13,
                          color: subtitleColor,
                        ),
                      ),
                    ),
                    if (totalSteps > 1) _progress(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Verlauf, Zierkreise, Schimmer und Lichtkante, `:966-986`.
  Widget _backdrop(BuildContext context, Size box) {
    final FactColors colors = context.factColors;
    // `linear-gradient(135deg, var(--stamp-deep) 0%, var(--stamp) 60%,
    // var(--primary-lt) 110%)`, `:969`.
    final ({Alignment begin, Alignment end}) ends = cssLinearGradientEnds(
      angleDegrees: 135,
      box: box,
    );

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: ends.begin,
                end: ends.end,
                colors: <Color>[
                  colors.redDark,
                  colors.red,
                  // Der dritte Stop liegt bei 110 Prozent, also außerhalb der
                  // Fläche. Flutters `stops` reichen nur bis 1, deshalb die
                  // Farbe am sichtbaren Ende: (100 − 60) / (110 − 60) = 0,8
                  // des Wegs. Ein auf 1,0 gekürzter Stop wäre zu hell.
                  Color.lerp(colors.red, colors.redLight, 0.8)!,
                ],
                stops: const <double>[0, 0.6, 1],
              ),
            ),
          ),
        ),
        for (final (double left, double top, double size) in decorCircles)
          Positioned(
            left: box.width * left,
            top: box.height * top,
            width: size,
            height: size,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: decorCircleColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        Positioned(
          top: glowTop,
          right: glowRight,
          width: glowSize,
          height: glowSize,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                // `radial-gradient(circle, …)` ohne Ausdehnung heißt in CSS
                // `farthest-corner`, auf einer quadratischen Fläche also
                // `√2/2` der Kantenlänge.
                radius: math.sqrt2 / 2,
                colors: <Color>[
                  glowColor,
                  // CSS interpoliert vormultipliziert, Flutter nicht: gegen
                  // durchsichtiges Schwarz entstünde ein grauer Ring.
                  Color.fromRGBO(255, 224, 102, 0),
                ],
                stops: <double>[0, 0.7],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 1,
          child: const ColoredBox(color: innerHighlight),
        ),
      ],
    );
  }

  /// Titel und Zähler, `:1010-1022`. Passen sie bei größter Schrift nicht
  /// nebeneinander, steht der Zähler darunter statt mitten im Wort zu brechen.
  Widget _titleRow() {
    final TextStyle titleStyle = FactTypography.displayTitle.copyWith(
      fontSize: 28,
      height: 1.05,
      letterSpacing: FactTypography.displayTracking(28),
      color: const Color(0xFFFFFFFF),
      shadows: const <Shadow>[titleShadow],
    );
    final TextStyle counterStyle = FactTypography.mono.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: counterColor,
    );
    final Widget titleText = WholeWordText(title, style: titleStyle);
    if (totalSteps <= 1) {
      return titleText;
    }
    final Widget counter = Text(
      key: counterKey,
      '$step/$totalSteps',
      style: counterStyle,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 10;
        final double needed =
            longestWordWidth(context, title, titleStyle) +
            gap +
            longestWordWidth(context, '$step/$totalSteps', counterStyle);
        return needed > constraints.maxWidth
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[titleText, counter],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: gap,
                children: <Widget>[
                  Flexible(child: titleText),
                  counter,
                ],
              );
      },
    );
  }

  /// `:1028-1038`.
  Widget _progress() {
    return Padding(
      key: progressKey,
      padding: const EdgeInsets.only(top: progressTopSpacing),
      child: Row(
        children: <Widget>[
          for (int index = 0; index < totalSteps; index++) ...<Widget>[
            if (index > 0) const SizedBox(width: progressGap),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: index < step ? progressDoneColor : progressOpenColor,
                  borderRadius: const BorderRadius.all(Radius.circular(999)),
                  // `boxShadow: '0 0 8px rgba(255,224,102,0.6)'`, nur am
                  // erledigten Balken, `:1034`.
                  boxShadow: index < step
                      ? const <BoxShadow>[
                          BoxShadow(
                            color: Color.fromRGBO(255, 224, 102, 0.6),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                child: const SizedBox(height: progressHeight),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
