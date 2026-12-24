import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/presentation/widgets/city_heading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Was jemand im Städte-Blatt gewählt hat.
///
/// Das Blatt führt nichts davon aus: die Kamera gehört der Karte, und das
/// Intro öffnet die App-Komposition (Regel 8).
sealed class CityOverviewChoice {
  const CityOverviewChoice(this.city);

  /// Die gewählte Stadt.
  final City city;
}

/// Zur Stadt fliegen. Sie hat einen Mittelpunkt.
final class CityFlightChoice extends CityOverviewChoice {
  /// Zu [city].
  const CityFlightChoice(super.city);
}

/// Das Stadt-Intro ansehen. Die Stadt hat eins.
final class CityIntroChoice extends CityOverviewChoice {
  /// Das Intro zu [city].
  const CityIntroChoice(super.city);
}

/// Öffnet das Städte-Blatt (P42), `MapCitySheet` in
/// `screen-map.jsx:849-905`. Liefert `null`, wenn nichts gewählt wurde.
Future<CityOverviewChoice?> showCityOverviewSheet(BuildContext context) {
  final _SheetColors colors = _SheetColors.of(context);
  return showModalBottomSheet<CityOverviewChoice>(
    context: context,
    // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.background,
    barrierColor: const Color(0x61000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    constraints: BoxConstraints(
      maxWidth: PageColumn.reading,
      maxHeight: MediaQuery.sizeOf(context).height * 0.78,
    ),
    builder: (BuildContext context) => const CityOverviewSheet(),
  );
}

/// Die Farben des Blatts, `screen-map.jsx:857-860`.
final class _SheetColors {
  const _SheetColors({
    required this.background,
    required this.ink,
    required this.soft,
    required this.line,
  });

  factory _SheetColors.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const _SheetColors(
          background: Color(0xFF1C1814),
          ink: Color(0xFFFDF5E8),
          soft: Color(0xB3FDF5E8),
          line: Color(0x24FDF5E8),
        )
      : const _SheetColors(
          background: Color(0xFFFFFDF8),
          ink: Color(0xFF1A1208),
          soft: Color(0xB31A1208),
          line: Color(0x1F1A1208),
        );

  final Color background;
  final Color ink;
  final Color soft;
  final Color line;

  /// [_accent] als Schrift auf [background] (P67): `#E8380D` maß auf
  /// `#FFFDF8` 4,1 : 1 und auf `#1C1814` 4,2.
  Color get accentText => readableInkOn(_accent, grounds: <Color>[background]);
}

const Color _accent = Color(0xFFE8380D);

/// Der Inhalt des Blatts.
class CityOverviewSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const CityOverviewSheet({super.key});

  /// „Nochmal versuchen“ nach einem gescheiterten Laden.
  static const Key retryKey = ValueKey<String>('city-overview-retry');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final _SheetColors colors = _SheetColors.of(context);
    final AsyncValue<List<CityOverviewEntry>> overview = ref.watch(
      cityOverviewProvider,
    );
    final List<CityOverviewEntry> entries =
        overview.value ?? const <CityOverviewEntry>[];
    // Die Stadt, die die Pille nennt. Auf sie bezieht sich auch das Intro.
    final City? shown = ref.watch(currentCityProvider);
    final City? here = ref.watch(positionCityProvider);
    final String title = entries.isEmpty
        ? strings.text('map.cities.titleUnknown')
        : strings.text(
            entries.length == 1
                ? 'map.cities.title.one'
                : 'map.cities.title.other',
            params: <String, String>{'n': '${entries.length}'},
          );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: title,
      explicitChildNodes: true,
      // Alles in einer Liste: bei Schrift 2.0 auf einem kleinen Gerät bliebe
      // unter einem festen Kopf keine Zeile mehr sichtbar.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.line,
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              spacing: 8,
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    header: true,
                    child: CityHeading(
                      title,
                      style: FactTypography.emphasis.copyWith(
                        fontSize: 20,
                        color: colors.ink,
                      ),
                    ),
                  ),
                ),
                _CloseButton(
                  label: strings.text('common.close'),
                  colors: colors,
                ),
              ],
            ),
            if (entries.isNotEmpty)
              WholeWordText(
                strings.text('map.cities.sub'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  color: colors.soft,
                ),
              ),
            if (shown != null && cityIntroOf(shown.slug) != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _IntroButton(
                  label: strings.text(
                    'map.cities.intro',
                    params: <String, String>{
                      'city': shown.nameIn(strings.language.code),
                    },
                  ),
                  onTap: () =>
                      context.pop<CityOverviewChoice>(CityIntroChoice(shown)),
                ),
              ),
            const SizedBox(height: 8),
            if (entries.isNotEmpty)
              for (final CityOverviewEntry entry in entries)
                _CityRow(
                  entry: entry,
                  isHere: entry.city.id == here?.id,
                  strings: strings,
                  colors: colors,
                )
            else
              _Notice(
                text: overview.hasError
                    ? ref.watch(failedTextProvider('map.cities.failed'))
                    : strings.text(
                        overview.hasValue
                            ? 'map.cities.empty'
                            : 'rally.ui.loading',
                      ),
                colors: colors,
                retryLabel: overview.hasError
                    ? strings.text('rally.ui.retry')
                    : null,
                onRetry: () => ref
                    .read(loadRecoveryProvider)
                    .retryNow(also: citiesProvider),
              ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    required this.colors,
    required this.retryLabel,
    required this.onRetry,
  });

  final String text;
  final _SheetColors colors;

  /// Ohne Beschriftung gibt es keinen Knopf.
  final String? retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final String? label = retryLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: WholeWordText(
              text,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.4,
                color: colors.ink,
              ),
            ),
          ),
          if (label != null)
            OutlinedButton(
              key: CityOverviewSheet.retryKey,
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 48),
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.soft),
                textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
              ),
              child: Text(label, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.label, required this.colors});

  final String label;
  final _SheetColors colors;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: () => context.pop(),
    child: TapArea(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.pop(),
      child: SizedBox.square(
        dimension: 44,
        child: Center(child: Icon(Icons.close, size: 22, color: colors.ink)),
      ),
    ),
  );
}

