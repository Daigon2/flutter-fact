/// Die Siegerehrung: von hinten nach vorn, das Siegerteam zuletzt.
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

/// Was schon aufgedeckt ist und was noch geheim bleibt.
class RevealPlacesView extends StatelessWidget {
  /// Erzeugt die Ansicht.
  const RevealPlacesView({
    required this.stage,
    required this.round,
    required this.strings,
    super.key,
  });

  /// Mehr geheime Plätze stehen in einer Zeile zusammen.
  static const int _mostSecret = 3;

  /// Der Schritt.
  final RevealPlaces stage;

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final bool isDone = stage.hidden == 0;
    final List<RankRow> rows = RankRow.all(stage.shown, round, strings);
    // Was dieser Schritt aufdeckt: der beste Platz, den man schon sieht.
    final int? newest = stage.shown.firstOrNull?.rank;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: <Widget>[
        if (isDone)
          _Appear(
            child: WinnerHero(
              winners: stage.winners,
              round: round,
              strings: strings,
            ),
          )
        else ...<Widget>[
          WholeWordText(
            strings.text('rally.reveal.backToFront'),
            style: roundText(context.factColors, size: 15),
          ),
          ..._secrets(context),
        ],
        for (final (int i, RoundRank rank) in stage.shown.indexed)
          if (!isDone && rank.rank != null && rank.rank == newest)
            _Appear(
              // Ohne Blick auf den Bildschirm soll man es auch mitbekommen.
              said: strings.text(
                'rally.reveal.said',
                params: <String, String>{
                  'rank': '${rank.rank}',
                  'team': teamName(strings, rank.team),
                  'points': strings.plural(
                    'rally.play.end.points',
                    rank.points.total,
                  ),
                },
              ),
              child: rows[i],
            )
          else
            rows[i],
      ],
    );
  }

  List<Widget> _secrets(BuildContext context) {
    final int hidden = stage.hidden;
    final String secret = strings.text('rally.reveal.secret');
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 15;
    return hidden > _mostSecret || isLarge && hidden > 1
        ? <Widget>[
            _Secret(
              strings.text(
                'rally.reveal.secretRange',
                params: <String, String>{'n': '$hidden'},
              ),
              secret,
            ),
          ]
        : <Widget>[
            for (int place = 1; place <= hidden; place++)
              _Secret('$place.', secret),
          ];
  }
}

/// Ein Platz, den noch niemand kennt.
class _Secret extends StatelessWidget {
  const _Secret(this.place, this.text);

  final String place;
  final String text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return MergeSemantics(
      child: CustomPaint(
        painter: DashedBorderPainter(
          color: colors.ink3,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          strokeWidth: 1.5,
          dashLength: 5,
          gapLength: 4,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Wrap(
            spacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              WholeWordText(
                place,
                style: roundHeading(colors, 18, color: colors.ink2),
              ),
              WholeWordText(text, style: roundText(colors, size: 15)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Erscheint sanft und holt sich ins Bild. Mit reduzierter Bewegung steht es
/// gleich da.
class _Appear extends StatefulWidget {
  const _Appear({required this.child, this.said});

  final Widget child;

  /// Was der Vorleser sagt, ohne Angabe meldet sich [child] selbst.
  final String? said;

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Mit etwas Luft darüber: Der geheime Platz davor gehört dazu.
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: 0.4,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 550),
    curve: Curves.easeOutBack,
    builder: (BuildContext context, double t, Widget? child) => Opacity(
      opacity: t.clamp(0, 1),
      alwaysIncludeSemantics: true,
      child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
    ),
    child: switch (widget.said) {
      null => widget.child,
      final String said => Semantics(
        container: true,
        liveRegion: true,
        label: said,
        child: widget.child,
      ),
    },
  );
}
