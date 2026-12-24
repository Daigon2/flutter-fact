import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbol_colors.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_bubble.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_genre_filter.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Assistent der Schnitzeljagd, `SnjdSetupView` in
/// `02_Frontend/app/screen-challenge.jsx:1584-1993`.
///
/// ## Ein Schritt statt zwei (P50, J35)
///
/// Die Quelle fragt zuerst „Alleine oder mit Freunden?“ (`:1671-1752`) und
/// führt „Gruppe“ und den Einladungscode in Koop-Sitzungen. Die Gruppen-Jagd
/// kommt nach E3 erst nach v1, beide Knöpfe taten beim Antippen nichts (E-127).
/// Übrig bliebe eine Auswahl mit einer Möglichkeit. Deshalb steht der Kopf der
/// ersten Seite jetzt direkt über Schwierigkeit, Dauer und Themen. Mit dem
/// Schalter `rally` (P126) steht die Auswahl wieder davor, siehe
/// `lib/app/rally/rally_play_tab.dart`.
///
/// ## Er endet an [onStart]
///
/// In der Quelle geht es von dort zum Startpunkt-Picker (`:4325`,
/// `setView('hotspot')`). Hier ist das ein Rückruf: wer den Assistenten zeigt,
/// entscheidet, was „Starten“ bedeutet.
class ChallengeSetupView extends ConsumerStatefulWidget {
  /// Erzeugt den Assistenten.
  const ChallengeSetupView({
    required this.onStart,
    this.cityName,
    this.onBack,
    this.topics = FactTopic.values,
    super.key,
  });

  /// Die Stadt für die Jagd, `null` heißt „vor Ort“
  /// (`screen-challenge.jsx:488-490`).
  final String? cityName;

  /// Zurück zur Auswahl „Alleine oder mit Freunden“ (P126). `null`: Es gibt
  /// sie nicht, der Assistent ist der erste Schritt.
  final VoidCallback? onBack;

  /// Welche Themen zur Wahl stehen.
  final List<FactTopic> topics;

  /// Der Knopf dazu, für Tests.
  static const Key backKey = Key('challenge-setup-back');

  /// `paddingBottom: 120` am äußeren Kasten, `:1658`.
  ///
  /// **Nicht übernommen.** Die Zahl hält in der PWA die schwebende
  /// Reiterleiste frei. Hier macht das die Shell selbst: ihr `Scaffold` läuft
  /// mit `extendBody: true` und erhöht das untere `MediaQuery`-Padding um die
  /// Höhe der Leiste (`app/shell/app_shell.dart`). Beides zusammen wäre die
  /// doppelte Lücke, deshalb steht unten ein `SafeArea` und keine 120. Die 24
  /// halten den Startknopf von der Leiste weg (E-524).
  static const EdgeInsets contentPadding = EdgeInsets.fromLTRB(16, 22, 16, 24);

  /// `gap: 12` zwischen den Blöcken, `:1668`.
  static const double blockGap = 12;

  /// Die Karte „Überrasch mich", für Tests.
  static const Key randomRouteKey = Key('challenge-setup-route-random');

  /// Der Satz über dem Startknopf, solange etwas fehlt, für Tests.
  static const Key missingKey = Key('challenge-setup-missing');

  /// Der Startknopf, für Tests.
  static const Key startKey = Key('challenge-setup-start');

  /// Die Karte zu [difficulty], für Tests.
  static Key difficultyKey(PuzzleDifficulty difficulty) =>
      Key('challenge-setup-difficulty-${difficulty.code}');

  /// Die Karte zu [duration], für Tests.
  static Key durationKey(HuntDuration duration) =>
      Key('challenge-setup-duration-${duration.minutes}');

  /// Was „Starten" auslöst, `:1614-1617`:
  /// `onStart(diff, 'solo', routeKey, duration, selectedGenres)`.
  ///
  /// Der Modus `'solo'` fehlt in dieser Signatur, weil dieser Assistent nur
  /// den Solo-Pfad zu Ende führt. `routeKey` fehlt aus demselben Grund wie die
  /// Themenrouten selbst, siehe [_routeCard].
  final void Function(
    PuzzleDifficulty difficulty,
    HuntDuration duration,
    Set<FactCategory> categories,
  )
  onStart;

  @override
  ConsumerState<ChallengeSetupView> createState() => _ChallengeSetupViewState();
}

class _ChallengeSetupViewState extends ConsumerState<ChallengeSetupView> {
  /// `diff`, `:1589`.
  PuzzleDifficulty? _difficulty;

