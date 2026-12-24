import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbol_colors.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_stop_list.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Ergebnis einer beendeten Solo-Jagd, `HuntResultScreen` in
/// `02_Frontend/app/screen-challenge.jsx:1135-1178`.
///
/// Die große Zahl sind die Coins, die der Server an den Stationen gebucht hat,
/// und keine eigene Rechnung (E-44).
class HuntResultView extends ConsumerWidget {
  /// Erzeugt den Bildschirm.
  const HuntResultView({
    required this.run,
    required this.onClose,
    required this.onOpenStory,
    super.key,
  });

  /// Die beendete Jagd.
  final HuntRun run;

  /// „Fertig“.
  final VoidCallback onClose;

  /// Öffnet die Geschichte einer Station (E-520).
  final ValueChanged<int> onOpenStory;

  /// „Fertig“.
  static const Key closeKey = Key('hunt-result-close');

  /// Die Summe der Coins.
  static const Key coinsKey = Key('hunt-result-coins');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final int solved = run.countOf(HuntStopStatus.solved);
    final int missed = run.countOf(HuntStopStatus.missed);
    final int skipped = run.countOf(HuntStopStatus.skipped);
    final Duration? duration = run.duration;
    final List<FactId> collected = ref.watch(collectedFactsProvider);
    // „Fakt trotzdem gesammelt“ nur, wenn es für jede verpasste Station stimmt.
    final bool hasAllMissedFacts = run.stops.every(
      (HuntRunStop stop) =>
          stop.status != HuntStopStatus.missed ||
          collected.contains(stop.stop.fact.id),
    );
    final AppSymbol symbol = solved > 0
        ? PlaySymbols.partyPopper
        : AppSymbols.compass;
    final TextStyle line = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.6,
      color: colors.ink,
    );

    return DecoratedBox(
      decoration: BoxDecoration(color: colors.bg),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SymbolIcon(
                  symbol,
                  size: 72,
                  colors: playSymbolColors(
                    symbol,
                    Theme.of(context).brightness,
                  ),
                ),
                const SizedBox(height: 8),
                WholeWordText(
                  strings.text('hunt.result.title'),
                  textAlign: TextAlign.center,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 28,
                    letterSpacing: 28 * -0.01,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${run.coinsEarned}',
                  key: coinsKey,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 64,
                    height: 1,
                    color: colors.goldText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.text('hunt.result.coins').toUpperCase(),
                  textAlign: TextAlign.center,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    letterSpacing: 1.5,
                    color: colors.ink2,
                  ),
                ),
                const SizedBox(height: 32),
                for (final String text in <String>[
                  strings.plural(
                    'hunt.result.solved',
                    run.stops.length,
                    params: <String, String>{'solved': '$solved'},
                  ),
                  if (missed > 0)
                    strings.plural(
                      hasAllMissedFacts
                          ? 'hunt.result.missed'
                          : 'hunt.result.missedOnly',
                      missed,
                    ),
                  if (skipped > 0)
                    strings.plural('hunt.result.skipped', skipped),
                  if (duration != null)
                    strings.plural(
                      'hunt.result.duration',
                      math.max(1, (duration.inSeconds / 60).round()),
                    ),
                ])
                  Text(text, textAlign: TextAlign.center, style: line),
                const SizedBox(height: 24),
                if (run.stops.any(
                  (HuntRunStop stop) => stop.opensStory(
                    isCollected: collected.contains(stop.stop.fact.id),
                  ),
                )) ...<Widget>[
                  Text(
                    strings.text('hunt.result.openStory'),
                    textAlign: TextAlign.center,
                    style: line.copyWith(fontSize: 14, color: colors.ink2),
                  ),
                  const SizedBox(height: 8),
                ],
                HuntStopList(run: run, onOpenStory: onOpenStory),
                const SizedBox(height: 32),
                PrimaryButton(
                  key: closeKey,
                  label: strings.text('hunt.result.done'),
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
