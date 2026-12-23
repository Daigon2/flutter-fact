/// Der Pause-Bildschirm einer laufenden Solo-Jagd, `HuntPauseScreen` in
/// `02_Frontend/app/screen-challenge.jsx:2797-2895`, dazu `HuntStatTile`
/// (`:2896-2909`) und `HuntStopRow` (`:2911-2950`). Schritt 39.
///
/// ## Warum ein `StatefulWidget` und kein `Consumer` auf `huntRunProvider`
///
/// Der [run] kommt als Parameter herein, genau wie bei `HuntStartPointView`:
/// die Seite, die entscheidet, ob gerade eine Jagd läuft, ist
/// `ChallengesPage`, nicht dieses Widget. So bleibt die Rückfrage vor dem
/// Abbruch (`_showAbortConfirm`) mit einem `Widget test`-Rahmen ohne jeden
/// Riverpod-Zustand prüfbar, es braucht nur einen [HuntRun] und vier
/// Rückrufe. Übersetzungen kommen trotzdem über `AppStrings`, deshalb
/// `ConsumerState` und nicht `State`.
///
/// ## Keine Uhr
///
/// Die laufende Zeit hat die PWA im Oktober abgeschafft, die Dauer steht erst
/// im Ergebnis. Hier gab es sie nie (E-19).
///
/// ## Coins statt Punkte
///
/// Die Kachel zeigt, was der Server an den Stationen gebucht hat (E-44). Beim
/// Beenden geht davon nichts verloren, und so steht es auch in der Rückfrage.
///
/// ## Die Stufe kommt über `AppStrings`, nicht als Rohwert (Entscheidung 3)
///
/// Die Quelle zeigt `hunt.difficulty` roh an (`:2828`), also wörtlich
/// „leicht", „mittel" oder „schwer". Das sind Datenwerte aus
/// `kernel/puzzle_difficulty.dart`, und dessen Kopfkommentar verlangt
/// ausdrücklich: „Wer sie anzeigt, übersetzt über `AppStrings` und nicht über
/// [code]." [HuntPauseView.difficultyTextKeys] nimmt dafür die Namen der
/// Auswahl, „Besucher“, „Entdecker“ und „Urgestein“: wer „Visitor“ gewählt
/// hatte, las hier sonst „easy“ (E-337).
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Pause-Bildschirm, siehe den Bibliothekskopf.
class HuntPauseView extends ConsumerStatefulWidget {
  /// Erzeugt den Pause-Bildschirm.
  const HuntPauseView({
    required this.run,
    required this.cityName,
    required this.onBackToMap,
    required this.onAbort,
    this.onPlayWithFriends,
    super.key,
  });

  /// Der laufende Jagdzustand.
  final HuntRun run;

  /// Die Stadt, in der die Jagd läuft, siehe `huntCityName`. `null` heißt
  /// unbekannt, dann steht nur die Schwierigkeit da
  /// (`screen-challenge.jsx:977`).
  final String? cityName;

  /// „Zurück zur Karte", `:2849-2855`.
  final VoidCallback onBackToMap;

  /// „Ja, beenden“ in der Rückfrage, `:2880-2884`. Wird **nicht** direkt vom
  /// Abbrechen-Knopf gerufen, siehe [abortButtonKey].
  final VoidCallback onAbort;

  /// Zur Auswahl „Alleine oder mit Freunden“ (P126). `null`: kein Knopf.
  final VoidCallback? onPlayWithFriends;

  /// „Mit Freunden oder Familie“.
  static const Key friendsKey = Key('hunt-pause-friends');

  /// Der Knopf „Schnitzeljagd beenden“, öffnet nur die Rückfrage.
  static const Key abortButtonKey = Key('hunt-pause-abort-button');

  /// „Ja, beenden“ in der geöffneten Rückfrage.
  static const Key confirmAbortKey = Key('hunt-pause-confirm-abort');

