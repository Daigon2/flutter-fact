/// „N weitere Städte entdecken“ unter dem Regal, zum Aufklappen
/// (`02_Frontend/app/screen-wallet.jsx`, `otherCities`).
///
/// Im Regal stehen nur Städte, in denen schon etwas gesammelt ist. Alle
/// anderen liegen hier, damit sie zu finden sind, ohne das Regal zu füllen.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die aufklappbare Zeile.
class LibraryMoreCities extends ConsumerStatefulWidget {
  /// Erzeugt die Zeile für [volumes], das nicht leer sein darf.
  const LibraryMoreCities({required this.volumes, this.onOpen, super.key});

  /// Die Kennung der Zeile zum Aufklappen, für Tests.
  static const Key toggleKey = Key('library-more-cities');

  /// Die Kennung einer Stadt darin, für Tests.
  static Key cityKey(String key) => Key('library-more-city-$key');

  /// Wie lange der Pfeil sich dreht, `transition: transform 0.2s`.
  static const Duration turnDuration = Duration(milliseconds: 200);

  /// Die Bände ohne eine gesammelte Geschichte, in Regalfolge.
  final List<LibraryVolume> volumes;

  /// Was der Tipp auf eine Stadt auslöst.
  final void Function(LibraryVolume volume)? onOpen;

  @override
  ConsumerState<LibraryMoreCities> createState() => _LibraryMoreCitiesState();
}

class _LibraryMoreCitiesState extends ConsumerState<LibraryMoreCities> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String label = strings.plural(
      'wallet.moreCitiesN',
      widget.volumes.length,
    );
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        side: BorderSide(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            key: LibraryMoreCities.toggleKey,
            button: true,
            container: true,
            expanded: _open,
            label: label,
            excludeSemantics: true,
            onTap: _toggle,
            child: InkWell(
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    spacing: 10,
                    children: <Widget>[
                      const TonedSymbol(AppSymbols.compass, size: 25),
                      Expanded(
                        child: LibraryWholeWordText(
                          label,
                          style: FactTypography.heading.copyWith(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : LibraryMoreCities.turnDuration,
                        curve: Curves.ease,
                        child: SymbolIcon(
                          TextSymbols.chevronDown,
                          size: MediaQuery.textScalerOf(context).scale(18),
                          colors: SymbolColors.ink(colors.ink2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final LibraryVolume volume in widget.volumes)
                    _city(strings, colors, volume),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _toggle() => setState(() => _open = !_open);

  Widget _city(AppStrings strings, FactColors colors, LibraryVolume volume) {
    final void Function(LibraryVolume)? open = widget.onOpen;
    final TextStyle style = FactTypography.heading.copyWith(
      fontWeight: FontWeight.w800,
      fontSize: 13,
      color: colors.ink,
    );
    return Semantics(
      key: LibraryMoreCities.cityKey(volume.cityKey),
      button: true,
      container: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: open == null ? null : () => open(volume),
        child: Container(
          // Die Quelle hat 40, die Tippfläche braucht 48.
          margin: libraryTapMargin,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.border2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(
                    0xFF000000 |
                        int.parse(volume.palette.color.substring(1), radix: 16),
                  ),
                ),
              ),
              Flexible(
                child: LibraryWholeWordText(
                  volume.nameIn(strings.language.code),
                  style: style,
                ),
              ),
              Text(
                '· ${volume.total}',
                style: style.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
