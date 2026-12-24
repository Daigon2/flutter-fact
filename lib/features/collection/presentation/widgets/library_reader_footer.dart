/// Die Fußleiste der Buchseite,
/// `02_Frontend/app/screen-wallet.jsx:1757-1800`.
///
/// Drei Dinge in einer Reihe: zurückblättern, wo man ist, weiterblättern.
///
/// ## Ein Knopf am Ende der Folge bleibt stehen
///
/// `opacity: prev ? 1 : 0.3` und `background: prev ? gradient : transparent`
/// (`:1768-1772`): der Knopf verschwindet nicht, er wird blass und
/// durchsichtig. Das ist dieselbe Entscheidung wie beim verschlossenen Kapitel
/// in `library_chapters_view.dart` und derselbe Grund: eine Fläche, die
/// verschwindet, verschiebt alles daneben, und der Leser verliert die Stelle.
///
/// ## Die Seitenzahl zählt den Zusammenhang, nicht den Band
///
/// Wer Kapitel III öffnet, sieht hier „S. 1 / 4" und nicht „S. 7 / 23". Warum das kein Widerspruch zur Seitenzahl
/// in der Kapitelliste ist, steht im Kopf von `library_reader.dart`.
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Fußleiste mit den beiden Blätter-Knöpfen und der Seitenzahl.
class LibraryReaderFooter extends ConsumerWidget {
  /// Erzeugt die Fußleiste für [page].
  const LibraryReaderFooter({
    required this.page,
    required this.palette,
    required this.cityColor,
    this.onPrevious,
    this.onNext,
    super.key,
  });

  /// Die Kennung des Zurück-Knopfs, für Tests.
  static const Key previousKey = Key('library-reader-previous');

  /// Die Kennung des Weiter-Knopfs, für Tests.
  static const Key nextKey = Key('library-reader-next');

  /// Die Kennung der Seitenzahl, für Tests.
  static const Key counterKey = Key('library-reader-counter');

  /// Die Kennung des Fortschrittsbalkens, für Tests.
  static const Key progressKey = Key('library-reader-progress');

  /// Die offene Seite mit ihren Nachbarn.
  final LibraryReaderPage page;

  /// Die Farben des Buchpapiers.
  final LibraryReaderPalette palette;

  /// Die Farbe der Stadt, für die Trennlinie oben.
  final Color cityColor;

  /// Eine Seite zurück. `null`, wenn es keine gibt.
  final VoidCallback? onPrevious;

  /// Eine Seite weiter. `null`, wenn es keine gibt.
  final VoidCallback? onNext;

