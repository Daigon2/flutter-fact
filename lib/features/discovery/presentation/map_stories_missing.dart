import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob die Karte leer ist, weil sich die Geschichten nicht laden ließen
/// (P121, E-553). Während eines neuen Versuchs bleibt es dabei, sonst
/// blinkte der Hinweis.
final storiesMissingProvider = Provider<bool>(
  (ref) => ref.watch(
    allFactsProvider.select((facts) => facts.hasError && !facts.hasValue),
  ),
);

/// Der ruhige Hinweis dazu, mit einem Knopf. Nachgeladen wird auch ohne ihn
/// (`load_recovery.dart`).
class MapStoriesMissing extends ConsumerWidget {
  /// Erzeugt den Hinweis.
  const MapStoriesMissing({required this.palette, super.key});

  /// Der Knopf, für Tests.
  static const Key retryKey = Key('map-stories-retry');

  /// Die Farben der Pillen auf der Karte.
  final LocationStatusPalette palette;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final bool isLoading = ref.watch(
      allFactsProvider.select((facts) => facts.isLoading),
    );
    final VoidCallback? retry = isLoading
        ? null
        : () => ref.read(loadRecoveryProvider).retryNow(also: allFactsProvider);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        decoration: BoxDecoration(
          color: palette.pillBackground,
          border: Border.all(color: palette.pillBorder),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.14),
              offset: Offset(0, 4),
              blurRadius: 16,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Semantics(
              liveRegion: true,
              child: WholeWordText(
                ref.watch(failedTextProvider('map.stories.failed')),
                textAlign: TextAlign.center,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  height: 1.4,
                  color: palette.text,
                ),
              ),
            ),
            TextButton(
              key: retryKey,
              onPressed: retry,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: palette.text,
                disabledForegroundColor: palette.laterText,
                textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
              ),
              child: WholeWordText(
                strings.text(isLoading ? 'rally.ui.loading' : 'rally.ui.retry'),
                style: FactTypography.emphasis.copyWith(fontSize: 15),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