  /// `duration`, `:1590`.
  HuntDuration? _duration;

  /// `selectedGenres`, `:1594`.
  final Set<FactTopic> _genres = <FactTopic>{};

  /// `confirmStep2()`, `:1614-1617`.
  void _confirm() {
    final PuzzleDifficulty? difficulty = _difficulty;
    final HuntDuration? duration = _duration;
    if (difficulty == null || duration == null) {
      return;
    }
    widget.onStart(difficulty, duration, <FactCategory>{
      for (final FactTopic genre in _chosenTopics) ...genre.categories,
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;

    // Außen, nicht in der Liste: so läuft auch gescrollter Inhalt nicht
    // hinter die Uhr (E-114).
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ChallengeBubble(
                title: strings.text('tab.challenge'),
                // Die Quelle fragt hier nach der Zeit, darunter kommt aber zuerst
                // die Schwierigkeit (E-524).
                subtitle: strings.text('challenge.step.both'),
                step: widget.onBack == null ? 1 : 2,
                totalSteps: widget.onBack == null ? 2 : 3,
              ),
              Padding(
                padding: ChallengeSetupView.contentPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _blocks(strings, colors),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fügt `gap: 12` zwischen die Blöcke, `:1668`.
  /// Ohne die, die inzwischen nicht mehr zur Wahl stehen.
  Set<FactTopic> get _chosenTopics =>
      _genres.intersection(widget.topics.toSet());

  List<Widget> _spaced(List<Widget> blocks) {
    final List<Widget> spaced = <Widget>[];
    for (final Widget block in blocks) {
      if (spaced.isNotEmpty) {
        spaced.add(const SizedBox(height: ChallengeSetupView.blockGap));
      }
      spaced.add(block);
    }
    return spaced;
  }

  /// Kopf, Schwierigkeit, Dauer, Route, Themen, Start. `:1671-1714` und
  /// `:1838-1988`.
  List<Widget> _blocks(AppStrings strings, FactColors colors) {
    final bool ready = _difficulty != null && _duration != null;
    return _spaced(<Widget>[
      if (widget.onBack case final VoidCallback back)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: ChallengeSetupView.backKey,
            onPressed: back,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: colors.ink2,
              textStyle: FactTypography.emphasis.copyWith(fontSize: 14),
            ),
            child: Text('‹ ${strings.text('rally.app.back')}'),
          ),
        ),
      _hero(strings),
      // `marginBottom: 6`, `:1843`. Der Abstand oben ist der von „Dauer“, weil
      // hier der Kopf darübersteht.
      Padding(
        padding: const EdgeInsets.only(left: 4, top: 10, bottom: 6),
        child: _sectionLabel(strings.text('challenge.difficulty'), colors),
      ),
      for (final PuzzleDifficulty difficulty in PuzzleDifficulty.values)
        _difficultyCard(difficulty, strings, colors),
      // `marginTop: 10`, `marginBottom: 6`, `:1894`.
      Padding(
        padding: const EdgeInsets.only(left: 4, top: 10, bottom: 6),
        child: _sectionLabel(strings.text('challenge.duration'), colors),
      ),
      _durationCards(strings, colors),
      // `marginTop: 4` am Routen-Block, `:1919`.
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: _routeCard(strings, colors),
      ),
      ChallengeGenreFilter(
        topics: widget.topics,
        selected: _chosenTopics,
        onToggle: (FactTopic genre) => setState(() {
          if (!_genres.remove(genre)) {
            _genres.add(genre);
          }
        }),
        onClear: () => setState(_genres.clear),
      ),
      if (_missingKey() case final String missing)
        // `margin: '8px 0 4px'`: direkt über dem Knopf steht, was noch fehlt.
        Padding(
          key: ChallengeSetupView.missingKey,
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Semantics(
            liveRegion: true,
            child: WholeWordText(
              strings.text(missing),
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 13,
                color: colors.ink2,
              ),
            ),
          ),
        ),
      // `marginTop: 8`, `:1981`.
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: PrimaryButton(
          key: ChallengeSetupView.startKey,
          label: strings.text('challenge.solo.start'),
          onPressed: ready ? _confirm : null,
        ),
      ),
    ]);
  }

  /// Welcher Satz sagt, was zum Starten fehlt, `null` wenn nichts fehlt.
  String? _missingKey() => switch ((_difficulty, _duration)) {
    (null, null) => 'challenge.solo.pickBoth',
    (null, _) => 'challenge.solo.pickDiff',
    (_, null) => 'challenge.solo.pickDuration',
    _ => null,
  };

  /// Die Überschriften über Schwierigkeit und Dauer, `:1841-1846`.
  Widget _sectionLabel(String text, FactColors colors) {
    return WholeWordText(
      text.toUpperCase(),
      style: FactTypography.bodyText.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: colors.ink2,
      ),
    );
  }

  /// Der dunkle Kasten mit den drei Pillen, `:1671-1714`.
  Widget _hero(AppStrings strings) {
    final String? cityName = widget.cityName;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // `linear-gradient(135deg, #1A0830 0%, #2D1408 60%, #1A0A04 100%)`,
        // `:1674`. Drei Literale, keine Tokens: der Kasten ist in beiden
        // Themes dunkel.
        final ({Alignment begin, Alignment end}) ends = cssLinearGradientEnds(
          angleDegrees: 135,
          box: Size(constraints.maxWidth, _heroHeight),
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(22)),
            border: Border.all(
              // `border: '1px solid rgba(232,56,13,0.22)'`, `:1675`.
              color: const Color.fromRGBO(232, 56, 13, 0.22),
            ),
            gradient: LinearGradient(
              begin: ends.begin,
              end: ends.end,
              colors: const <Color>[
                Color(0xFF1A0830),
                Color(0xFF2D1408),
                Color(0xFF1A0A04),
              ],
              stops: const <double>[0, 0.6, 1],
            ),
            boxShadow: const <BoxShadow>[
              // `0 8px 32px rgba(0,0,0,0.28)`, `:1676`.
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.28),
                offset: Offset(0, 8),
                blurRadius: 32,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                // `padding: '20px 18px 16px'`, `:1680`.
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    WholeWordText(
                      (cityName == null
                              ? strings.text('challenge.hero.cityAny')
                              : strings.text(
                                  'challenge.hero.cityIn',
                                  params: <String, String>{'city': cityName},
                                ))
                          .toUpperCase(),
                      style: FactTypography.mono.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                        color: const Color.fromRGBO(245, 240, 232, 0.70),
                      ),
                    ),
                    // `marginBottom: 10` an der Kickerzeile, `:1684`.
                    const SizedBox(height: 10),
                    WholeWordText(
                      strings.text('challenge.hero.descSolo'),
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 13.5,
                        height: 1.55,
                        color: const Color.fromRGBO(245, 240, 232, 0.80),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                // `padding: '0 18px 18px'`, `gap: 6`, `flexWrap: 'wrap'`,
                // `:1693-1694`.
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final (AppSymbol symbol, String key) in _heroPills)
                      _heroPill(symbol, strings.text(key)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Die Pillen, `:1696-1701`. Ohne `challenge.pills.modes` („Allein oder
  /// gemeinsam“): Hier geht es allein los, die Auswahl steht mit dem Schalter
  /// `rally` davor (J35, P126).
  static const List<(AppSymbol, String)> _heroPills = <(AppSymbol, String)>[
    (PlaySymbols.footprints, 'challenge.pills.routes'),
    (AppSymbols.puzzlePiece, 'challenge.pills.stops'),
    (AppSymbols.route, 'challenge.pills.photo'),
  ];

  /// Nur für die Richtung des Verlaufs.
  ///
  /// Ein CSS-Verlaufswinkel braucht das Seitenverhältnis der Fläche, und die
  /// Höhe steht erst nach dem Layout fest; ein `LayoutBuilder` liefert nur die
  /// Breite. Der Wert ist **gemessen**, nicht geschätzt: der Kasten ist bei
  /// Systemschrift 1.0 auf 390 und auf 360 Pixel Breite 198 Pixel hoch und auf
  /// 320 Pixel Breite 230, weil dort eine Pille umbricht. Bei doppelter
  /// Systemschrift wird er höher.
  ///
  /// Die Abweichung kostet Winkel und sonst nichts: mit 198 statt 230 dreht
  /// sich die Verlaufsachse um wenige Grad. Wer das genauer braucht, misst im
  /// `CustomPainter` statt im Layout.
  static const double _heroHeight = 198;

  Widget _heroPill(AppSymbol symbol, String label) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.07),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.10)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: SymbolText(
          symbol,
          label,
          style: FactTypography.bodyText.copyWith(
            fontSize: 12,
            color: const Color.fromRGBO(245, 240, 232, 0.78),
          ),
        ),
      ),
    );
  }

  /// Eine Schwierigkeitskarte, `:1869-1888`.
  Widget _difficultyCard(
    PuzzleDifficulty difficulty,
    AppStrings strings,
    FactColors colors,
  ) {
    final bool selected = _difficulty == difficulty;
    final ({AppSymbol symbol, String labelKey, String descriptionKey}) look =
        _difficultyLook[difficulty]!;

    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          key: ChallengeSetupView.difficultyKey(difficulty),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _difficulty = difficulty),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? colors.surface2 : colors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              border: Border.all(
                color: selected ? colors.red : colors.border,
                width: 1.5,
              ),
              boxShadow: const <BoxShadow>[
                // `0 2px 0 rgba(140,100,40,0.06)`, `:1876`.
                BoxShadow(
                  color: Color.fromRGBO(140, 100, 40, 0.06),
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final TextStyle labelStyle = FactTypography.emphasis.copyWith(
                    fontSize: 18,
                    height: 1.1,
                    color: colors.ink,
                  );
                  final TextStyle descriptionStyle = FactTypography.bodyText
                      .copyWith(fontSize: 14, height: 1.4, color: colors.ink2);
                  final String label = strings.text(look.labelKey);
                  final String description = strings.text(look.descriptionKey);
                  const double gap = 14;
                  const double dot = 8;
                  final Widget texts = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      WholeWordText(label, style: labelStyle),
                      const SizedBox(height: 6),
                      WholeWordText(description, style: descriptionStyle),
                    ],
                  );
                  // Mit Platz für den Punkt gerechnet, damit die Karte beim
                  // Antippen nicht umspringt.
                  final double beside =
                      constraints.maxWidth - _symbolTileSize - 2 * gap - dot;
                  final bool fits =
                      longestWordWidth(context, label, labelStyle) <= beside &&
                      longestWordWidth(
                            context,
                            description,
                            descriptionStyle,
                          ) <=
                          beside;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: gap,
                    children: <Widget>[
                      if (fits) _symbolTile(look.symbol, colors),
                      Expanded(
                        child: fits
                            ? texts
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 10,
                                children: <Widget>[
                                  _symbolTile(look.symbol, colors),
                                  texts,
                                ],
                              ),
                      ),
                      if (selected)
                        // `marginTop: 22` am Punkt, `:1887`.
                        Padding(
                          padding: const EdgeInsets.only(top: 22),
                          child: _selectedDot(colors, size: dot),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Zeichen, Beschriftung und Beschreibung je Stufe, `:1847-1868`. Die drei
  /// Zeichen sind eine Reihe: Hügel, zwei Berge, Gipfel.
  ///
  /// Die kürzeren `challenge.easyDesc` und Geschwister gehören zu einem
  /// anderen Bildschirm.
  static const Map<
    PuzzleDifficulty,
    ({AppSymbol symbol, String labelKey, String descriptionKey})
  >
  _difficultyLook =
      <
        PuzzleDifficulty,
        ({AppSymbol symbol, String labelKey, String descriptionKey})
      >{
        PuzzleDifficulty.leicht: (
          symbol: PlaySymbols.hill,
          labelKey: 'challenge.easy',
          descriptionKey: 'challenge.solo.easyLong',
        ),
        PuzzleDifficulty.mittel: (
          symbol: PlaySymbols.mountains,
          labelKey: 'challenge.medium',
          descriptionKey: 'challenge.solo.mediumLong',
        ),
        PuzzleDifficulty.schwer: (
          symbol: PlaySymbols.summit,
          labelKey: 'challenge.hard',
          descriptionKey: 'challenge.solo.hardLong',
        ),
      };

  static const double _symbolTileSize = 54;

  /// Die 54er-Kachel mit dem Zeichen, `:1877-1882`.
  Widget _symbolTile(AppSymbol symbol, FactColors colors) {
    return Container(
      width: _symbolTileSize,
      height: _symbolTileSize,
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: colors.border2),
      ),
      alignment: Alignment.center,
      child: _coloredSymbol(symbol, size: 34),
    );
  }

  Widget _coloredSymbol(AppSymbol symbol, {required double size}) => SymbolIcon(
    symbol,
    size: size,
    colors: playSymbolColors(symbol, Theme.of(context).brightness),
  );

  /// Der Punkt, der die Auswahl markiert, `:1887`, `:1938`.
  Widget _selectedDot(FactColors colors, {required double size}) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: colors.red, shape: BoxShape.circle),
      ),
    );
  }

  /// Die drei Dauer-Karten nebeneinander, `gap: 8`. Passt bei großer Schrift
  /// ein Wort nicht in ein Drittel der Breite, stehen sie untereinander:
  /// „STATIONEN“ bräche sonst mitten im Wort (wie E-347).
  Widget _durationCards(AppStrings strings, FactColors colors) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      const double gap = 8;
      const List<HuntDuration> all = HuntDuration.values;
      final double width =
          (constraints.maxWidth - gap * (all.length - 1)) / all.length -
          2 * (_durationSidePadding + _choiceBorder);
      final bool sideBySide = all.every(
        (HuntDuration duration) =>
            longestWordWidth(
                  context,
                  _minutesText(duration, strings),
                  _minutesStyle(colors),
                ) <=
                width &&
            longestWordWidth(
                  context,
                  _stopsText(duration, strings),
                  _stopsStyle(colors),
                ) <=
                width,
      );
      final List<Widget> cards = <Widget>[
        for (final HuntDuration duration in all)
          _durationCard(duration, strings, colors),
      ];
      return sideBySide
          ? Row(
              spacing: gap,
              children: <Widget>[
                for (final Widget card in cards) Expanded(child: card),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: cards,
            );
    },
  );

  static const double _durationSidePadding = 10;
  static const double _choiceBorder = 1.5;

  String _minutesText(HuntDuration duration, AppStrings strings) =>
      strings.text(
        'challenge.durationMin',
        params: <String, String>{'n': '${duration.minutes}'},
      );

  TextStyle _minutesStyle(FactColors colors) => FactTypography.emphasis
      .copyWith(fontSize: 17, height: 1.1, color: colors.ink);

  String _stopsText(HuntDuration duration, AppStrings strings) =>
      strings.plural('hunt.stopsUpTo', duration.stopCount).toUpperCase();

  TextStyle _stopsStyle(FactColors colors) => FactTypography.mono.copyWith(
    fontSize: 11,
    letterSpacing: 0.2,
    color: colors.ink3Text,
  );

  /// Eine Dauer-Karte, `:1904-1914`.
  Widget _durationCard(
    HuntDuration duration,
    AppStrings strings,
    FactColors colors,
  ) {
    final bool selected = _duration == duration;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          key: ChallengeSetupView.durationKey(duration),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _duration = duration),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? colors.surface2 : colors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              border: Border.all(
                color: selected ? colors.red : colors.border,
                width: _choiceBorder,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _durationSidePadding,
                vertical: 14,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  WholeWordText(
                    _minutesText(duration, strings),
                    textAlign: TextAlign.center,
                    style: _minutesStyle(colors),
                  ),
                  const SizedBox(height: 4),
                  WholeWordText(
                    _stopsText(duration, strings),
                    textAlign: TextAlign.center,
                    style: _stopsStyle(colors),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Die Routenwahl, `:1918-1970`.
  ///
  /// **Nur die Zufallskarte.** Darunter listet die Quelle die kuratierten
  /// Themenrouten der Stadt aus `HUNT_ROUTES` (`:1942-1969`), und der ganze
  /// Block hängt an `cityRoutes.length > 0`: eine Stadt ohne kuratierte
  /// Routen sieht dort genau das, was hier steht. Die Datei
  /// `02_Frontend/app/hunt-routes.jsx` ist im Neubau nicht angelegt, weil ihr
  /// Ort, ihre Stadt-Schlüssel (E-11) und ihre Drift-Prüfung nicht entschieden
  /// sind und weil `tours` sie ebenfalls braucht. Begründung im Kopf von
  /// `hunt_route_generator.dart`.
  ///
  /// Die Karte ist deshalb **nicht** antippbar: sie ist die einzige Wahl und
  /// von Anfang an ausgewählt (`routeKey` startet in der Quelle auf `zufall`,
  /// `:1591`). Ein Tipp, der nichts ändert, ist ein Bedienelement, das nichts
  /// tut (E-33). Kommen die Themenrouten dazu, kommt der Rückruf mit ihnen.
  Widget _routeCard(AppStrings strings, FactColors colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.red, width: 1.5),
      ),
      child: Padding(
        key: ChallengeSetupView.randomRouteKey,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: <Widget>[
            _coloredSymbol(
              PlaySymbols.dice,
              size: math.min(MediaQuery.textScalerOf(context).scale(28), 48),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  WholeWordText(
                    strings.text('challenge.route.zufall.title'),
                    style: FactTypography.heading.copyWith(
                      fontSize: 15,
                      color: colors.ink,
                    ),
                  ),
                  WholeWordText(
                    strings.text('challenge.route.zufall.desc'),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 13,
                      color: colors.ink2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _selectedDot(colors, size: 8),
          ],
        ),
      ),
    );
  }
}
