/// Die Kopfkarte des Reiseführers, `02_Frontend/app/screen-wallet.jsx:806-902`.
///
/// Ein roter Verlauf mit der Zahl der gesammelten Geschichten, zwei
/// Merkmal-Chips und, wer in der Rangliste steht, einer Rang-Pille.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kopfkarte über dem Regal.
class LibraryHeaderCard extends ConsumerWidget {
  /// Erzeugt die Kopfkarte.
  const LibraryHeaderCard({
    required this.collectedCount,
    required this.cityCount,
    this.medalsEarned = 0,
    this.rank,
    this.onRankTap,
    super.key,
  });

  /// Die Kennung der Karte, für Tests.
  static const Key cardKey = Key('library-header-card');

  /// Die Kennung der Rang-Pille, für Tests.
  static const Key rankKey = Key('library-header-rank');

  /// Die Kennung des Städte-Chips, für Tests.
  static const Key cityChipKey = Key('library-header-chip-cities');

  /// Die Kennung des Medaillen-Chips, für Tests.
  static const Key medalChipKey = Key('library-header-chip-medals');

  /// Wie viele Fakten insgesamt gesammelt sind.
  ///
  /// Kommt aus `collectedFactCountProvider`, und dort steht, warum die Quelle
  /// hier das Doppelte anzeigt (E-74).
  final int collectedCount;

  /// In wie vielen Städten schon etwas gesammelt ist.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final int? cityCount;

  /// Wie viele Medaillen verdient sind, `medalsEarned` in
  /// `screen-wallet.jsx:908-911`. Die Quelle zeigt hier Medaillen statt
  /// Trophäen (P23). Die Zahl kommt vom Server (`earnedMedalCountProvider`,
  /// über die Komposition); ohne Konto ist sie `0`.
  ///
  /// `null` heißt unbekannt, wie bei [cityCount].
  final int? medalsEarned;

  /// Der eigene Platz in der Rangliste, oder `null`: Gäste, ohne Netz, ohne
  /// Punkte. Dann fehlt die Pille, wie in der Quelle (`{myRank && …}`,
  /// `screen-wallet.jsx:888`).
  final int? rank;

  /// Was das Antippen der Rang-Pille auslöst, in der Quelle `onNav('profil')`
  /// (`:889`).
  final VoidCallback? onRankTap;

  /// Der Außenabstand, `4px 18px 18px` (`screen-wallet.jsx:807`).
  static const EdgeInsets padding = EdgeInsets.fromLTRB(18, 4, 18, 18);

  /// Der Abstand über der Chip-Zeile (`screen-wallet.jsx:865`).
  static const double chipRowSpacing = 14;

  /// Der Abstand zwischen zwei Chips (`screen-wallet.jsx:865`).
  static const double chipGap = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;