  /// Die Deckkraft der Trennlinie oben, `${city.color}22` (`:1760`).
  static const int borderAlpha = 0x22;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);

    final String counter = strings.text(
      'wallet.pageOf',
      params: <String, String>{'n': '${page.number}', 'total': '${page.count}'},
    );
    final Widget previous = _TurnButton(
      disabledInk: palette.metaInk,
      buttonKey: previousKey,
      label: strings.text('reader.prev'),
      chevron: '‹',
      chevronLeading: true,
      onTap: onPrevious,
    );
    final Widget next = _TurnButton(
      disabledInk: palette.metaInk,
      buttonKey: nextKey,
      label: strings.text('reader.next'),
      chevron: '›',
      chevronLeading: false,
      onTap: onNext,
    );
    final Widget count = _Counter(
      page: page,
      text: counter,
      ink: palette.metaInk,
    );

    return Container(
      constraints: const BoxConstraints(minHeight: libraryReaderFooterHeight),
      padding: libraryReaderFooterPadding.copyWith(
        bottom: math.max(
          libraryReaderFooterPadding.bottom,
          MediaQuery.paddingOf(context).bottom,
        ),
      ),
      decoration: BoxDecoration(
        color: palette.footer,
        border: Border(
          top: BorderSide(color: cityColor.withAlpha(borderAlpha)),
        ),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double needed =
              _TurnButton.widthOf(context, strings.text('reader.prev')) +
              _TurnButton.widthOf(context, strings.text('reader.next')) +
              _Counter.widthOf(context, counter);
          if (needed <= constraints.maxWidth) {
            return Row(
              children: <Widget>[
                previous,
                Expanded(child: count),
                next,
              ],
            );
          }
          // Bei großer Schrift steht die Seitenzahl über den Knöpfen; in einer
          // Reihe lief sie um 73 Pixel über den Rand (E-360).
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              count,
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(fit: BoxFit.scaleDown, child: previous),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(fit: BoxFit.scaleDown, child: next),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Die Seitenzahl mit ihrem Balken (`screen-wallet.jsx:1777-1786`).
class _Counter extends StatelessWidget {
  const _Counter({required this.page, required this.text, required this.ink});

  final LibraryReaderPage page;

  /// „S. 2 / 3“.
  final String text;

  /// Die Farbe der Seitenzahl und des Balkens.
  final Color ink;

  static final TextStyle _style = FactTypography.mono.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );

  /// Wie breit die Seitenzahl in einer Zeile wird, mit etwas Luft.
  static double widthOf(BuildContext context, String text) =>
      longestWordWidth(context, text.replaceAll(' ', '\u00A0'), _style) + 12;

  @override
  Widget build(BuildContext context) {
    // `pageInTotal / totalInContext * 100`, hier als Bruch. Bei einer leeren
    // Folge käme eine Division durch null heraus; die Quelle fängt das mit
    // `totalInContext > 0 ? … : 0` ab (`:1784`). Der Fall ist hier
    // unerreichbar, weil eine Seite ohne Folge nicht entsteht, und genau
    // deshalb steht die Klammer da: sie ist eine Zusicherung und kein Zweig.
    final double progress = page.count > 0 ? page.number / page.count : 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          text,
          key: LibraryReaderFooter.counterKey,
          textAlign: TextAlign.center,
          style: _style.copyWith(color: ink),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            key: LibraryReaderFooter.progressKey,
            width: libraryReaderProgressWidth,
            height: libraryReaderProgressHeight,
            child: ColoredBox(
              color: libraryReaderProgressTrackColor,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress,
                child: ColoredBox(color: ink),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Einer der beiden Blätter-Knöpfe (`screen-wallet.jsx:1765-1799`).
class _TurnButton extends StatelessWidget {
  const _TurnButton({
    required this.disabledInk,
    required this.buttonKey,
    required this.label,
    required this.chevron,
    required this.chevronLeading,
    required this.onTap,
  });

  /// Die Schrift ohne Nachbarseite. Weiß wie in der Quelle wäre auf dem
  /// hellen Papier nicht zu sehen.
  final Color disabledInk;

  final Key buttonKey;
  final String label;
  final String chevron;
  final bool chevronLeading;
  final VoidCallback? onTap;

  static const TextStyle _labelStyle = TextStyle(
    fontFamily: FactFont.display,
    fontWeight: FontWeight.w900,
    fontSize: 13,
    letterSpacing: 0.3,
    color: Colors.white,
  );

  static const TextStyle _chevronStyle = TextStyle(
    fontFamily: FactFont.display,
    fontWeight: FontWeight.w900,
    fontSize: 18,
    height: 1,
    color: Colors.white,
  );

  static const double _gap = 6;
  static const double _side = 16;

  /// Wie breit der Knopf mit [label] wird, samt Rand.
  static double widthOf(BuildContext context, String label) =>
      longestWordWidth(context, label, _labelStyle) +
      longestWordWidth(context, '›', _chevronStyle) +
      _gap +
      2 * _side +
      2;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color ink = enabled ? Colors.white : disabledInk;
    final Widget chevronText = Text(
      chevron,
      style: _chevronStyle.copyWith(color: ink),
    );

    return Opacity(
      opacity: enabled ? 1 : libraryReaderDisabledOpacity,
      child: Semantics(
        button: true,
        enabled: enabled,
        container: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: TapArea(
          key: buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            margin: libraryTapMargin,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(
              horizontal: _side,
              vertical: 10,
            ),
            decoration: enabled
                ? libraryRedPillDecoration(
                    shadows: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x4DE8380D),
                        offset: Offset(0, 2),
                        blurRadius: 6,
                      ),
                    ],
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _gap,
              children: <Widget>[
                if (chevronLeading) chevronText,
                Text(label, style: _labelStyle.copyWith(color: ink)),
                if (!chevronLeading) chevronText,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
