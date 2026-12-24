/// Die Pille der laufenden Solo-Jagd über der Karte, `HuntPill` in
/// `02_Frontend/app/screen-map.jsx:1668-1858`.
///
/// Sie liest [huntRunProvider] selbst. Die Position kommt als Parameter, weil
/// die Ortung `discovery` gehört und Regel 8 dessen `presentation/` sperrt;
/// auch das Öffnen des Rätsels und der Weg zum Ergebnis kommen deshalb aus
/// `app/routing/app_routes.dart`.
///
/// ## Was anders ist als in der PWA
///
/// Die Hinweise zwei und drei fehlen. Die PWA bietet sie für Coins „vom Lohn
/// dieses Fakts“ an, der Server kennt aber weder Preis noch Abzug dafür (E-44).
/// Ein Preisschild ohne Buchung wäre gelogen, siehe P21b.
///
/// ## E-60 ist entschieden
///
/// Der Hinweis beschreibt die Station, zu der man gerade läuft. So macht es die
/// PWA seit Oktober (`huntPillHintsFor`).
library;

import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/card_with_action.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/rolling_area.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/hunt_navigation_aids.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_direction_arrow.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Pille. Zeigt nichts, solange keine Jagd läuft.
class HuntPill extends ConsumerStatefulWidget {
  /// Erzeugt die Pille.
  const HuntPill({
    required this.onOpenPuzzle,
    required this.onShowResult,
    this.userPosition,
    super.key,
  });

  /// Die Position des Nutzers, `null` ohne Ortung.
  final MapPosition? userPosition;

  /// Öffnet das Rätsel der Station mit diesem Index, ab 0.
  final ValueChanged<int> onOpenPuzzle;

  /// Führt zum Ergebnis.
  final VoidCallback onShowResult;

  /// Ab welcher Nähe das Rätsel aufgeht, in Metern (`realDist <= 150`).
  static const double arrivalRadiusMeters = 150;

  /// Erst ab hier heißt es „Du bist da“: so nah wie zum Sammeln. Aus 144 m
  /// sieht niemand die Hausnummer, nach der gefragt wird (E-523).
  static const double atStopRadiusMeters = 50;

  /// Mindesthöhe der eingeklappten Zeile.
  static const double collapsedRowHeight = 60;

  /// Innenabstand links und rechts.
  static const double horizontalPadding = 14;

  /// Abstand der Elemente in der eingeklappten Zeile.
  static const double rowGap = 10;

  /// Eckenradius.
  static const double cornerRadius = 16;

  /// Die Zeile zum Auf- und Zuklappen.
  static const Key rowKey = Key('hunt-pill-row');

  /// Öffnet das Rätsel.
  static const Key openPuzzleKey = Key('hunt-pill-open-puzzle');

  /// Fragt nach dem Überspringen.
  static const Key skipKey = Key('hunt-pill-skip');

  /// Überspringt wirklich.
  static const Key confirmSkipKey = Key('hunt-pill-skip-confirm');

  /// Führt zum Ergebnis.
  static const Key resultKey = Key('hunt-pill-result');

  @override
  ConsumerState<HuntPill> createState() => _HuntPillState();
}

class _HuntPillState extends ConsumerState<HuntPill> {
  bool _expanded = false;

  /// Für welche Station nachgefragt wird. Als Index und nicht als Ja/Nein,
  /// damit die Frage mit der Station verschwindet.
  int? _skipAskedFor;

  static const Color _dark = Color(0xFFC02A05);

  /// Weiß wie die Schrift auf dem Rot der Pille.
  static final SymbolColors _symbolColors = SymbolColors.ink(Colors.white);

