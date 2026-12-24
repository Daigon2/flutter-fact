/// Die Lücken-Zeile mit „Auf der Karte suchen“ (P63),
/// `02_Frontend/app/screen-wallet.jsx:232-252` (`WltGapCta`).
///
/// Steht im Inhaltsverzeichnis, solange in der Stadt etwas fehlt, und auf dem
/// Deckel eines noch leeren Bands, damit er keine Sackgasse ist (`:543-545`).
///
/// Abweichungen von der Quelle:
///
/// * Der Verlauf des Knopfes ist dunkler ([libraryReaderButtonColors], J45):
///   Weiß auf `#FF6B3D` misst 2,8 : 1.
/// * Wohin die Karte fliegt, entscheidet der Aufrufer. Die Quelle schaltet
///   nur auf den Karten-Reiter (`onNav('map')`), und wer in München steht und
///   den Band Göttingen offen hat, sieht dort keine einzige der fehlenden
///   Geschichten (E-165).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „N Geschichten in Stadt warten noch auf dich“ und der Weg zur Karte.
class LibraryGapRow extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const LibraryGapRow({
    required this.missing,
    required this.cityName,
    required this.onFindOnMap,
    this.onDark = false,
    super.key,
  });

  /// Die Kennung der Zeile, für Tests.
  static const Key rowKey = Key('library-gap-row');

  /// Die Kennung des Knopfes, für Tests.
  static const Key buttonKey = Key('library-gap-find');

  /// Wie viele Geschichten der Stadt noch fehlen.
  final int missing;

  /// Der Name der Stadt in der Sprache der App.
  final String cityName;

  /// Der Weg zur Karte.
  final VoidCallback onFindOnMap;

  /// Auf dem farbigen Deckel (`onDark`) statt auf der Seite.
  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Container(
      key: rowKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: onDark ? const Color(0x47000000) : colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(
          color: onDark ? const Color(0x38FFFFFF) : colors.border2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LibraryWholeWordText(
            strings.plural(
              'wallet.gapWaiting',
              missing,
              params: <String, String>{'city': cityName},
            ),
            style: FactTypography.bodyText.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              height: 1.4,
              color: onDark ? const Color(0xFFFFFFFF) : colors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            button: true,
            container: true,
            child: TapArea(
              key: buttonKey,
              behavior: HitTestBehavior.opaque,
              onTap: onFindOnMap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: libraryRedPillDecoration(),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: SymbolText(
                        strings.text('wallet.findOnMap'),
                        symbol: AppSymbols.foldedMap,
                        style: FactTypography.heading.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
