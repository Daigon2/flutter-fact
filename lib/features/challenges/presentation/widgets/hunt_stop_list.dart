import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Stationen einer Jagd, `HuntStopRow` in
/// `02_Frontend/app/screen-challenge.jsx:2840-2950`.
///
/// Steht in der laufenden Jagd und im Ergebnis. Eine erledigte Station öffnet
/// ihre Geschichte (E-520); die PWA zeigt sie nur an.
class HuntStopList extends ConsumerWidget {
  /// Erzeugt die Liste.
  const HuntStopList({required this.run, required this.onOpenStory, super.key});

  /// Die Jagd.
  final HuntRun run;

  /// Öffnet die Geschichte des Fakts mit dieser Kennung.
  final ValueChanged<int> onOpenStory;

  /// Die Zeile der Station [index], ab 0, wenn sie ihre Geschichte öffnet.
  static Key storyKey(int index) => Key('hunt-stop-story-$index');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<FactId> collected = ref.watch(collectedFactsProvider);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      // `cardBg`, `:2812`. Literal der Quelle und **nicht** dasselbe wie die
      // Kachel-Hintergrundfarbe der Pausenseite.
      color: isDark
          ? const Color.fromRGBO(255, 255, 255, 0.04)
          : const Color.fromRGBO(0, 0, 0, 0.04),
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: <Widget>[
            for (final (int i, HuntRunStop stop) in run.stops.indexed)
              _row(
                index: i,
                stop: stop,
                isCollected: collected.contains(stop.stop.fact.id),
                isDark: isDark,
                colors: context.factColors,
                strings: ref.watch(appStringsProvider),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row({
    required int index,
    required HuntRunStop stop,
    required bool isCollected,
    required bool isDark,
    required FactColors colors,
    required AppStrings strings,
  }) {
    final bool opensStory = stop.opensStory(isCollected: isCollected);
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: _StopRow(
        stop: stop,
        stationNumber: index + 1,
        isCurrent: index == run.currentStopIndex,
        isLast: index == run.stops.length - 1,
        isCollected: isCollected,
        opensStory: opensStory,
        isDark: isDark,
        colors: colors,
        strings: strings,
      ),
    );
    if (!opensStory) {
      return row;
    }
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        hint: strings.text('hunt.story.read'),
        child: InkWell(
          key: storyKey(index),
          onTap: () => onOpenStory(stop.stop.fact.id.value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// Eine Zeile der Stationsliste, `HuntStopRow`, `:2911-2950`.
class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.stationNumber,
    required this.isCurrent,
    required this.isLast,
    required this.isCollected,
    required this.opensStory,
    required this.isDark,
    required this.colors,
    required this.strings,
  });

  final HuntRunStop stop;

  /// Eins-basiert, `idx + 1` in der Quelle.
  final int stationNumber;
  final bool isCurrent;
  final bool isLast;

  /// Liegt der Fakt dieser Station in der Sammlung?
  final bool isCollected;

  /// Trägt den Pfeil nach rechts.
  final bool opensStory;
  final bool isDark;
  final FactColors colors;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final HuntStopStatus status = stop.status;
    final bool isOpenAndCurrent = isCurrent && status == HuntStopStatus.pending;
    final (IconData icon, Color iconColor) = switch (status) {
      HuntStopStatus.solved => (Icons.check_rounded, colors.coin),
      HuntStopStatus.missed => (Icons.close_rounded, colors.redText),
      HuntStopStatus.skipped => (Icons.remove_rounded, _inkMute(isDark)),
      HuntStopStatus.pending when isOpenAndCurrent => (
        Icons.play_arrow_rounded,
        colors.redText,
      ),
      HuntStopStatus.pending => (Icons.circle_outlined, _inkMute(isDark)),
    };

    // Den Titel gibt es erst danach. Vorher verriete er, wohin es geht.
    final bool showsTitle =
        status == HuntStopStatus.solved || status == HuntStopStatus.missed;
    String numbered(String key) =>
        strings.text(key, params: <String, String>{'n': '$stationNumber'});
    // In der Sprache der App, wie `factField(f,'titel',lang)`, `:82`.
    final String label = showsTitle
        ? stop.stop.fact
                  .contentFor(
                    strings.language.code,
                    fallbackLanguageCode: AppLanguage.fallback.code,
                  )
                  .title ??
              numbered('hunt.stop.n')
        : status == HuntStopStatus.skipped
        ? numbered('hunt.stop.skipped')
        : numbered(isOpenAndCurrent ? 'hunt.stop.current' : 'hunt.stop.n');
    final Color titleColor = showsTitle ? colors.ink : huntInkSoft(isDark);

    final TextStyle labelStyle = FactTypography.bodyText.copyWith(
      fontSize: 14,
      fontWeight: isOpenAndCurrent ? FontWeight.w800 : FontWeight.w500,
      color: titleColor,
    );
    final TextStyle coinsStyle = FactTypography.mono.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.goldText,
    );
    final String coins = strings.plural('hunt.coinsPlus', stop.coinsEarned);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(
                bottom: BorderSide(
                  // `rgba(255,255,255,0.06)` / `rgba(0,0,0,0.06)`, `:2939`.
                  color: isDark
                      ? const Color(0x0FFFFFFF)
                      : const Color(0x0F000000),
                ),
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            const double iconSize = 18;
            const double gap = 10;
            final double arrow = opensStory ? iconSize + 4 : 0;
            // Passt „+3 Coins“ nicht neben das längste Wort, steht es darunter.
            final bool coinsBeside =
                iconSize +
                    2 * gap +
                    arrow +
                    longestWordWidth(context, label, labelStyle) +
                    longestWordWidth(
                      context,
                      coins.replaceAll(' ', '\u00A0'),
                      coinsStyle,
                    ) <=
                constraints.maxWidth;
            final Widget? reward = stop.coinsEarned > 0
                ? WholeWordText(coins, style: coinsStyle)
                : null;
            return Row(
              children: <Widget>[
                // Bilder statt der Schriftzeichen der Quelle: „▶“ zeichnet
                // manches Gerät als breites Emoji, dann klebt es am Wort
                // (E-337).
                Icon(icon, size: iconSize, color: iconColor),
                const SizedBox(width: gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      WholeWordText(label, style: labelStyle),
                      // Aus der Ferne falsch geantwortet heißt: kein Fakt.
                      // Dann steht das auch nicht da.
                      if (status == HuntStopStatus.missed)
                        WholeWordText(
                          strings.text(
                            isCollected
                                ? 'hunt.stop.missed'
                                : 'puzzle.missedStation',
                          ),
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.redText,
                          ),
                        ),
                      if (!coinsBeside) ?reward,
                    ],
                  ),
                ),
                if (reward != null && coinsBeside) ...<Widget>[
                  const SizedBox(width: gap),
                  reward,
                ],
                if (opensStory) ...<Widget>[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: iconSize,
                    color: huntInkSoft(isDark),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `inkSoft`, `:2813`. Literal in der Quelle und kein Token.
Color huntInkSoft(bool isDark) => isDark
    ? const Color.fromRGBO(255, 255, 255, 0.62)
    : const Color.fromRGBO(0, 0, 0, 0.62);

/// `inkMute`, `:2914`. Ebenfalls Literal.
Color _inkMute(bool isDark) => isDark
    ? const Color.fromRGBO(255, 255, 255, 0.45)
    : const Color.fromRGBO(0, 0, 0, 0.45);
