/// Der Abschnitt „Gemerkt“ der Bibliothek, `screen-wallet.jsx:1101-1133` am
/// Stand `e24d67d` (P09c).
///
/// Die Reihenfolge ist die des Merkens. Fakten, die es nicht mehr gibt, fehlen
/// still, wie in der Quelle.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Überschrift, Anzahl und eine Zeile je gemerktem Fakt.
class LibrarySavedSection extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const LibrarySavedSection({required this.onOpen, super.key});

  /// Die Kennung des Hinweises „noch nichts gemerkt“, für Tests.
  static const Key emptyKey = Key('library-saved-empty');

  /// Die Kennung einer Zeile, für Tests.
  static Key rowKey(int factId) => Key('library-saved-$factId');

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(14));

  /// Der Tipp auf eine Zeile.
  final void Function(Fact fact, {required bool isCollected}) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Fact>? saved = ref.watch(librarySavedFactsProvider);
    if (saved == null) {
      // Es gibt Gemerktes, aber die Fakten dazu fehlen gerade. „Noch nichts
      // gemerkt“ wäre falsch.
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Row(
              children: <Widget>[
                WholeWordText(
                  strings.text('wallet.savedLabel').toUpperCase(),
                  style: FactTypography.mono.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: colors.ink2,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Container(height: 1, color: colors.border)),
                const SizedBox(width: 8),
                WholeWordText(
                  '${saved.length}',
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
          if (saved.isEmpty)
            CustomPaint(
              key: emptyKey,
              foregroundPainter: DashedBorderPainter(
                color: colors.border2,
                borderRadius: _radius,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: _radius,
                ),
                child: Row(
                  spacing: 12,
                  children: <Widget>[
                    const TonedSymbol(AppSymbols.bookmark, size: 28),
                    Expanded(
                      child: WholeWordText(
                        strings.text('wallet.savedEmpty'),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 14,
                          height: 1.45,
                          color: colors.ink2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          for (int i = 0; i < saved.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            _SavedRow(fact: saved[i], onOpen: onOpen),
          ],
        ],
      ),
    );
  }
}

class _SavedRow extends ConsumerWidget {
  const _SavedRow({required this.fact, required this.onOpen});

  final Fact fact;
  final void Function(Fact fact, {required bool isCollected}) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AppLanguage language = ref.watch(appLanguageProvider);
    final FactColors colors = context.factColors;
    final bool isCollected = ref.watch(isFactCollectedProvider(fact.id));
    final String? cityKey = libraryCityKeyOf(fact);
    final String? city = ref
        .watch(libraryShelfProvider)
        .value
        ?.where((LibraryVolume volume) => volume.cityKey == cityKey)
        .firstOrNull
        ?.nameIn(language.code);
    final String state = strings.text(
      isCollected ? 'wallet.savedCollected' : 'wallet.savedNotCollected',
    );
    return Semantics(
      container: true,
      button: true,
      child: TapArea(
        key: LibrarySavedSection.rowKey(fact.id.value),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(fact, isCollected: isCollected),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: LibrarySavedSection._radius,
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: <Widget>[
              const TonedSymbol(AppSymbols.bookmark, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ClampedText(
                      fact
                              .contentFor(
                                language.code,
                                fallbackLanguageCode: AppLanguage.fallback.code,
                              )
                              .title ??
                          '',
                      style: FactTypography.heading.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        height: 1.2,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    WholeWordText(
                      city == null ? state : '$city · $state',
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 12,
                        color: colors.ink2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: Text(
                  '›',
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    color: colors.ink2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
