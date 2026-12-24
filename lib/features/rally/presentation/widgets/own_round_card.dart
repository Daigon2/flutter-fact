/// Die eigene Runde außerhalb ihrer Seite: als Karte unter „Spielen“ und als
/// Pille auf der Stadtkarte.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/rolling_area.dart';
import 'package:fact_app/features/rally/application/news_reading.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef _Words = ({String title, String? body, String action});

_Words _wordsOf(WidgetRef ref, RoundSnapshot round) {
  final AppStrings strings = ref.watch(appStringsProvider);
  switch (round.state) {
    case RoundState.open:
      return (
        title: strings.text('round.own.open.title'),
        body: strings.text(
          'round.own.open.body',
          params: <String, String>{'n': '${round.present.length}'},
        ),
        action: strings.text('round.own.open.action'),
      );
    case RoundState.running:
      final List<RoundStation> stations = round.countingStations;
      final int next = stations.indexWhere(
        (RoundStation station) => !station.state.isSettled,
      );
      return (
        // Die Leitung hat geschrieben, das geht vor.
        title: strings.text(
          unreadNews(round, ref.watch(newsReadingProvider)).isEmpty
              ? 'rally.app.next.running'
              : 'rally.news.arrived',
        ),
        body: stations.isEmpty
            ? null
            : next < 0
            ? strings.text('round.own.running.done')
            : strings.text(
                'round.own.running.body',
                params: <String, String>{
                  'n': '${next + 1}',
                  'total': '${stations.length}',
                },
              ),
        action: strings.text('round.own.running.action'),
      );
    case RoundState.revealing:
      return (
        title: strings.text('rally.reveal.own.title'),
        body: strings.text('rally.reveal.own.body'),
        action: strings.text('rally.reveal.own.action'),
      );
    case RoundState.finished:
      return (
        title: strings.text('round.own.finished.title'),
        body: strings.text('round.own.finished.body'),
        action: strings.text('round.own.finished.action'),
      );
    case RoundState.cancelled:
      return (
        title: strings.text('round.own.cancelled.title'),
        body: strings.text(
          round.closedBecause == RoundClosing.expired
              ? 'rally.cancelled.expired'
              : 'rally.cancelled.byLead',
        ),
        action: strings.text('round.own.cancelled.action'),
      );
  }
}

/// Die Karte unter „Spielen“.
class OwnRoundCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const OwnRoundCard({required this.round, required this.onOpen, super.key});

  /// Führt zur Runde.
  static const Key openKey = Key('own-round-open');

  /// Die Runde.
  final RoundSnapshot round;

  /// Öffnet ihre Seite.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _Words words = _wordsOf(ref, round);
    final FactColors colors = context.factColors;
    return RoundCard(
      isAccent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: <Widget>[
          WholeWordText(words.title, style: roundHeading(colors, 22)),
          if (words.body case final String body)
            Text(body, style: roundText(colors, size: 15)),
          RoundMainButton(key: openKey, label: words.action, onPressed: onOpen),
        ],
      ),
    );
  }
}

/// Die Pille auf der Karte, solange die Runde offen ist oder läuft. Sie liegt,
/// wo sonst die Pille der Schnitzeljagd liegt.
class OwnRoundPill extends ConsumerWidget {
  /// Erzeugt die Pille.
  const OwnRoundPill({required this.round, required this.onOpen, super.key});

  /// Die ganze Pille ist der Knopf.
  static const Key openKey = Key('own-round-pill');

  /// Die Runde.
  final RoundSnapshot round;

  /// Öffnet ihre Seite.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _Words words = _wordsOf(ref, round);
    final FactColors colors = context.factColors;
    const Color white = Color(0xFFFFFFFF);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: colors.red.withValues(alpha: 0.4),
                offset: const Offset(0, 6),
                blurRadius: 20,
              ),
            ],
          ),
          child: Material(
            color: colors.redFill,
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            child: InkWell(
              key: openKey,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: mapCardMaxHeight(
                    screenHeight: MediaQuery.sizeOf(context).height,
                    barHeight: MediaQuery.paddingOf(context).bottom,
                  ),
                ),
                child: RollingArea(
                  barColor: RollingArea.onColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: <Widget>[
                      WholeWordText(
                        words.title,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 16,
                          height: 1.2,
                          color: white,
                        ),
                      ),
                      WholeWordText(
                        '${words.action} ›',
                        style: FactTypography.bodyEmphasis.copyWith(
                          fontSize: 14,
                          color: white,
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
