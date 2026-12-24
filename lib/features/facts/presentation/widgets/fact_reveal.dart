import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbol_colors.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/cited_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Blatt nach dem Sammeln in der Akte, `screen-fact.jsx:768-872` (P123).
///
/// Es fährt von unten herein, zeigt den Fakt und den Lohn und geht nur auf
/// einen Tipp wieder zu (E13). Bei reduzierter Bewegung steht es sofort da.
class FactReveal extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const FactReveal({
    required this.look,
    required this.categoryName,
    required this.colors,
    required this.content,
    required this.reward,
    required this.onClosed,
    super.key,
  });

  /// Der Knopf „Weiter“.
  static const Key continueKey = Key('fact-reveal-continue');

  /// Die beiden Lohnfelder.
  static const Key rewardKey = Key('fact-reveal-reward');

  /// `factRevealSlideUp 0.55s`.
  static const Duration slideIn = Duration(milliseconds: 550);

  /// `factRevealSlideDown 0.45s`.
  static const Duration slideOut = Duration(milliseconds: 450);

  /// `rewardPop 0.5s … 0.4s both`.
  static const Duration popDuration = Duration(milliseconds: 500);

  /// Ab wann der Lohn aufspringt.
  static const Duration popDelay = Duration(milliseconds: 400);

  /// So viele Zeichen des ersten Absatzes stehen da.
  static const int snippetLength = 130;

  /// Farbe und Zeichen der Kategorie.
  final FactCategory look;

  /// Ihr Name.
  final String categoryName;

  /// Der Verlauf des Fakts, mindestens zwei Farben.
  final List<Color> colors;

  /// Titel, Ort und Text in der gezeigten Sprache.
  final FactText content;

  /// Der gebuchte Lohn, `null` ohne Coins (P117).
  final FactCollectReward? reward;

  /// Das Blatt ist ganz weg.
  final VoidCallback onClosed;

  @override
  ConsumerState<FactReveal> createState() => _FactRevealState();
}

