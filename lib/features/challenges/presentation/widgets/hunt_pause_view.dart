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
/// Auswahl, damit eine Stufe überall gleich heißt (E-337, P144).
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/focus_trap.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_stop_list.dart';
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
    required this.onOpenStory,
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

  /// Öffnet die Geschichte einer erledigten Station (E-520).
  final ValueChanged<int> onOpenStory;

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
                  WholeWordText(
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
                  WholeWordText(
                    subline,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      color: huntInkSoft(isDark),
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
                  WholeWordText(
                    strings.text('hunt.stat.stations').toUpperCase(),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: huntInkSoft(isDark),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Die Stationsliste, `:2840-2847`.
                  HuntStopList(run: run, onOpenStory: widget.onOpenStory),
                  const SizedBox(height: 24),
                  // Führt auf die Karte, `:2849-2855`. Der Knopf nennt das
                  // Ziel und nicht, woher man kam (E-522).
                  _filledButton(
                    key: HuntPauseView.backToMapKey,
                    label: strings.text(
                      'hunt.toStation',
                      params: <String, String>{
                        'n': '${run.currentStopIndex + 1}',
                      },
                    ),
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
        child: FocusTrap(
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
                          WholeWordText(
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
                          Semantics(
                            container: true,
                            button: true,
                            child: TapArea(
                              key: HuntPauseView.cancelAbortKey,
                              behavior: HitTestBehavior.opaque,
                              onTap: () =>
                                  setState(() => _showAbortConfirm = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
                                alignment: Alignment.center,
                                child: WholeWordText(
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
    return Semantics(
      container: true,
      button: true,
      child: TapArea(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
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
    return Semantics(
      container: true,
      button: true,
      child: TapArea(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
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
    color: huntInkSoft(isDark),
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
            WholeWordText(
              value,
              textAlign: TextAlign.center,
              style: _valueStyle,
            ),
            const SizedBox(height: 2),
            WholeWordText(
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
