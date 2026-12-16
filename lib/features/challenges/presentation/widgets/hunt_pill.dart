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

import 'package:fact_app/app/localization/app_strings.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/app/theme/fact_colors.dart';
import 'package:fact_app/app/theme/fact_typography.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/hunt_arrow.dart';
import 'package:fact_app/features/challenges/domain/hunt_navigation_aids.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die acht Pfeilzeichen der Quelle, indiziert mit [huntArrowIndexFor]. Index 0
/// ist Norden, im Uhrzeigersinn weiter.
@visibleForTesting
const List<String> huntArrowGlyphs = <String>[
  '↑',
  '↗',
  '→',
  '↘',
  '↓',
  '↙',
  '←',
  '↖',
];

/// Die Glyphe für [bearingDegrees], siehe [huntArrowGlyphs].
@visibleForTesting
String huntArrowGlyphFor(double bearingDegrees) =>
    huntArrowGlyphs[huntArrowIndexFor(bearingDegrees)];

/// Unter welcher Distanz noch in Metern gezeigt wird.
@visibleForTesting
const double huntPillKmThresholdMeters = 1000;

/// Formatiert [meters]: unter einem Kilometer gerundete Meter, darüber eine
/// Nachkommastelle.
@visibleForTesting
String formatHuntPillDistance(double meters, AppStrings strings) {
  if (meters < huntPillKmThresholdMeters) {
    return '${meters.round()}m';
  }
  return '${(meters / 1000).toStringAsFixed(1)}${strings.text('entdecken.km')}';
}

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

  @override
  Widget build(BuildContext context) {
    final HuntRun? run = ref.watch(huntRunProvider);
    if (run == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return DecoratedBox(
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
        child: run.isFinished ? _finished(strings) : _running(strings, run),
      ),
    );
  }

  Widget _finished(AppStrings strings) => Padding(
    padding: const EdgeInsets.all(HuntPill.horizontalPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '🏁 ${strings.text('hunt.pill.finishedTitle')}',
          style: FactTypography.heading.copyWith(
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          strings.text('hunt.pill.finishedSub'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            color: const Color(0xD9FFFFFF),
          ),
        ),
        const SizedBox(height: 10),
        _button(
          key: HuntPill.resultKey,
          label: strings.text('hunt.pill.showResult'),
          onTap: widget.onShowResult,
        ),
      ],
    ),
  );

  Widget _running(AppStrings strings, HuntRun run) {
    final HuntNavigationAids aids = HuntNavigationAids.forDifficulty(
      run.plan.difficulty,
    );
    final MapPosition station = run.currentStop.stop.position;
    final MapPosition? user = widget.userPosition;
    // Die Ankunft zählt immer, auch wenn „schwer“ keine Entfernung zeigt.
    final double? distance = user?.distanceInMetersTo(station);
    final bool isAtStop =
        distance != null && distance <= HuntPill.arrivalRadiusMeters;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _collapsedRow(
          strings: strings,
          run: run,
          isAtStop: isAtStop,
          distance: aids.showsDistance ? distance : null,
          bearing: aids.showsArrow ? user?.bearingInDegreesTo(station) : null,
        ),
        if (isAtStop)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: _button(
              key: HuntPill.openPuzzleKey,
              label: '🧩 ${strings.text('hunt.pill.openPuzzle')}',
              onTap: () => widget.onOpenPuzzle(run.currentStopIndex),
            ),
          ),
        if (_expanded) _details(strings, run),
      ],
    );
  }

  /// Der Titel der Station steht hier nicht: er verriete das Ziel.
  Widget _collapsedRow({
    required AppStrings strings,
    required HuntRun run,
    required bool isAtStop,
    required double? distance,
    required double? bearing,
  }) => Semantics(
    button: true,
    expanded: _expanded,
    child: GestureDetector(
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
              const Text('🎯', style: TextStyle(fontSize: 20)),
              const SizedBox(width: HuntPill.rowGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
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
                    Text(
                      strings.text(
                        isAtStop ? 'hunt.pill.atStop' : 'hunt.pill.findNext',
                      ),
                      style: FactTypography.heading.copyWith(
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              if (bearing != null) ...<Widget>[
                const SizedBox(width: 4),
                Text(
                  huntArrowGlyphFor(bearing),
                  style: const TextStyle(
                    fontSize: 20,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
              ],
              if (distance != null) ...<Widget>[
                const SizedBox(width: 4),
                Text(
                  formatHuntPillDistance(distance, strings),
                  style: FactTypography.mono.copyWith(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
                  child: Text(
                    // Bei großer Schrift bliebe sonst kein Platz für den Satz.
                    MediaQuery.textScalerOf(context).scale(10) > 14
                        ? '💡'
                        : '💡 ${strings.text('hunt.pill.hints')}',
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

  Widget _details(AppStrings strings, HuntRun run) {
    final int index = run.currentStopIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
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
              child: Text(
                _stationHint(run, strings),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  color: Colors.white,
                  height: 1.45,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_skipAskedFor != index)
            _button(
              key: HuntPill.skipKey,
              label: '⏭ ${strings.text('hunt.pill.skip')}',
              isQuiet: true,
              onTap: () => setState(() => _skipAskedFor = index),
            )
          else ...<Widget>[
            Text(
              strings.text('hunt.pill.skipConfirm'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                height: 1.4,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _button(
                    label: strings.text('common.cancel'),
                    isQuiet: true,
                    onTap: () => setState(() => _skipAskedFor = null),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _button(
                    key: HuntPill.confirmSkipKey,
                    label: strings.text('hunt.pill.skipYes'),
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
                ),
              ],
            ),
          ],
          TextButton(
            onPressed: () => setState(() => _expanded = false),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xD9FFFFFF),
              minimumSize: const Size.fromHeight(44),
            ),
            child: Text('▲ ${strings.text('common.close')}'),
          ),
        ],
      ),
    );
  }

  Widget _button({
    required String label,
    required VoidCallback onTap,
    Key? key,
    bool isQuiet = false,
  }) => TextButton(
    key: key,
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: isQuiet ? const Color(0x29FFFFFF) : Colors.white,
      foregroundColor: isQuiet ? Colors.white : _dark,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      textStyle: FactTypography.heading.copyWith(fontSize: 14),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// Der freie erste Hinweis zur aktuellen Station, sonst der Rückfallsatz.
///
/// Die Hinweise liegen nur auf Deutsch vor. Auf Englisch steht deshalb der
/// Rückfallsatz da statt eines deutschen.
String _stationHint(HuntRun run, AppStrings strings) {
  final List<String> hints = run.currentStop.stop.fact.stationHints;
  final String own = hints.isEmpty ? '' : hints.first.trim();
  return own.isEmpty || strings.language.code != 'de'
      ? strings.text('hunt.pill.fallbackHint')
      : own;
}