    return Padding(
      padding: padding,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(libraryHeaderRadius)),
          boxShadow: <BoxShadow>[libraryHeaderShadow],
        ),
        child: ClipRRect(
          // `overflow: 'hidden'` (`screen-wallet.jsx:808`): die beiden
          // Deko-Kreise ragen über den Rand und werden an der runden Ecke
          // abgeschnitten. Ohne den Schnitt stünden sie als Kugeln daneben.
          borderRadius: const BorderRadius.all(
            Radius.circular(libraryHeaderRadius),
          ),
          child: Container(
            key: cardKey,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                // `135deg` in CSS zeigt von links oben nach rechts unten.
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: libraryHeaderColors,
              ),
            ),
            child: Stack(
              children: <Widget>[
                const Positioned(
                  right: -30,
                  top: -38,
                  child: _DecoCircle(size: 130, color: Color(0x0FFFFFFF)),
                ),
                const Positioned(
                  right: 28,
                  bottom: -18,
                  child: _DecoCircle(size: 56, color: Color(0x0DFFFFFF)),
                ),
                Padding(
                  padding: libraryHeaderPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _topRow(context, strings),
                      const SizedBox(height: chipRowSpacing),
                      _chips(strings, colors),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topRow(BuildContext context, AppStrings strings) {
    final Widget text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          strings.text('wallet.libraryKicker').toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 11,
            letterSpacing: 1.5,
            color: libraryHeaderKickerColor,
          ),
        ),
        const SizedBox(height: 6),
        _title(strings),
      ],
    );
    final int? rank = this.rank;
    if (rank == null) {
      return text;
    }
    final Widget pill = _rankPill(strings, rank);
    // Bei großer Schrift bliebe neben der Pille kein Platz, der Titel bräche
    // mitten im Wort um. Dann steht sie darunter.
    if (MediaQuery.textScalerOf(context).scale(14) > 19) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: <Widget>[text, pill],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: <Widget>[
        Expanded(child: text),
        pill,
      ],
    );
  }

  /// Die große Zeile, `screen-wallet.jsx:837-846`.
  ///
  /// Zwei Zeilen mit einem festen Umbruch (`<br/>`), die Zahl vorn in der
  /// Quelle golden, hier weiß (J47). Der Umbruch steht in der Quelle und ist
  /// deshalb kein Ergebnis der Textbreite.
  ///
  /// Bei großer Schrift wird sie kleiner statt „Geschicht/en“ zu trennen
  /// (P123, E-361).
  Widget _title(AppStrings strings) {
    final TextStyle style = TextStyle(
      fontFamily: FactFont.display,
      fontWeight: FontWeight.w900,
      fontSize: 28,
      height: 1.05,
      letterSpacing: FactTypography.displayTracking(28),
      color: const Color(0xFFFFFFFF),
    );
    final TextSpan title = TextSpan(
      children: <InlineSpan>[
        TextSpan(
          text: '$collectedCount',
          style: const TextStyle(color: libraryHeaderNumberColor),
        ),
        TextSpan(
          text: ' ${strings.plural('wallet.storiesWord', collectedCount)}\n',
        ),
        TextSpan(text: strings.text('wallet.fromYourCities')),
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) => Text.rich(
        title,
        style: style,
        textScaler: libraryWholeWordScaler(
          context,
          title.toPlainText(),
          style: style,
          width: constraints.maxWidth,
        ),
      ),
    );
  }

  /// Der eigene Platz, `screen-wallet.jsx:888-899`. Ein Tipp führt zur
  /// Rangliste im Profil.
  Widget _rankPill(AppStrings strings, int rank) => Semantics(
    container: true,
    button: true,
    label: strings.text(
      'wallet.rankAria',
      params: <String, String>{'n': '$rank'},
    ),
    excludeSemantics: true,
    onTap: onRankTap,
    child: TapArea(
      key: rankKey,
      onTap: onRankTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: libraryChipColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x47FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '#$rank',
              style: FactTypography.emphasis.copyWith(
                fontSize: 14,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(width: 6),
            const _CardSymbol(AppSymbols.trophy, size: 20),
          ],
        ),
      ),
    ),
  );

  Widget _chips(AppStrings strings, FactColors colors) => Wrap(
    spacing: chipGap,
    runSpacing: chipGap,
    children: <Widget>[
      _chip(
        strings,
        cityChipKey,
        AppSymbols.city,
        cityCount,
        'wallet.citiesWord',
      ),
      _chip(
        strings,
        medalChipKey,
        AppSymbols.medal,
        medalsEarned,
        'wallet.medalsWord',
      ),
    ],
  );

  static Widget _chip(
    AppStrings strings,
    Key key,
    AppSymbol symbol,
    int? count,
    String wordKey,
  ) {
    final String word = strings.plural(wordKey, count ?? 0);
    final Widget chip = _Chip(
      key: key,
      symbol: symbol,
      value: '${count ?? '–'}',
      label: word,
    );
    return count != null
        ? chip
        : Semantics(
            container: true,
            label: strings.text(
              'standing.unknownAria',
              params: <String, String>{'what': word},
            ),
            excludeSemantics: true,
            child: chip,
          );
  }
}

/// Ein Zeichen auf der farbigen Karte: weiß, der zweite Ton gelb wie die
/// Zahlen. Es wächst mit der Schrift, aber nur ein Stück.
class _CardSymbol extends StatelessWidget {
  const _CardSymbol(this.symbol, {required this.size});

  final AppSymbol symbol;
  final double size;

  @override
  Widget build(BuildContext context) => SymbolIcon(
    symbol,
    size: MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.8).scale(size),
    colors: const SymbolColors(
      main: Color(0xFFFFFFFF),
      light: libraryHeaderNumberColor,
    ),
  );
}

/// Einer der beiden Deko-Kreise, `screen-wallet.jsx:820-828`.
class _DecoCircle extends StatelessWidget {
  const _DecoCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

/// Ein Merkmal-Chip in der Kopfkarte, `screen-wallet.jsx:866-877`.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.symbol,
    required this.value,
    required this.label,
    super.key,
  });

  final AppSymbol symbol;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    // `padding: '5px 12px 5px 10px'`, links schmaler wegen des Zeichens.
    padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
    decoration: BoxDecoration(
      color: libraryChipColor,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: libraryChipBorderColor),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _CardSymbol(symbol, size: 19),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: value,
                    style: const TextStyle(color: libraryHeaderNumberColor),
                  ),
                  TextSpan(text: ' $label'),
                ],
              ),
              style: FactTypography.heading.copyWith(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                letterSpacing: 0.3,
                color: const Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
