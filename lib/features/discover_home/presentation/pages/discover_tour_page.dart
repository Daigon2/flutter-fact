/// Die Tourseite (P168). „Tour starten“ reicht `lib/app/` herein (P170):
/// `discover_home` kennt den Rundgang nicht.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_detail_frame.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_entry_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bild, Titel, Leitfrage, drei Werte, Start und Ende, Halte, „Weiter“.
class DiscoverTourPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const DiscoverTourPage({
    required this.id,
    required this.onClose,
    required this.onOpen,
    required this.pictureOf,
    required this.hasGames,
    this.startOf,
    super.key,
  });

  /// Die Kennung der Tour.
  final String id;

  /// Zurück.
  final VoidCallback onClose;

  /// Öffnet ein Ziel.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  /// Der Knopf zum Losgehen, `null`, wenn man die Tour nicht gehen kann.
  final Widget? Function(TourDetail tour)? startOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DiscoverDetailKey key = (
      id: id,
      languageCode: ref.watch(appLanguageProvider).code,
    );
    return DiscoverDetailFrame<TourDetail>(
      kindLabel: strings.text('discover.kind.tour'),
      detail: ref.watch(discoverTourProvider(key)),
      onRetry: () => ref.invalidate(discoverTourProvider(key)),
      onClose: onClose,
      sections: (TourDetail tour) => _sections(context, strings, tour),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    AppStrings strings,
    TourDetail tour,
  ) {
    final FactColors colors = context.factColors;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 15,
      color: colors.ink,
    );
    Widget value(String label, String text) => MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              color: colors.ink3Text,
            ),
          ),
          Text(
            text,
            style: FactTypography.emphasis.copyWith(
              fontSize: 18,
              color: colors.ink,
            ),
          ),
        ],
      ),
    );
    return <Widget>[
      DiscoverHero(
        key: const Key('discover-hero'),
        title: tour.title,
        question: tour.question,
        pictureId: tour.pictureId,
        pictureOf: pictureOf,
      ),
      Padding(
        key: const Key('discover-facts'),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Wrap(
          spacing: 28,
          runSpacing: 12,
          children: <Widget>[
            value(
              strings.text('discover.tour.duration'),
              discoverMeta(strings, minutes: tour.minutes)!,
            ),
            value(
              strings.text('discover.tour.length'),
              distanceText(tour.lengthMeters.toDouble(), strings.language),
            ),
            value(
              strings.text('discover.tour.stops'),
              strings.number(tour.stops.length),
            ),
          ],
        ),
      ),
      Padding(
        key: const Key('discover-ends'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            WholeWordText(
              strings.text(
                'discover.tour.from',
                params: <String, String>{'place': tour.start},
              ),
              style: body,
            ),
            const SizedBox(height: 4),
            WholeWordText(
              strings.text(
                'discover.tour.to',
                params: <String, String>{'place': tour.end},
              ),
              style: body,
            ),
          ],
        ),
      ),
      ?startOf?.call(tour),
      Column(
        key: const Key('discover-section-stops'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DiscoverHeading(strings.text('discover.tour.stops')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: WholeWordText(
              strings.text('discover.tour.onSpot'),
              style: body.copyWith(color: colors.ink2),
            ),
          ),
          for (final (int index, String stop) in tour.stops.indexed)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: WholeWordText(
                '${strings.number(index + 1)}. $stop',
                style: body,
              ),
            ),
        ],
      ),
      DiscoverNextSection(
        key: const Key('discover-section-next'),
        candidates: tour.next,
        self: TourTarget(tour.id),
        hasGames: hasGames,
        onOpen: onOpen,
      ),
    ];
  }
}