  /// „Weiterspielen“, schließt die Rückfrage ohne [onAbort].
  static const Key cancelAbortKey = Key('hunt-pause-cancel-abort');

  /// „Zurück zur Karte".
  static const Key backToMapKey = Key('hunt-pause-back-to-map');

  /// Die Sprachschlüssel der drei Datenwerte aus [PuzzleDifficulty], siehe
  /// „Die Stufe kommt über `AppStrings`" im Bibliothekskopf.
  static const Map<PuzzleDifficulty, String> difficultyTextKeys =
      <PuzzleDifficulty, String>{
        PuzzleDifficulty.leicht: 'challenge.easy',
        PuzzleDifficulty.mittel: 'challenge.medium',
        PuzzleDifficulty.schwer: 'challenge.hard',
      };

  @override
  ConsumerState<HuntPauseView> createState() => _HuntPauseViewState();
}

class _HuntPauseViewState extends ConsumerState<HuntPauseView> {
  /// `showAbortConfirm`, `:2799`.
  bool _showAbortConfirm = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final HuntRun run = widget.run;
    final List<FactId> collected = ref.watch(collectedFactsProvider);
    // Verpasst zählt mit: die Station ist erledigt, der Fakt gesammelt
    // (`doneCount`, `screen-challenge.jsx:967`).
    final int doneCount =
        run.countOf(HuntStopStatus.solved) + run.countOf(HuntStopStatus.missed);

