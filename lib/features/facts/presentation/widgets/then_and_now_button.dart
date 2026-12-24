import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/play_symbol_colors.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Damals & Heute“ auf der Fakt-Seite (`screen-fact.jsx:702-719`), nur bei
/// einem gesammelten Fakt mit Damals-Bild. Sonst steht hier nichts, auch nach
/// einer Störung: ob es ein Bild gäbe, weiß die App dann nicht.
class ThenAndNowButton extends ConsumerWidget {
  /// Erzeugt den Knopf zum Fakt [factId].
  const ThenAndNowButton({
    required this.factId,
    required this.onOpen,
    super.key,
  });

  /// Der Fakt.
  final FactId factId;

  /// Öffnet das Bild.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isFactCollectedProvider(factId)) ||
        ref.watch(thenAndNowProvider(factId)).value == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactDetailPalette palette = FactDetailPalette.of(
      Theme.of(context).brightness,
    );
    final BorderRadius corners = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: palette.border),
        ),
        child: Semantics(
          container: true,
          button: true,
          child: InkWell(
            borderRadius: corners,
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: <Widget>[
                  SymbolIcon(
                    PlaySymbols.thenAndNow,
                    size: math.min(
                      MediaQuery.textScalerOf(context).scale(28),
                      44,
                    ),
                    colors: playSymbolColors(
                      PlaySymbols.thenAndNow,
                      Theme.of(context).brightness,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        WholeWordText(
                          strings.text('dh.button'),
                          style: FactTypography.emphasis.copyWith(
                            fontSize: 15,
                            color: palette.ink,
                          ),
                        ),
                        const SizedBox(height: 1),
                        WholeWordText(
                          strings.text('thenAndNow.hint'),
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 13,
                            color: palette.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.arrow_forward, size: 20, color: palette.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