class _FactRevealState extends ConsumerState<FactReveal>
    with TickerProviderStateMixin {
  late final AnimationController _slide;
  late final AnimationController _pop;
  bool _started = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(
      vsync: this,
      duration: FactReveal.slideIn,
      reverseDuration: FactReveal.slideOut,
    );
    _pop = AnimationController(
      vsync: this,
      duration: FactReveal.popDelay + FactReveal.popDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _slide.value = 1;
      _pop.value = 1;
    } else if (!_started) {
      unawaited(_slide.forward());
      unawaited(_pop.forward());
    }
    _started = true;
  }

  @override
  void dispose() {
    _slide.dispose();
    _pop.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_leaving) {
      return;
    }
    _leaving = true;
    if (!MediaQuery.disableAnimationsOf(context)) {
      try {
        await _slide.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted) {
      widget.onClosed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return AnimatedBuilder(
      animation: _slide,
      // Beim Hinausfahren läuft der Wert von 1 nach 0, die Kurve der Quelle
      // von 0 nach 1. `flipped` macht daraus dieselbe Bewegung.
      builder: (BuildContext context, Widget? child) => FractionalTranslation(
        translation: Offset(
          0,
          1.05 *
              (1 -
                  (_leaving
                      ? const Cubic(
                          0.55,
                          0,
                          0.8,
                          1,
                        ).flipped.transform(_slide.value)
                      : const Cubic(
                          0.2,
                          1.05,
                          0.4,
                          1,
                        ).transform(_slide.value))),
        ),
        child: child,
      ),
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: strings.text('fact.discovered'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => unawaited(_close()),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) =>
                _surface(context, box.biggest, strings),
          ),
        ),
      ),
    );
  }

  Widget _surface(BuildContext context, Size box, AppStrings strings) {
    final ({Alignment begin, Alignment end}) ends = cssLinearGradientEnds(
      angleDegrees: 170,
      box: box,
    );
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: ends.begin,
          end: ends.end,
          colors: widget.colors,
        ),
      ),
      child: Stack(
        children: <Widget>[
          // Der Schein in der Farbe der Kategorie, `height: 220`.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topCenter,
                  radius: 1,
                  colors: <Color>[
                    widget.look.color.withAlpha(0x40),
                    widget.look.color.withAlpha(0),
                  ],
                  stops: const <double>[0, 0.7],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              28,
              safe.top + 24,
              28,
              safe.bottom + 40,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (box.height - safe.vertical - 64).clamp(
                  0,
                  double.infinity,
                ),
                minWidth: double.infinity,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _content(context, strings),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, AppStrings strings) {
    final String place = (widget.content.place ?? '').trim();
    final String snippet = factRevealSnippet(widget.content.body);
    final FactCollectReward? reward = widget.reward;
    final double symbolSize = math.min(
      MediaQuery.textScalerOf(context).scale(28),
      48,
    );
    return <Widget>[
      if (place.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(bottom: 28),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.08),
            border: Border.all(
              color: const Color.fromRGBO(255, 255, 255, 0.14),
            ),
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          child: SymbolText(
            AppSymbols.pin,
            place.toUpperCase(),
            textAlign: TextAlign.center,
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              letterSpacing: 0.3,
              color: const Color.fromRGBO(255, 255, 255, 0.7),
            ),
          ),
        ),
      _emblem(),
      const SizedBox(height: 24),
      WholeWordText(
        widget.categoryName.toUpperCase(),
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(
          fontSize: 11,
          letterSpacing: 1.2,
          color: readableInkOn(widget.look.color, grounds: widget.colors),
        ),
      ),
      const SizedBox(height: 10),
      Semantics(
        header: true,
        child: WholeWordText(
          widget.content.title ?? '',
          textAlign: TextAlign.center,
          style: FactTypography.emphasis.copyWith(
            fontSize: 26,
            height: 1.25,
            color: Colors.white,
            shadows: const <Shadow>[
              Shadow(
                color: Color.fromRGBO(0, 0, 0, 0.4),
                offset: Offset(0, 2),
                blurRadius: 12,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      Container(
        width: 48,
        height: 2,
        decoration: BoxDecoration(
          color: widget.look.color.withAlpha(0x80),
          borderRadius: const BorderRadius.all(Radius.circular(1)),
        ),
      ),
      const SizedBox(height: 20),
      if (snippet.isNotEmpty)
        WholeWordText(
          snippet,
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 15,
            height: 1.65,
            color: const Color.fromRGBO(255, 255, 255, 0.72),
          ),
        ),
      const SizedBox(height: 32),
      if (reward != null) ...<Widget>[
        AnimatedBuilder(
          animation: _pop,
          builder: (BuildContext context, Widget? child) {
            final ({double scale, double opacity}) frame = factRewardPopAt(
              (FactReveal.popDelay + FactReveal.popDuration) * _pop.value,
            );
            return Opacity(
              opacity: frame.opacity,
              child: Transform.scale(scale: frame.scale, child: child),
            );
          },
          child: Wrap(
            key: FactReveal.rewardKey,
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              _badge(
                SizedBox.square(
                  dimension: symbolSize,
                  child: Center(child: AppCoin(size: symbolSize * 0.86)),
                ),
                '+${reward.coins}',
                strings.text('fact.coinsLabel'),
                valueColor: const Color(0xFFF5C518),
                border: const Color.fromRGBO(245, 197, 24, 0.5),
              ),
              _badge(
                SymbolIcon(
                  PlaySymbols.star,
                  size: symbolSize,
                  colors: playSymbolColors(PlaySymbols.star, Brightness.dark),
                ),
                '+${reward.xp}',
                strings.text('fact.xpLabel'),
                valueColor: Colors.white,
                border: const Color.fromRGBO(255, 255, 255, 0.15),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
      ],
      FilledButton(
        key: FactReveal.continueKey,
        onPressed: () => unawaited(_close()),
        style: FilledButton.styleFrom(
          backgroundColor: const Color.fromRGBO(255, 255, 255, 0.92),
          foregroundColor: const Color(0xFF1A1208),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: FactTypography.emphasis.copyWith(fontSize: 16),
        ),
        child: Text(strings.text('fact.revealContinue')),
      ),
    ];
  }

  /// Das große Zeichen der Kategorie, 96 Pixel.
  Widget _emblem() => ExcludeSemantics(
    child: Container(
      width: 96,
      height: 96,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.9,
          colors: <Color>[widget.look.color.withAlpha(0xcc), widget.look.color],
        ),
        border: Border.all(
          color: const Color.fromRGBO(255, 255, 255, 0.85),
          width: 4,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: widget.look.color.withAlpha(0x55), blurRadius: 80),
          const BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.55),
            offset: Offset(0, 16),
            blurRadius: 48,
          ),
          BoxShadow(color: widget.look.darkColor, offset: const Offset(0, 8)),
        ],
      ),
      child: SymbolIcon(
        widget.look.symbol,
        size: 96 * symbolInBalloon,
        colors: widget.look.symbolColors,
      ),
    ),
  );

  Widget _badge(
    Widget symbol,
    String value,
    String label, {
    required Color valueColor,
    required Color border,
  }) => MergeSemantics(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.08),
        border: Border.all(color: border, width: 1.5),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          symbol,
          const SizedBox(height: 4),
          WholeWordText(
            value,
            style: FactTypography.emphasis.copyWith(
              fontSize: 22,
              height: 1,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 3),
          WholeWordText(
            label,
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              letterSpacing: 0.5,
              color: const Color.fromRGBO(255, 255, 255, 0.6),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Der Anfang von [body] ohne Quellenziffern, höchstens
/// [FactReveal.snippetLength] Zeichen.
///
/// Die Quelle schneidet mitten im Wort ab und lässt „[1]“ stehen. Hier endet
/// der Anfang an einer Wortgrenze.
String factRevealSnippet(String? body) {
  final String text = <String>[
    for (final CitedSegment part in parseCitedText(body))
      if (part is CitedRun) part.text,
  ].join().trim();
  if (text.length <= FactReveal.snippetLength) {
    return text;
  }
  final String head = text.substring(0, FactReveal.snippetLength);
  final int space = head.lastIndexOf(RegExp(r'\s'));
  final String whole = space > 0 ? head.substring(0, space) : head;
  return '${whole.replaceFirst(RegExp(r'[\s.,;:!?]+$'), '')}…';
}

/// `rewardPop` nach [elapsed] ab dem Erscheinen des Blatts.
///
/// 60 Prozent und unsichtbar, bei 70 Prozent der Zeit 108 Prozent, dann 100.
/// CSS wendet die Kurve in jedem Abschnitt einzeln an.
({double scale, double opacity}) factRewardPopAt(Duration elapsed) {
  const Cubic curve = Cubic(0.34, 1.56, 0.64, 1);
  final double t =
      ((elapsed - FactReveal.popDelay).inMicroseconds /
              FactReveal.popDuration.inMicroseconds)
          .clamp(0, 1);
  if (t < 0.7) {
    final double at = curve.transform(t / 0.7);
    return (scale: 0.6 + 0.48 * at, opacity: at.clamp(0, 1));
  }
  // `1 - 0.7` ist in Gleitkomma etwas mehr als 0.3.
  final double rest = ((t - 0.7) / 0.3).clamp(0, 1);
  return (scale: 1.08 - 0.08 * curve.transform(rest), opacity: 1);
}
