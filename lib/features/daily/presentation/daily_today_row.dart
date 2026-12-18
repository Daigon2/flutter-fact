/// Die Zeile „Geschichte des Tages“ oben im Reisebuch, `DailyTodayRow` in
/// `daily-story.jsx:460-490`, eingebaut in `screen-wallet.jsx:916-922`.
library;

import 'package:fact_app/app/localization/app_strings.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/app/theme/fact_colors.dart';
import 'package:fact_app/app/theme/fact_typography.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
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
    final bool hideCity = today.question.format == DailyFormat.city && !done;
    final String? title = done ? today.reveal?.title : null;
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
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(13)),
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF3B2A1E), Color(0xFF8A6A4A)],
                    ),
                  ),
                  child: hideCity
                      ? Text(
                          '?',
                          style: FactTypography.displayTitle.copyWith(
                            fontSize: 24,
                            color: colors.gold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${strings.text('daily.kicker')}${done ? ' ✓' : ''}'
                            .toUpperCase(),
                        style: FactTypography.mono.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                          letterSpacing: 0.9,
                          color: colors.goldDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title ?? today.question.teaser,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: FactTypography.heading.copyWith(
                          fontSize: 15,
                          height: 1.25,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '›',
                  style: FactTypography.displayTitle.copyWith(
                    fontSize: 20,
                    color: colors.ink3,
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
