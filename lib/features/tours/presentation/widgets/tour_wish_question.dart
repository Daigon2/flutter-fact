/// „Worauf hast du Lust?“: Highlights und Themen, mehreres geht.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Felder, oder ein Satz, warum es hier keine gibt. Eine Anzahl steht
/// nirgends.
class TourWishQuestion extends ConsumerWidget {
  /// Erzeugt sie.
  const TourWishQuestion({
    required this.wish,
    required this.onElsewhere,
    super.key,
  });

  /// Die Antworten.
  final TourPlanning wish;

  /// „Woanders“: eine andere Stadt wählen.
  final VoidCallback onElsewhere;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    Widget sentence(String text) => Semantics(
      container: true,
      liveRegion: true,
      child: WholeWordText(text, style: tourText(colors, size: 16)),
    );
    Widget nothingHere(String key) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: <Widget>[
        sentence(strings.text(key)),
        TourQuietButton(
          label: strings.text('walk.elsewhere'),
          onPressed: onElsewhere,
        ),
      ],
    );
    return switch (ref.watch(tourCityStandProvider)) {
      TourCityStand.loading => sentence(strings.text('walk.loading')),
      TourCityStand.failed => sentence(
        ref.watch(failedTextProvider('walk.loadFailed')),
      ),
      TourCityStand.noTours => nothingHere('walk.noTours'),
      TourCityStand.allKnown => nothingHere('walk.allKnown'),
      TourCityStand.almostAllKnown => nothingHere('walk.almostAllKnown'),
      TourCityStand.ready => _tiles(context, ref, strings),
    };
  }

  Widget _tiles(BuildContext context, WidgetRef ref, AppStrings strings) {
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final List<Widget> tiles = <Widget>[
      if (ref.watch(tourOffersHighlightsProvider))
        _Tile(
          label: strings.text('walk.wish.highlights'),
          isChosen: wish.wantsHighlights,
          onTap: planning.toggleHighlights,
        ),
      for (final FactTopic topic in ref.watch(tourTopicsProvider))
        _Tile(
          label: strings.text(topic.labelKey),
          dot: tourTopicColor(topic),
          isChosen: wish.topics.contains(topic),
          onTap: () => planning.toggleTopic(topic),
        ),
    ];
    final int perRow = StepSheet.roomOf(context).isLargeText ? 1 : 2;
    return Column(
      spacing: 8,
      children: <Widget>[
        for (int i = 0; i < tiles.length; i += perRow)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: <Widget>[
                for (int n = i; n < i + perRow; n++)
                  Expanded(
                    child: n < tiles.length ? tiles[n] : const SizedBox(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Der rote Knopf der ersten Frage.
class TourWishAction extends ConsumerWidget {
  /// Erzeugt ihn.
  const TourWishAction({required this.label, required this.onNext, super.key});

  /// „Weiter“ oder „Fertig“.
  final String label;

  /// Weiter.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (ref.watch(tourCityStandProvider)) {
      case TourCityStand.failed:
        return PrimaryButton(
          label: ref.watch(appStringsProvider).text('walk.retry'),
          onPressed: () =>
              ref.read(loadRecoveryProvider).retryNow(also: allFactsProvider),
        );
      case TourCityStand.loading:
        return Stack(
          alignment: Alignment.centerRight,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: label, onPressed: null),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: context.factColors.ink2,
                ),
              ),
            ),
          ],
        );
      case final TourCityStand stand:
        return PrimaryButton(
          label: label,
          onPressed: stand == TourCityStand.ready ? onNext : null,
        );
    }
  }
}

/// Ein Feld zum An- und Abwählen. Gewählt ist es dunkel gefüllt mit Haken, das
/// erkennt man auch ohne Farben.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.isChosen,
    required this.onTap,
    this.dot,
  });

  final String label;

  /// Die Farbe auf der Karte. Ohne sie steht hier ein Stern.
  final Color? dot;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final StepSheetRoom room = StepSheet.roomOf(context);
    final Color ink = isChosen ? colors.surface : colors.ink;
    return Semantics(
      container: true,
      button: true,
      selected: isChosen,
      child: Material(
        color: isChosen ? colors.ink : colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: isChosen ? colors.ink : colors.border2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            // 48 zum Treffen, auch wo die Felder enger stehen.
            constraints: BoxConstraints(
              minHeight: room.tileHeight < 48 ? 48 : room.tileHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                spacing: 9,
                children: <Widget>[
                  if (dot case final Color dot)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dot,
                        border: Border.all(
                          color: isChosen ? colors.surface : colors.surface2,
                          width: 2,
                        ),
                      ),
                      child: const SizedBox.square(dimension: 16),
                    )
                  else
                    InkSymbol(BookSymbols.star, size: 20, color: ink),
                  Expanded(
                    child: WholeWordText(
                      label,
                      style: FactTypography.heading.copyWith(
                        fontSize: 15,
                        height: 1.2,
                        color: ink,
                      ),
                    ),
                  ),
                  if (isChosen) Icon(Icons.check, size: 18, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