  @override
  Widget build(BuildContext context) {
    final HuntRun? run = ref.watch(huntRunProvider);
    if (run == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: mapCardMaxHeight(
          screenHeight: MediaQuery.sizeOf(context).height,
          barHeight: MediaQuery.paddingOf(context).bottom,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: const Alignment(-0.7071, -0.7071),
            end: const Alignment(0.7071, 0.7071),
            colors: <Color>[colors.red, _dark],
          ),
          borderRadius: BorderRadius.circular(HuntPill.cornerRadius),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: colors.red.withValues(alpha: 0.4),
              offset: const Offset(0, 6),
              blurRadius: 20,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HuntPill.cornerRadius),
          child: run.isFinished
              ? _finished(strings, run)
              : _running(strings, run),
        ),
      ),
    );
  }

  /// Fahne, Text und Knopf nebeneinander. Bricht dabei ein Wort, rutscht der
  /// Knopf unter den Text.
  Widget _finished(AppStrings strings, HuntRun run) {
    // Ohne ein gelöstes Rätsel dasselbe Wort wie auf dem Ergebnis (E-870).
    final String title = strings.text(
      run.countOf(HuntStopStatus.solved) > 0
          ? 'hunt.pill.finishedTitle'
          : 'hunt.result.title',
    );
    final String sub = strings.text('hunt.pill.finishedSub');
    final String action = strings.text('hunt.pill.showResult');
    final TextStyle titleStyle = FactTypography.emphasis.copyWith(
      fontSize: 16,
      height: 1.2,
      color: Colors.white,
    );
    final TextStyle subStyle = FactTypography.bodyText.copyWith(
      fontSize: 13,
      color: const Color(0xD9FFFFFF),
    );
    const double gap = 12;
    return Padding(
      padding: const EdgeInsets.all(HuntPill.horizontalPadding),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Widget texts = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              WholeWordText(title, style: titleStyle),
              const SizedBox(height: 2),
              WholeWordText(sub, style: subStyle),
            ],
          );
          final Widget button = _button(
            key: HuntPill.resultKey,
            label: action,
            onTap: widget.onShowResult,
          );
          final double words = math.max(
            longestWordWidth(context, title, titleStyle),
            longestWordWidth(context, sub, subStyle),
          );
          final double flag = math.min(
            MediaQuery.textScalerOf(context).scale(34),
            64,
          );
          // Der Knopf bricht seine zwei Wörter lieber um, als dem Text den
          // Platz zu nehmen.
          final double buttonWidth =
              longestWordWidth(context, action, _buttonStyle) +
              2 * _buttonSidePadding;
          final bool oneRow =
              flag + words + buttonWidth + 2 * gap <= constraints.maxWidth;
          return CardWithAction(
            content: Row(
              spacing: gap,
              children: <Widget>[
                if (flag + words + gap <= constraints.maxWidth)
                  SymbolIcon(
                    PlaySymbols.finishFlag,
                    size: flag,
                    colors: _symbolColors,
                  ),
                Expanded(child: texts),
                if (oneRow)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth - flag - words - 2 * gap,
                    ),
                    child: button,
                  ),
              ],
            ),
            action: oneRow
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: button,
                  ),
          );
        },
      ),
    );
  }

  Widget _running(AppStrings strings, HuntRun run) {
    final HuntNavigationAids aids = HuntNavigationAids.forDifficulty(
      run.plan.difficulty,
    );
    final MapPosition station = run.currentStop.stop.position;
    final MapPosition? user = widget.userPosition;
    // Die Ankunft zählt immer, auch wenn „schwer“ keine Entfernung zeigt.
    final double? distance = user?.distanceInMetersTo(station);
    final bool canOpen =
        distance != null && distance <= HuntPill.arrivalRadiusMeters;
    final Widget row = _collapsedRow(
      strings: strings,
      run: run,
      sentenceKey: !canOpen
          ? 'hunt.pill.findNext'
          : distance <= HuntPill.atStopRadiusMeters
          ? 'hunt.pill.atStop'
          : 'hunt.pill.nearStop',
      distance: aids.showsDistance ? distance : null,
      bearing: aids.showsArrow ? user?.bearingInDegreesTo(station) : null,
    );
    final Widget? openPuzzle = !canOpen
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: _button(
              key: HuntPill.openPuzzleKey,
              symbol: AppSymbols.puzzlePiece,
              label: strings.text('hunt.pill.openPuzzle'),
              onTap: () => widget.onOpenPuzzle(run.currentStopIndex),
            ),
          );
    // Zugeklappt bleibt „Rätsel öffnen“ stehen und nur die Zeile darüber
    // rollt. Aufgeklappt rollt alles, die Hinweise stehen unter dem Knopf.
    if (_expanded) {
      return RollingArea(
        barColor: RollingArea.onColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[row, ?openPuzzle, _details(strings, run)],
        ),
      );
    }
    return CardWithAction(
      content: row,
      action: openPuzzle,
      barColor: RollingArea.onColor,
    );
  }

  /// Der Titel der Station steht hier nicht: er verriete das Ziel.
  Widget _collapsedRow({
    required AppStrings strings,
    required HuntRun run,
    required String sentenceKey,
    required double? distance,
    required double? bearing,
  }) {
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    // Pfeil und Entfernung, bei großer Schrift unter dem Satz.
    final List<Widget> way = <Widget>[
      if (bearing != null) HuntDirectionArrow(bearingDegrees: bearing),
      if (distance != null)
        WholeWordText(
          distanceText(distance, strings.language),
          style: FactTypography.mono.copyWith(
            fontSize: 12,
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
    ];
    return Semantics(
      container: true,
      button: true,
      expanded: _expanded,
      child: TapArea(
        key: HuntPill.rowKey,
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _expanded = !_expanded),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: HuntPill.collapsedRowHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: HuntPill.horizontalPadding,
              vertical: 8,
            ),
            child: Row(
              children: <Widget>[
                SymbolIcon(
                  AppSymbols.target,
                  size: math.min(
                    MediaQuery.textScalerOf(context).scale(26),
                    40,
                  ),
                  colors: _symbolColors,
                ),
                const SizedBox(width: HuntPill.rowGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      WholeWordText(
                        strings
                            .text(
                              'hunt.pill.station',
                              params: <String, String>{
                                'n': '${run.currentStopIndex + 1}',
                                'total': '${run.stops.length}',
                              },
                            )
                            .toUpperCase(),
                        style: FactTypography.mono.copyWith(
                          fontSize: 11,
                          color: const Color(0xD9FFFFFF),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.88,
                        ),
                      ),
                      const SizedBox(height: 2),
                      WholeWordText(
                        strings.text(sentenceKey),
                        style: FactTypography.heading.copyWith(
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      ),
                      if (isLarge && way.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Wrap(
                            spacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: way,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!isLarge)
                  for (final Widget part in way) ...<Widget>[
                    const SizedBox(width: 4),
                    part,
                  ],
                const SizedBox(width: HuntPill.rowGap),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x38FFFFFF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    // Bei großer Schrift bliebe sonst kein Platz für den Satz.
                    child: isLarge
                        ? Semantics(
                            label: strings.text('hunt.pill.hints'),
                            child: SymbolIcon(
                              AppSymbols.lightBulb,
                              size: math.min(
                                MediaQuery.textScalerOf(context).scale(18),
                                36,
                              ),
                              colors: _symbolColors,
                            ),
                          )
                        : SymbolText(
                            strings.text('hunt.pill.hints'),
                            symbol: AppSymbols.lightBulb,
                            style: FactTypography.emphasis.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(AppStrings strings, HuntRun run) {
    final int index = run.currentStopIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: WholeWordText(
                        '1',
                        style: FactTypography.mono.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: WholeWordText(
                      _stationHint(run, strings),
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 14,
                        color: Colors.white,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_skipAskedFor != index)
            _button(
              key: HuntPill.skipKey,
              symbol: AppSymbols.skip,
              label: strings.text('hunt.pill.skip'),
              isQuiet: true,
              onTap: () => setState(() => _skipAskedFor = index),
            )
          else
            _skipConfirm(strings, index),
          TextButton(
            onPressed: () => setState(() => _expanded = false),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            child: SymbolText(
              strings.text('common.close'),
              symbol: TextSymbols.chevronUp,
              textAlign: TextAlign.center,
              style: FactTypography.heading.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xD9FFFFFF),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Die Rückfrage vor dem Überspringen, im dunklen Kasten des Prototyps.
  /// Passen die zwei Knöpfe nicht nebeneinander, stehen sie untereinander.
  Widget _skipConfirm(AppStrings strings, int index) {
    final String cancel = strings.text('common.cancel');
    final String yes = strings.text('hunt.pill.skipYes');
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x2E000000),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            WholeWordText(
              strings.text('hunt.pill.skipConfirm'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                height: 1.4,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                const double gap = 8;
                final double half = (constraints.maxWidth - gap) / 2;
                final bool sideBySide = <String>[cancel, yes].every(
                  (String label) =>
                      longestWordWidth(context, label, _buttonStyle) +
                          2 * _buttonSidePadding <=
                      half,
                );
                final List<Widget> buttons = <Widget>[
                  _button(
                    label: cancel,
                    isQuiet: true,
                    onTap: () => setState(() => _skipAskedFor = null),
                  ),
                  _button(
                    key: HuntPill.confirmSkipKey,
                    label: yes,
                    onTap: () {
                      setState(() {
                        _skipAskedFor = null;
                        _expanded = false;
                      });
                      reportDetached(
                        ref.read(huntRunProvider.notifier).skipStop(index),
                        origin: 'challenges.hunt_pill.skip',
                      );
                    },
                  ),
                ];
                return sideBySide
                    ? Row(
                        spacing: gap,
                        children: <Widget>[
                          for (final Widget button in buttons)
                            Expanded(child: button),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: gap,
                        children: buttons,
                      );
              },
            ),
          ],
        ),
      ),
    );
  }

  static const double _buttonSidePadding = 16;

  /// `whiteBtn`, Nunito 900 in 14.
  static final TextStyle _buttonStyle = FactTypography.emphasis.copyWith(
    fontSize: 14,
  );

  Widget _button({
    required String label,
    required VoidCallback onTap,
    AppSymbol? symbol,
    Key? key,
    bool isQuiet = false,
  }) => TextButton(
    key: key,
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: isQuiet ? const Color(0x29FFFFFF) : Colors.white,
      foregroundColor: isQuiet ? Colors.white : _dark,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(
        horizontal: _buttonSidePadding,
        vertical: 10,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      textStyle: _buttonStyle,
    ),
    child: Builder(
      builder: (BuildContext context) {
        final TextStyle style = DefaultTextStyle.of(context).style;
        return symbol == null
            ? WholeWordText(label, style: style, textAlign: TextAlign.center)
            : SymbolText(
                label,
                symbol: symbol,
                style: style,
                textAlign: TextAlign.center,
              );
      },
    ),
  );
}

/// Der freie erste Hinweis zur aktuellen Station, sonst der Rückfallsatz.
///
/// Fehlt er in der Sprache der App, steht der Rückfallsatz da und kein Hinweis
/// in einer anderen Sprache.
String _stationHint(HuntRun run, AppStrings strings) =>
    run.currentStop.stop.fact.stationHintIn(strings.language.code) ??
    strings.text('hunt.pill.fallbackHint');