/// „Stadt-Intro zu {Stadt} ansehen“.
class _IntroButton extends StatelessWidget {
  const _IntroButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: TapArea(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            // P67, E-191, J64: das Ende der Quelle, `#F07A2A`, trägt Weiß
            // nur mit 2,8 : 1, unter 3 : 1 für große Schrift. Um 10 Prozent
            // abgedunkelt bleibt es Orange und kommt auf 3,4 : 1.
            colors: <Color>[_accent, Color(0xFFD86E26)],
          ),
        ),
        child: Row(
          spacing: 10,
          children: <Widget>[
            SymbolIcon(
              AppSymbols.book,
              size: 30,
              colors: SymbolColors.ink(Colors.white),
            ),
            Expanded(
              child: WholeWordText(
                label,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 15,
                  color: Colors.white,
                ),
              ),
            ),
            const Text(
              '›',
              style: TextStyle(fontSize: 22, color: Colors.white),
              textScaler: TextScaler.noScaling,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Eine Stadt. Ohne Mittelpunkt kein Knopf und kein Pfeil.
class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.entry,
    required this.isHere,
    required this.strings,
    required this.colors,
  });

  final CityOverviewEntry entry;
  final bool isHere;
  final AppStrings strings;
  final _SheetColors colors;

  @override
  Widget build(BuildContext context) {
    final String name = entry.city.nameIn(strings.language.code);
    final int? count = entry.storyCount;
    final String? stories = count == null
        ? null
        : strings.text(
            count == 1 ? 'map.cities.count.one' : 'map.cities.count.other',
            params: <String, String>{'n': '$count'},
          );
    final String? here = isHere ? strings.text('map.cities.here') : null;
    final VoidCallback? onTap = entry.canFly
        ? () => context.pop<CityOverviewChoice>(CityFlightChoice(entry.city))
        : null;

    return Semantics(
      container: true,
      button: onTap != null,
      label: <String>[name, ?here, ?stories].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.line)),
          ),
          child: Row(
            spacing: 12,
            children: <Widget>[
              SizedBox(
                width: 28,
                child: Text(
                  countryFlagOf(entry.city.countryCode) ?? '',
                  style: const TextStyle(fontSize: 22),
                  textScaler: TextScaler.noScaling,
                ),
              ),
              // Name und Anzahl brechen um statt sich zu verdrängen: bei
              // Schrift 2.0 auf 320 Pixeln passt nicht beides nebeneinander.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 2,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        WholeWordText(
                          name,
                          style: FactTypography.emphasis.copyWith(
                            fontSize: 16,
                            color: colors.ink,
                          ),
                        ),
                        if (here != null)
                          WholeWordText(
                            here,
                            style: FactTypography.bodyText.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.accentText,
                            ),
                          ),
                      ],
                    ),
                    if (stories != null)
                      WholeWordText(
                        stories,
                        style: FactTypography.mono.copyWith(
                          fontSize: 12,
                          color: colors.soft,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: 12,
                child: onTap == null
                    ? null
                    : Text(
                        '›',
                        style: TextStyle(fontSize: 20, color: colors.soft),
                        textScaler: TextScaler.noScaling,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
