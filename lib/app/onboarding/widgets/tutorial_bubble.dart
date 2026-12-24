import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_palette.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_spotlight.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/card_with_action.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Wie lange die Blase einblendet, `.38s` (`screen-tour.jsx:360`).
const Duration tutorialBubbleIn = Duration(milliseconds: 380);

/// Die Sprechblase am Loch, `screen-tour.jsx:354-416`.
///
/// Anzeige, Titel, Text, Punktreihe, Überspringen und Weiter. Ein Tipp auf
/// die Blase selbst schaltet **nicht** weiter (`e.stopPropagation()`,
/// `:355`); dafür sorgt der innere `GestureDetector`, der in der Gestenarena
/// gegen den äußeren des Overlays gewinnt.
///
/// ## Große Schrift
///
/// Die Quelle hat eine Zeile für Punkte und Knöpfe und eine Blase ohne
/// Höhengrenze. Bei Schriftgröße 2,0 und 320 Punkten Breite passt weder das
/// eine noch das andere: die Knöpfe brechen hier in eine zweite Zeile um
/// (`Wrap`), und die Blase scrollt in sich, wenn sie höher wird als
/// [TutorialBubbleLayout.maxHeight].
class TutorialBubble extends StatelessWidget {
  /// Erzeugt die Blase.
  const TutorialBubble({
    required this.layout,
    required this.stepId,
    required this.stepLabel,
    required this.title,
    required this.body,
    required this.stepCount,
    required this.stepIndex,
    required this.isLast,
    required this.skipLabel,
    required this.nextLabel,
    required this.onSkip,
    required this.onNext,
    required this.reduceMotion,
    super.key,
  });

  /// Kennung der Blase, für Tests.
  static const Key bubbleKey = Key('tour-bubble');

  /// Kennung des Überspringen-Knopfs, für Tests.
  static const Key skipKey = Key('tour-skip');

  /// Kennung des Weiter-Knopfs, für Tests.
  static const Key nextKey = Key('tour-next');

  /// Die Lage.
  final TutorialBubbleLayout layout;

  /// Die Kennung des Schritts; neue Kennung, neues Einblenden.
  final String stepId;

  /// „1 von 4“, schon gefüllt.
  final String stepLabel;

  /// Die Überschrift.
  final String title;

  /// Der Text.
  final String body;

  /// Anzahl der Schritte, für die Punktreihe.
  final int stepCount;

  /// Der laufende Schritt ab 0.
  final int stepIndex;

  /// Ob das der letzte Schritt ist: dann kein Überspringen und „Los geht’s“.
  final bool isLast;

  /// `tour.skip`.
  final String skipLabel;

  /// `tour.v3.next` oder `tour.v3.done`.
  final String nextLabel;

  /// Überspringen.
  final VoidCallback onSkip;

  /// Weiter oder Fertig.
  final VoidCallback onNext;

