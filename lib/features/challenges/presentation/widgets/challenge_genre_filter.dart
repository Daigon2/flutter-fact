import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Themen-Filter des Assistenten, `ChalGenreFilter` in
/// `02_Frontend/app/screen-challenge.jsx:1538-1581`.
///
/// Ein Gitter aus sieben Kacheln, Mehrfachauswahl, leer heißt kein Filter. Der
/// Filter wirkt **hart** (P51): reichen die Fakten nicht, wird die Jagd kürzer.
/// Die Zeile unter dem Gitter warnt davor.
class ChallengeGenreFilter extends ConsumerWidget {
  /// Erzeugt den Filter.
  const ChallengeGenreFilter({
    required this.selected,
    this.topics = FactTopic.values,
    required this.onToggle,
    required this.onClear,
    super.key,
  });

  /// `gridTemplateColumns: 'repeat(4, 1fr)'`, `:1555`. Passt ein Wort nicht in
  /// die Kachel, sind es weniger.
  static const int columns = 4;

  /// `minHeight: 52` an einer Kachel.
  static const double tileMinHeight = 52;

  /// `minHeight: 44` an der Kopfzeile und am Knopf darin.
  static const double headerMinHeight = 44;

  /// `gap: 6` im Gitter, `:1555`.
  static const double gridGap = 6;

  /// `marginBottom: 8` unter der Kopfzeile, `:1543`.
  static const double headerBottomSpacing = 8;

  /// `padding: '7px 4px'` an einer Kachel, `:1561`.
  static const EdgeInsets tilePadding = EdgeInsets.symmetric(
    horizontal: 4,
    vertical: 7,
  );

  /// `borderRadius: 10` an einer Kachel, `:1561`.
  static const double tileRadius = 10;

  /// `border: 1.5px` an einer Kachel, `:1563`.
  static const double tileBorderWidth = 1.5;

  /// `gap: 2` zwischen Sinnbild und Beschriftung, `:1560`.
  static const double tileGap = 2;

  /// `marginTop: 6` über der Hinweiszeile.
  static const double hintTopSpacing = 6;

  /// Der Knopf, der die Auswahl leert, für Tests.
  static const Key clearKey = Key('challenge-genre-clear');

  /// Die Hinweiszeile unter dem Gitter, für Tests.
  static const Key hintKey = Key('challenge-genre-hint');

  /// Die Kachel zu [genre], für Tests.
  static Key tileKey(FactTopic genre) => Key('challenge-genre-${genre.name}');

  /// Was zur Wahl steht.
  final List<FactTopic> topics;

  /// Die gewählten Themen. Leer heißt: kein Filter.
  final Set<FactTopic> selected;

  /// Schaltet ein Thema um, `:1973`.
  final ValueChanged<FactTopic> onToggle;

  /// Leert die Auswahl.
  ///
  /// Die Quelle schreibt dafür `selected.forEach(g => onToggle(g))` (`:1548`),
  /// schaltet also jedes gewählte Thema einzeln ab. Das Ergebnis ist dasselbe,
  /// und ein eigener Rückruf sagt, was gemeint ist.
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool allClear = selected.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: headerBottomSpacing),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: headerMinHeight),
            // Bei größter Schrift rutscht der Knopf unter die Überschrift.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  strings.text('challenge.genre.title'),
                  style: FactTypography.heading.copyWith(
                    fontSize: 14,
                    color: colors.ink,
                  ),
                ),
                if (!allClear)
                  Semantics(
                    container: true,
                    button: true,
                    child: TapArea(
                      key: clearKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: onClear,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: headerMinHeight,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            strings.text('challenge.genre.all'),
                            style: FactTypography.bodyText.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              // `color: 'var(--stamp)'`, `:1549`.
                              color: colors.redText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _grid(strings, colors),
        if (!allClear)
          Padding(
            key: hintKey,
            padding: const EdgeInsets.only(top: hintTopSpacing),
            child: Text(
              strings.plural('challenge.genre.filtered', selected.length),
              style: FactTypography.bodyText.copyWith(
                fontSize: 12,
                color: colors.ink2,
              ),
            ),
          ),
      ],
    );
  }

  /// Vier Spalten, zwei Zeilen, `:1555-1571`. Bräche ein Name mitten im Wort,
  /// sind es so viele Spalten weniger, bis es passt.
  ///
  /// `IntrinsicHeight` je Zeile, weil ein CSS-Gitter alle Zellen einer Zeile
  /// gleich hoch macht und „Kunst & Kultur“ mehr Zeilen braucht als „Natur“.
  Widget _grid(AppStrings strings, FactColors colors) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final double longest = topics
          .map(
            (FactTopic genre) => longestWordWidth(
              context,
              strings.text(genre.labelKey),
              _labelStyle(colors.ink),
            ),
          )
          .reduce(math.max);
      int count = columns;
      while (count > 1 &&
          (constraints.maxWidth - gridGap * (count - 1)) / count -
                  tilePadding.horizontal -
                  2 * tileBorderWidth <
              longest) {
        count--;
      }
      return _rows(
        count,
        strings,
        colors,
        balloonSize: math.min(MediaQuery.textScalerOf(context).scale(28), 44),
      );
    },
  );

  Widget _rows(
    int columns,
    AppStrings strings,
    FactColors colors, {
    required double balloonSize,
  }) {
    final List<FactTopic> genres = topics;
    final List<Widget> rows = <Widget>[];
    for (int start = 0; start < genres.length; start += columns) {
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: gridGap));
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int column = 0; column < columns; column++) ...<Widget>[
                if (column > 0) const SizedBox(width: gridGap),
                Expanded(
                  child: start + column < genres.length
                      ? _tile(
                          genres[start + column],
                          strings,
                          colors,
                          balloonSize: balloonSize,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  TextStyle _labelStyle(Color color) =>
      FactTypography.heading.copyWith(fontSize: 11, height: 1.2, color: color);

  /// Das Zeichen des Themas in seiner Farbe, wie auf der Karte.
  Widget _balloon(FactCategory look, double size) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Color(look.colorArgb),
      shape: BoxShape.circle,
    ),
    child: SymbolIcon(
      look.symbol,
      size: size * symbolInBalloon,
      colors: SymbolColors.argb(look.symbolArgb),
    ),
  );

  Widget _tile(
    FactTopic genre,
    AppStrings strings,
    FactColors colors, {
    required double balloonSize,
  }) {
    final bool on = selected.contains(genre);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: on,
        child: TapArea(
          key: tileKey(genre),
          behavior: HitTestBehavior.opaque,
          onTap: () => onToggle(genre),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Gewählt trägt die Kachel weiße Schrift in 11 Pixeln: auf `red`
              // maß die 4,2 : 1, auf `redFill` 4,6 (J45, P67).
              color: on ? colors.redFill : colors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(tileRadius)),
              border: Border.all(
                color: on ? colors.redFill : colors.border,
                width: tileBorderWidth,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tileMinHeight),
              child: Padding(
                padding: tilePadding,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _balloon(genre.look, balloonSize),
                    const SizedBox(height: tileGap),
                    Text(
                      strings.text(genre.labelKey),
                      textAlign: TextAlign.center,
                      style: _labelStyle(
                        on ? const Color(0xFFFFFFFF) : colors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
