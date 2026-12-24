/// Das Bücherregal, `02_Frontend/app/screen-wallet.jsx:914-1031`.
///
/// Überschriftzeile, Regalkasten mit Reihen und Holzbrettern, darunter der
/// Hinweis zum Antippen.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_geometry.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_more_cities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Regal mit allen Bänden.
class LibraryShelfView extends ConsumerWidget {
  /// Erzeugt das Regal für [volumes].
  const LibraryShelfView({
    required this.volumes,
    this.moreVolumes = const <LibraryVolume>[],
    this.isKnown = true,
    this.onOpenVolume,
    super.key,
  });

  /// Die Kennung des Regalkastens, für Tests.
  static const Key boxKey = Key('library-shelf-box');

  /// Die Kennung eines Leerplatzes, für Tests.
  static Key emptySlotKey(int row, int column) =>
      Key('library-shelf-empty-$row-$column');

  /// Die Bände, in Regalfolge.
  final List<LibraryVolume> volumes;

  /// Ob [volumes] geladen ist. Sonst steht das Regal leer da, ohne „0 Bände“ und
  /// ohne den Hinweis, auf einen Buchrücken zu tippen (P121, E-681).
  final bool isKnown;

  /// Die Städte ohne Buch im Regal, für „N weitere Städte entdecken“.
  final List<LibraryVolume> moreVolumes;

  /// Was das Antippen eines Bandes auslöst.
  ///
  /// `null`, wenn kein Stadt-Cover angeschlossen ist. Siehe
  /// [LibraryBookSpine.onTap].
  final void Function(LibraryVolume volume)? onOpenVolume;

  /// Der Außenabstand, `0 18px 14px` (`screen-wallet.jsx:915`).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(18, 0, 18, 14);

  /// Der Abstand der Überschriftzeile, `4px 4px 10px`
  /// (`screen-wallet.jsx:916`).
  static const EdgeInsets labelPadding = EdgeInsets.fromLTRB(4, 4, 4, 10);

  /// Der Abstand zwischen den Teilen der Überschriftzeile
  /// (`screen-wallet.jsx:916`).
  static const double labelGap = 8;

  /// Der Abstand über dem Hinweis zum Antippen (`screen-wallet.jsx:1029`).
  static const double tapHintSpacing = 12;