  /// „Bewegung reduzieren“.
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final bool? below = layout.below;
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    Widget bubble = Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: layout.maxHeight),
          child: DecoratedBox(
            key: bubbleKey,
            decoration: const BoxDecoration(
              color: TutorialPalette.bubble,
              borderRadius: BorderRadius.all(Radius.circular(20)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: TutorialPalette.bubbleShadowFar,
                  offset: Offset(0, 18),
                  blurRadius: 48,
                ),
                BoxShadow(
                  color: TutorialPalette.bubbleShadowNear,
                  offset: Offset(0, 2),
                  blurRadius: 6,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                // „Weiter“ bleibt stehen, der Text darüber rollt (E-620). Bei
                // großer Schrift rollt „Überspringen“ mit, und die Punkte
                // fallen weg, „1 von 4“ steht schon oben (E-623): zusammen
                // nähmen sie der Erklärung den ganzen Platz.
                child: CardWithAction(
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _content(),
                      if (isLarge && !isLast)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _skipButton(),
                        ),
                    ],
                  ),
                  action: isLarge ? _largeNext() : _controls(),
                ),
              ),
            ),
          ),
        ),
        if (below != null && layout.notchX != null)
          Positioned(
            left: layout.notchX! - 8,
            top: below ? -7 : null,
            bottom: below ? null : -7,
            child: Transform.rotate(
              angle: 0.785398, // 45 Grad, `rotate(45deg)` (`:366`).
              child: const SizedBox(
                width: 16,
                height: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: TutorialPalette.bubble,
                    borderRadius: BorderRadius.all(Radius.circular(3)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    if (!reduceMotion) {
      // `tour-bubble-in-down` und `-up`: 8 Punkte Weg und Einblenden
      // (`index.html:90`, `:137`). Unter dem Loch kommt sie von oben, darüber
      // von unten.
      final double from = below == false ? 8 : -8;
      bubble = TweenAnimationBuilder<double>(
        key: ValueKey<String>('bubble-in-$stepId'),
        tween: Tween<double>(begin: 0, end: 1),
        duration: tutorialBubbleIn,
        curve: tutorialEase,
        builder: (BuildContext context, double t, Widget? child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, from * (1 - t)),
            child: child,
          ),
        ),
        child: bubble,
      );
    }

    // Ein Tipp auf die Blase bleibt in der Blase.
    bubble = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: bubble,
    );

    final double? top = layout.top;
    final double? bottom = layout.bottom;
    if (top == null && bottom == null) {
      return Positioned(
        left: layout.left,
        width: layout.width,
        top: 0,
        bottom: 0,
        child: Center(child: bubble),
      );
    }
    return Positioned(
      left: layout.left,
      width: layout.width,
      top: top,
      bottom: bottom,
      child: bubble,
    );
  }

  Widget _content() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        WholeWordText(
          stepLabel.toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: TutorialPalette.stepLabel,
            letterSpacing: 11 * 0.08,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: WholeWordText(
            title,
            style: const TextStyle(
              fontFamily: FactFont.display,
              fontWeight: FontWeight.w900,
              fontSize: 20,
              height: 1.18,
              letterSpacing: -0.2,
              color: TutorialPalette.title,
            ),
          ),
        ),
        const SizedBox(height: 6),
        WholeWordText(
          body,
          style: const TextStyle(
            fontFamily: FactFont.body,
            fontWeight: FontWeight.w500,
            fontSize: 15,
            height: 1.45,
            color: TutorialPalette.body,
          ),
        ),
      ],
    );
  }

  Widget _skipButton() => TextButton(
    key: skipKey,
    onPressed: onSkip,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      foregroundColor: TutorialPalette.skip,
      textStyle: const TextStyle(
        fontFamily: FactFont.body,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
    child: KeepWordsWhole(child: Text(skipLabel)),
  );

  Widget _largeNext() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Align(
      alignment: AlignmentDirectional.centerEnd,
      child: _NextButton(label: nextLabel, onPressed: onNext),
    ),
  );

  /// Punkte, „Überspringen“ und „Weiter“.
  Widget _controls() {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: <Widget>[
          _Dots(
            count: stepCount,
            current: stepIndex,
            reduceMotion: reduceMotion,
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: <Widget>[
              if (!isLast) _skipButton(),
              _NextButton(label: nextLabel, onPressed: onNext),
            ],
          ),
        ],
      ),
    );
  }
}

/// Der Weiter-Knopf, `:405-413`. Bekommt bei jedem Schritt den Fokus
/// (`:268-272`); das `autofocus` greift, weil die Blase je Schritt neu
/// entsteht.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(999)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: TutorialPalette.accentDark, offset: Offset(0, 3)),
        ],
      ),
      child: FilledButton(
        key: TutorialBubble.nextKey,
        autofocus: true,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: TutorialPalette.accent,
          foregroundColor: Colors.white,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontFamily: FactFont.display,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

/// Die Punktreihe, `:383-392`.
class _Dots extends StatelessWidget {
  const _Dots({
    required this.count,
    required this.current,
    required this.reduceMotion,
  });

  final int count;
  final int current;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < count; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 6),
            AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              width: i == current ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == current
                    ? TutorialPalette.accent
                    : TutorialPalette.inactiveDot,
                borderRadius: const BorderRadius.all(Radius.circular(3)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
