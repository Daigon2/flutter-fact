/// Die Zeile „Geschichte des Tages“ oben im Reisebuch, `DailyTodayRow` in
/// `daily-story.jsx:460-490`, eingebaut in `screen-wallet.jsx:916-922`.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/row_arrow.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ohne Geschichte für heute, ohne Netz und während des Ladens bleibt die
/// Zeile weg, wie in der Quelle ohne `today`.
class DailyTodayRow extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const DailyTodayRow({required this.onOpen, super.key});

  /// Öffnet das Vollbild.
  final VoidCallback onOpen;

  /// Kennung für Tests.
  static const Key rowKey = Key('daily-today-row');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DailyKey key = (
      account: ref.watch(dailyAccountProvider),
      languageCode: ref.watch(appLanguageProvider).code,
    );
    final DailyFeed? feed = ref.watch(dailyFeedProvider(key)).value;
    if (feed == null) {
      return const SizedBox.shrink();
    }
    final DailyWalk walk = DailyWalk.start(
      feed: feed,
      localRecords: ref.watch(dailyGuestRecordsProvider),
    );
    final DailyEntry? today = walk.today;
    if (today == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool done = walk.todayDone;
    final String kicker = strings.text('daily.kicker').toUpperCase();
    final TextStyle kickerStyle = FactTypography.mono.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 11,
      letterSpacing: 0.9,
      color: colors.goldText,
    );
    final bool hideCity = today.question.format == DailyFormat.city && !done;
    final String? title = done ? today.reveal?.title : null;
    // Ohne bekannte Stadt der braune Verlauf.
    final DailyCityInfo? city = ref.watch(
      dailyCitiesProvider,
    )[today.question.cityId ?? today.reveal?.cityId];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(
            color: colors.goldDark.withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: InkWell(
          key: rowKey,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(13)),
                    child: SizedBox.square(
                      dimension: 52,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          DailyCityPicture(hideCity ? null : city),
                          if (hideCity)
                            Center(
                              child: Text(
                                '?',
                                textScaler: TextScaler.noScaling,
                                style: FactTypography.displayTitle.copyWith(
                                  fontSize: 24,
                                  color: colors.gold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (done)
                        Semantics(
                          label: '$kicker, ${strings.text('daily.stamp.read')}',
                          excludeSemantics: true,
                          child: SymbolText.after(
                            kicker,
                            symbol: TextSymbols.check,
                            style: kickerStyle,
                          ),
                        )
                      else
                        WholeWordText(kicker, style: kickerStyle),
                      const SizedBox(height: 2),
                      ClampedText(
                        title ?? today.question.teaser,
                        maxLines: 2,
                        style: FactTypography.heading.copyWith(
                          fontSize: 15,
                          height: 1.25,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                RowArrow(
                  style: FactTypography.displayTitle.copyWith(
                    fontSize: 20,
                    color: colors.ink3Text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