  /// Der Abstand über „N weitere Städte entdecken“ (`marginTop: 14`).
  static const double moreCitiesSpacing = 14;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<List<LibraryVolume?>> rows = libraryShelfRows(volumes);

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _label(context, strings, colors),
          Container(
            key: boxKey,
            padding: libraryShelfBoxPadding,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(
                Radius.circular(libraryShelfBoxRadius),
              ),
              gradient: LinearGradient(
                // `180deg` in CSS zeigt nach unten.
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: libraryShelfBoxColors,
              ),
            ),
            child: Column(
              children: <Widget>[
                for (int row = 0; row < rows.length; row++)
                  _row(context, strings, rows[row], row),
              ],
            ),
          ),
          if (isKnown) ...<Widget>[
            const SizedBox(height: tapHintSpacing),
            Text(
              strings.text('wallet.shelfTap'),
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 12,
                color: colors.ink2,
              ),
            ),
          ],
          if (moreVolumes.isNotEmpty) ...<Widget>[
            const SizedBox(height: moreCitiesSpacing),
            LibraryMoreCities(volumes: moreVolumes, onOpen: onOpenVolume),
          ],
        ],
      ),
    );
  }

  Widget _label(BuildContext context, AppStrings strings, FactColors colors) {
    final Widget label = Text(
      strings.text('wallet.shelfLabel').toUpperCase(),
      style: FactTypography.mono.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: 11,
        letterSpacing: 1.5,
        color: colors.ink2,
      ),
    );
    final Widget count = Text(
      // Gezählt werden die Bände, nicht die Leerplätze.
      isKnown ? strings.plural('wallet.volsN', volumes.length) : '',
      style: FactTypography.heading.copyWith(
        fontWeight: FontWeight.w900,
        fontSize: 12,
        color: colors.ink2,
      ),
    );
    return Padding(
      padding: labelPadding,
      // Bei großer Schrift ist neben den Wörtern kein Platz für die Linie.
      child: MediaQuery.textScalerOf(context).scale(10) > 15
          ? Wrap(spacing: labelGap * 2, children: <Widget>[label, count])
          : Row(
              children: <Widget>[
                label,
                const SizedBox(width: labelGap),
                Expanded(child: Container(height: 1, color: colors.border)),
                const SizedBox(width: labelGap),
                count,
              ],
            ),
    );
  }

  Widget _row(
    BuildContext context,
    AppStrings strings,
    List<LibraryVolume?> row,
    int rowIndex,
  ) => Padding(
    padding: EdgeInsets.only(top: rowIndex > 0 ? libraryRowTopPadding : 0),
    child: Stack(
      // Das Brett ragt links und rechts über die Reihe hinaus
      // (`left: -8, right: -8`), und der Regalkasten hat innen 14 Pixel
      // Luft. Ohne `Clip.none` schnitte der Stapel genau diesen Überstand
      // ab, und das Brett endete an der Buchkante.
      clipBehavior: Clip.none,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: libraryRowBottomPadding),
          child: Row(
            // `alignItems: 'flex-end'` (`screen-wallet.jsx:940`): die Bücher
            // stehen auf dem Brett, und weil sie unterschiedlich hoch sind,
            // ragen sie oben ungleich weit hinauf.
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int column = 0; column < row.length; column++) ...<Widget>[
                if (column > 0) const SizedBox(width: libraryBookGap),
                Expanded(
                  child: _slot(context, strings, row[column], rowIndex, column),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: -libraryShelfBoardOverhang,
          right: -libraryShelfBoardOverhang,
          // Die Bücher stehen darauf. Vorher lag das Brett auf ihrem Fuß und
          // schnitt die Bandnummer an (E-337); in der Quelle schweben sie
          // fünf Pixel darüber.
          bottom: libraryRowBottomPadding - libraryShelfBoardHeight,
          height: libraryShelfBoardHeight,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(
                Radius.circular(libraryShelfBoardRadius),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: libraryShelfBoardStops,
                colors: libraryShelfBoardColors,
              ),
            ),
            child: SizedBox.expand(),
          ),
        ),
      ],
    ),
  );

  Widget _slot(
    BuildContext context,
    AppStrings strings,
    LibraryVolume? volume,
    int rowIndex,
    int columnIndex,
  ) {
    if (volume == null) {
      return _emptySlot(context, strings, rowIndex, columnIndex);
    }
    final void Function(LibraryVolume)? open = onOpenVolume;
    return LibraryBookSpine(
      volume: volume,
      volumeNumber: libraryVolumeNumber(
        volume,
        rowIndex: rowIndex,
        columnIndex: columnIndex,
      ),
      onTap: open == null ? null : () => open(volume),
    );
  }

  Widget _emptySlot(
    BuildContext context,
    AppStrings strings,
    int rowIndex,
    int columnIndex,
  ) => SizedBox(
    key: emptySlotKey(rowIndex, columnIndex),
    height: librarySpineGrowth(context) * libraryEmptySlotHeight,
    child: CustomPaint(
      painter: const DashedBorderPainter(
        color: libraryEmptySlotBorderColor,
        borderRadius: libraryBookRadius,
        // `2px dashed`, `screen-wallet.jsx:948`.
        strokeWidth: 2,
      ),
      child: Center(
        child: RotatedBox(
          quarterTurns: 3,
          child: Text(
            strings.text('wallet.shelfEmpty').toUpperCase(),
            textScaler: librarySpineScaler(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FactTypography.mono.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 11,
              letterSpacing: 1.2,
              color: libraryEmptySlotTextColor,
            ),
          ),
        ),
      ),
    ),
  );
}