    final String difficulty = strings.text(
      HuntPauseView.difficultyTextKeys[run.plan.difficulty]!,
    );
    final String subline = <String>[
      ?widget.cityName,
      '${strings.text('challenge.difficulty')}: $difficulty',
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(color: colors.bg),
      child: Stack(
        // Sonst ist der Stapel nur so hoch wie der Inhalt, und die Rückfrage
        // verdunkelt den Rest nicht (E-122).
        fit: StackFit.expand,
        children: <Widget>[
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Kickerzeile, `:2819-2821`.
                  Text(
                    strings.text('challenge.activeHunt').toUpperCase(),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      color: colors.redText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Der Titel, `:2822-2826`. Die Quelle nimmt bei einer
                  // kuratierten Themenroute `routeEmoji + huntRouteLabel(…)`,
                  // sonst den Rückfall `challenge.title`. `HuntPlan` trägt
                  // keine kuratierte Themenroute, die gibt es im Neubau nicht;
                  // hier steht deshalb **immer** der Rückfallzweig der Quelle,
                  // und das ist keine weggelassene Fallunterscheidung.
                  WholeWordText(
                    strings.text('challenge.title'),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 26,
                      letterSpacing: 26 * -0.01,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Unterzeile, `:2827-2829`.
                  Text(
                    subline,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      color: _inkSoft(isDark),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _HuntStatTiles(
                    tiles: <_HuntStatTile>[
                      _HuntStatTile(
                        value: '$doneCount/${run.stops.length}',
                        label: strings.text('hunt.stat.stations'),
                        isDark: isDark,
                        colors: colors,
                      ),
                      _HuntStatTile(
                        value: '${run.coinsEarned}',
                        label: strings.text('hunt.stat.coins'),
                        isDark: isDark,
                        colors: colors,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Abschnittslabel, `:2837-2839`.
                  Text(
                    strings.text('hunt.stat.stations').toUpperCase(),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: _inkSoft(isDark),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Die Stationsliste, `:2840-2847`.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: _cardBackground(isDark),
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < run.stops.length; i++)
                            _StopRow(
                              stop: run.stops[i],
                              stationNumber: i + 1,
                              isCurrent: i == run.currentStopIndex,
                              isLast: i == run.stops.length - 1,
                              isCollected: collected.contains(
                                run.stops[i].stop.fact.id,
                              ),
                              isDark: isDark,
                              colors: colors,
                              strings: strings,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // „Zurück zur Karte", `:2849-2855`.
                  _filledButton(
                    key: HuntPauseView.backToMapKey,
                    label: strings.text('hunt.backToMap'),
                    colors: colors,
                    onTap: widget.onBackToMap,
                  ),
                  const SizedBox(height: 12),
                  if (widget.onPlayWithFriends case final VoidCallback open)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _outlineButton(
                        key: HuntPauseView.friendsKey,
                        label: strings.text('rally.app.quick.title'),
                        colors: colors,
                        onTap: open,
                      ),
                    ),
                  // „Schnitzeljagd beenden“, `:2857-2863`. Öffnet nur die Rückfrage.
                  _outlineButton(
                    key: HuntPauseView.abortButtonKey,
                    label: strings.text('hunt.abort'),
                    colors: colors,
                    onTap: () => setState(() => _showAbortConfirm = true),
                  ),
                ],
              ),
            ),
          ),
          if (_showAbortConfirm)
            _abortConfirmOverlay(strings: strings, colors: colors),
        ],
      ),
    );
  }

  /// Die Rückfrage, `:2866-2892`.
  Widget _abortConfirmOverlay({
    required AppStrings strings,
    required FactColors colors,
  }) {
    return Positioned.fill(
      // Die Seite darunter ist verdunkelt und nicht mehr zu bedienen, also
      // auch nicht für den Screenreader da (P67). Gemessen: ohne das maß die
      // Kontrastprüfung die verdunkelte Stationsliste mit 1,97 : 1 mit.
      child: BlockSemantics(
        child: DecoratedBox(
          // `rgba(0,0,0,0.65)`, `:2868`.
          decoration: const BoxDecoration(color: Color(0xA6000000)),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: DecoratedBox(
                  // `#1C1712` / `#FFF8EE`, `:2873`, beide Male [FactColors.surface]
                  // in ihrem jeweiligen Theme, nachgeschlagen und nicht geraten.
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: const BorderRadius.all(Radius.circular(18)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          strings.text('hunt.abort.confirm'),
                          textAlign: TextAlign.center,
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 15,
                            height: 1.5,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 18),
                        _filledButton(
                          key: HuntPauseView.confirmAbortKey,
                          label: strings.text('hunt.abort.yes'),
                          colors: colors,
                          onTap: () {
                            widget.onAbort();
                            setState(() => _showAbortConfirm = false);
                          },
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          key: HuntPauseView.cancelAbortKey,
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              setState(() => _showAbortConfirm = false),
                          child: Semantics(
                            button: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              constraints: const BoxConstraints(minHeight: 44),
                              alignment: Alignment.center,
                              child: Text(
                                strings.text('hunt.abort.no'),
                                textAlign: TextAlign.center,
                                style: FactTypography.bodyText.copyWith(
                                  fontSize: 14,
                                  color: colors.ink,
                                ),
                              ),
                            ),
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
      ),
    );
  }

  /// Der volle, rote Knopf, `:2849-2855` und `:2880-2884`.
  Widget _filledButton({
    required Key key,
    required String label,
    required FactColors colors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.red,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: colors.redDark, offset: const Offset(0, 3)),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            constraints: const BoxConstraints(minHeight: 48),
            child: WholeWordText(
              label,
              textAlign: TextAlign.center,
              style: FactTypography.heading.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Der Umriss-Knopf, `:2857-2863`.
  Widget _outlineButton({
    required Key key,
    required String label,
    required FactColors colors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: colors.red, width: 1),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
          ),
          child: Container(
            padding: const EdgeInsets.all(11),
            constraints: const BoxConstraints(minHeight: 44),
            child: WholeWordText(
              label,
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colors.redText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die zwei Kacheln nebeneinander. Passt bei großer Schrift ein Wort nicht in
/// die halbe Breite, stehen sie untereinander: „STATIONEN“ bräche sonst mitten
/// im Wort (E-347), und kleiner als eingestellt soll die Schrift nicht werden.
class _HuntStatTiles extends StatelessWidget {
  const _HuntStatTiles({required this.tiles});

  final List<_HuntStatTile> tiles;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final double tileWidth =
          (constraints.maxWidth - _gap * (tiles.length - 1)) / tiles.length;
      final bool sideBySide = tiles.every(
        (_HuntStatTile tile) => tile.minWidth(context) <= tileWidth,
      );
      return sideBySide
          ? Row(
              spacing: _gap,
              children: <Widget>[
                for (final _HuntStatTile tile in tiles) Expanded(child: tile),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _gap,
              children: tiles,
            );
    },
  );
}

/// Eine der zwei Kacheln, `HuntStatTile`, `:2896-2909`.
class _HuntStatTile extends StatelessWidget {
  const _HuntStatTile({
    required this.value,
    required this.label,
    required this.isDark,
    required this.colors,
  });

  final String value;
  final String label;
  final bool isDark;
  final FactColors colors;

  static const double _sidePadding = 8;

  TextStyle get _valueStyle => FactTypography.mono.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: colors.ink,
  );

  TextStyle get _labelStyle => FactTypography.bodyText.copyWith(
    fontSize: 11,
    letterSpacing: 1,
    color: _inkSoft(isDark),
  );

  /// So breit muss die Kachel sein, damit kein Wort bricht.
  double minWidth(BuildContext context) =>
      2 * _sidePadding +
      math.max(
        longestWordWidth(context, value, _valueStyle),
        longestWordWidth(context, label.toUpperCase(), _labelStyle),
      );

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        // `rgba(255,255,255,0.05)` / `rgba(0,0,0,0.04)`, `:2899`. **Nicht**
        // dieselben Werte wie die Stationskarte (`:2812`): dort steht im
        // dunklen Theme 0.04, hier 0.05, an der Quelle nachgeprüft.
        color: isDark ? const Color(0x0DFFFFFF) : const Color(0x0A000000),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _sidePadding,
          vertical: 14,
        ),
        child: Column(
          children: <Widget>[
            Text(value, textAlign: TextAlign.center, style: _valueStyle),
            const SizedBox(height: 2),
            Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: _labelStyle,
            ),
          ],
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
    final Color titleColor = showsTitle ? colors.ink : _inkSoft(isDark);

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
            // Passt „+3 Coins“ nicht neben das längste Wort, steht es darunter.
            final bool coinsBeside =
                iconSize +
                    2 * gap +
                    longestWordWidth(context, label, labelStyle) +
                    longestWordWidth(
                      context,
                      coins.replaceAll(' ', '\u00A0'),
                      coinsStyle,
                    ) <=
                constraints.maxWidth;
            final Widget? reward = stop.coinsEarned > 0
                ? Text(coins, style: coinsStyle)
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
                      Text(label, style: labelStyle),
                      // Aus der Ferne falsch geantwortet heißt: kein Fakt.
                      // Dann steht das auch nicht da.
                      if (status == HuntStopStatus.missed)
                        Text(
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
              ],
            );
          },
        ),
      ),
    );
  }
}

/// `inkSoft`, `:2813`. Literal in der Quelle und kein Token, wörtlich
/// übernommen aus `hunt_start_point_view.dart`.
Color _inkSoft(bool isDark) => isDark
    ? const Color.fromRGBO(255, 255, 255, 0.62)
    : const Color.fromRGBO(0, 0, 0, 0.62);

/// `inkMute`, `:2914`. Ebenfalls Literal.
Color _inkMute(bool isDark) => isDark
    ? const Color.fromRGBO(255, 255, 255, 0.45)
    : const Color.fromRGBO(0, 0, 0, 0.45);

/// `cardBg`, `:2812`. Ebenfalls Literal, und **nicht** dasselbe wie die
/// Kachel-Hintergrundfarbe, siehe [_HuntStatTile].
Color _cardBackground(bool isDark) => isDark
    ? const Color.fromRGBO(255, 255, 255, 0.04)
    : const Color.fromRGBO(0, 0, 0, 0.04);
