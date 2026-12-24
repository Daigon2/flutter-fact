import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:fact_app/features/progression/presentation/widgets/showcase_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Medaillen mit vier Stufen und der Stadtkenner (P23), `ProfMedalBoard`
/// in `screen-profil.jsx:880-1064`. Dieselbe Anzeige im Reisebuch
/// (`screen-wallet.jsx:1169-1175`, mit Überschrift und „x / y“) und im Profil
/// (`screen-profil.jsx:1819-1828`, im aufklappbaren Bereich mit Einleitung).
///
/// Anders als in der PWA:
///
/// * Stufe und Zähler kommen vom Server. Die PWA rechnet beides aus dem
///   Speicher des Geräts, auch für Gäste. Ohne Konto steht hier ein Satz.
/// * Ein Haken in den Stufen folgt der Stufe, die der Server vergeben hat,
///   nicht dem Zähler (`open.value >= s` in der Quelle). Eine Stufe fällt nie.
/// * Gezeigt werden nur Medaillen, die man verdienen kann, und schon verdiente
///   (E-95). Fußgänger und Teamspieler fehlen also, bis es Kilometer und
///   Gruppenrunden auf dem Server gibt (J42).
/// * Die Vitrine (P62) steht nur im Profil, wie in der Quelle, und
///   speichert auf dem Server ([ShowcaseCard]).
class MedalSection extends ConsumerWidget {
  /// Erzeugt den Bereich.
  const MedalSection({
    this.showHeading = true,
    this.showShowcase = false,
    super.key,
  });

  /// Mit der Vitrine obenauf, wie im Profil (`screen-profil.jsx:1825`).
  final bool showShowcase;

  /// Mit Überschrift und „x / y“, wie im Reisebuch. Ohne steht dort die
  /// Einleitung, wie im Profil, dessen Rahmen den Titel schon trägt.
  final bool showHeading;

  /// Kennung der Zahl „x / y“.
  static const Key countKey = Key('medal-count');

  /// Kennung der Ladeanzeige.
  static const Key loadingKey = Key('medal-loading');

  /// Kennung des Knopfs „Nochmal“.
  static const Key retryKey = Key('medal-retry');

  /// Kennung des Stadtkenner-Schalters.
  static const Key citiesToggleKey = Key('medal-cities-toggle');

  /// Kennung des Blatts mit den Stufen einer Medaille.
  static const Key sheetKey = Key('medal-sheet');

  /// Kennung der Karte einer Medaille.
  static Key cardKey(String medal) => Key('medal-card-$medal');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return _note(strings.text('medal.guest'), colors);
    }
    final AsyncValue<MedalBoard> state = ref.watch(myMedalsProvider(account));
    final MedalBoard? board = state.hasError ? null : state.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showShowcase && board != null)
          ShowcaseCard(account: account, board: board),
        if (showHeading)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: WholeWordText(
                    strings.text('medal.title'),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 18,
                      color: colors.ink,
                    ),
                  ),
                ),
                if (board != null)
                  WholeWordText(
                    '${board.earnedCount} / ${board.shownCount}',
                    key: countKey,
                    style: FactTypography.mono.copyWith(
                      fontSize: 13,
                      color: colors.ink2,
                    ),
                  ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: WholeWordText(
              strings.text('medal.intro'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                color: colors.ink2,
              ),
            ),
          ),
        if (state.hasError) ...<Widget>[
          _note(ref.watch(failedTextProvider('medal.loadFailed')), colors),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              key: retryKey,
              onPressed: () => ref
                  .read(loadRecoveryProvider)
                  .retryNow(also: myMedalsProvider(account)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.border2),
                textStyle: FactTypography.heading.copyWith(fontSize: 14),
              ),
              child: Text(strings.text('rally.ui.retry')),
            ),
          ),
        ] else if (board == null)
          KeyedSubtree(
            key: loadingKey,
            child: _note(strings.text('rally.ui.loading'), colors),
          )
        else ...<Widget>[
          _MedalGrid(board: board, strings: strings),
          if (board.cities.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _CityExperts(board: board, strings: strings),
            ),
        ],
      ],
    );
  }

  static Widget _note(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: WholeWordText(
      text,
      style: FactTypography.bodyText.copyWith(fontSize: 14, color: colors.ink2),
    ),
  );
}

/// Zwei Spalten, `gridTemplateColumns: '1fr 1fr'`.
bool _isLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;

class _MedalGrid extends StatelessWidget {
  const _MedalGrid({required this.board, required this.strings});

  final MedalBoard board;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      const double gap = 10;
      // Bei großer Schrift passt „Geschichtensammler“ nicht in die halbe Breite.
      // P143: auf einem Tablet drei nebeneinander.
      final int columns = _isLarge(context)
          ? 1
          : constraints.maxWidth < 600
          ? 2
          : 3;
      final double width =
          (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: <Widget>[
          for (final MedalProgress medal in board.medals)
            SizedBox(
              width: width,
              child: _MedalCard(medal: medal, strings: strings),
            ),
        ],
      );
    },
  );
}

class _MedalCard extends StatelessWidget {
  const _MedalCard({required this.medal, required this.strings});

  final MedalProgress medal;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color tierColor = MedalLook.color(medal.tier);
    final String name = MedalLook.name(strings, medal);
    final MedalTier next = medal.tier == null
        ? MedalTier.bronze
        : MedalTier.values[(medal.tier!.index + 1).clamp(0, 3)];
    void open() => unawaited(_showMedalSheet(context, medal, strings));
    return Semantics(
      button: true,
      container: true,
      onTap: open,
      label:
          '${strings.text('medal.detailAria', params: <String, String>{'name': name})}, '
          '${MedalLook.tierName(strings, medal.tier)}',
      excludeSemantics: true,
      child: Material(
        color: colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(
            color: medal.isEarned
                ? tierColor.withValues(alpha: 0.47)
                : colors.border2,
          ),
        ),
        child: InkWell(
          key: MedalSection.cardKey(medal.key),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            child: Column(
              spacing: 6,
              children: <Widget>[
                MedalBadge(medal: medal),
                WholeWordText(
                  name,
                  textAlign: TextAlign.center,
                  style: FactTypography.heading.copyWith(
                    fontSize: 14,
                    color: colors.ink,
                    height: 1.2,
                  ),
                ),
                WholeWordText(
                  MedalLook.tierName(strings, medal.tier),
                  // Nicht in der Stufenfarbe wie `color: c` in der Quelle:
                  // Silber misst auf Creme 2,5 : 1, Bronze 3,3 : 1 (E-163).
                  // Die Farbe tragen Kreis und Rand.
                  style: FactTypography.heading.copyWith(
                    fontSize: 12,
                    color: medal.isEarned ? colors.ink2 : colors.ink3Text,
                  ),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(999)),
                  child: LinearProgressIndicator(
                    value: medal.progressToNext,
                    minHeight: 5,
                    backgroundColor: colors.surface3,
                    color: medal.tier == MedalTier.platinum
                        ? tierColor
                        : MedalLook.color(next),
                  ),
                ),
                WholeWordText(
                  MedalLook.progress(strings, medal),
                  textAlign: TextAlign.center,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 12,
                    color: colors.ink3Text,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Der Medaillen-Kreis, `ProfMedalBadge`: Symbol im Kreis in Stufenfarbe,
/// grau ohne Stufe.
class MedalBadge extends StatelessWidget {
  /// Erzeugt den Kreis.
  const MedalBadge({required this.medal, this.size = 52, super.key});

  /// Die Medaille.
  final MedalProgress medal;

  /// Durchmesser.
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool on = medal.isEarned;
    final Color tierColor = MedalLook.color(medal.tier);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: on
              ? RadialGradient(
                  center: const Alignment(-0.3, -0.4),
                  colors: <Color>[MedalLook.light(medal.tier), tierColor],
                )
              : null,
          color: on ? null : const Color(0x2E969696),
          border: Border.all(
            color: on ? tierColor : const Color(0x73969696),
            width: 3,
          ),
          boxShadow: on
              ? <BoxShadow>[
                  BoxShadow(
                    color: tierColor.withValues(alpha: 0.4),
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: SymbolIcon(
          MedalLook.symbolOf(medal.key),
          size: size * symbolInBalloon,
          colors: MedalLook.engraved(medal.tier),
        ),
      ),
    );
  }
}

/// Das Blatt mit den vier Stufen, `screen-profil.jsx:1020-1061`.
Future<void> _showMedalSheet(
  BuildContext context,
  MedalProgress medal,
  AppStrings strings,
) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  isScrollControlled: true,
  backgroundColor: context.factColors.surface2,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext sheetContext) {
    final FactColors colors = sheetContext.factColors;
    // Was die Zahl allein nicht sagt: die Sammlung im Buch zählt mehr
    // (E-502), und früh und spät gelten nach der Uhr der Stadt (E-635).
    final String? note = switch (medal.key) {
      'collector' => 'medal.collectorNote',
      'earlybird' => 'medal.earlybirdNote',
      'nightowl' => 'medal.nightowlNote',
      _ => null,
    };
    return SafeArea(
      child: SingleChildScrollView(
        key: MedalSection.sheetKey,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                MedalBadge(medal: medal, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Semantics(
                        header: true,
                        child: WholeWordText(
                          MedalLook.name(strings, medal),
                          style: FactTypography.heading.copyWith(
                            fontSize: 20,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      WholeWordText(
                        strings
                            .text(
                              'medal.detailNow',
                              params: <String, String>{
                                'value': '${medal.value}',
                                'unit': MedalLook.unit(
                                  strings,
                                  medal,
                                  medal.value,
                                ),
                              },
                            )
                            .trimRight(),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 14,
                          color: colors.ink3Text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
              child: WholeWordText(
                strings.text('medal.intro'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  color: colors.ink3Text,
                  height: 1.45,
                ),
              ),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: WholeWordText(
                  strings.text(note),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 14,
                    color: colors.ink3Text,
                    height: 1.45,
                  ),
                ),
              ),
            for (final MedalTier tier in MedalTier.values)
              _TierRow(
                tier: tier,
                threshold: medal.thresholds[tier.index],
                unit: MedalLook.unit(
                  strings,
                  medal,
                  medal.thresholds[tier.index],
                ),
                reached: medal.reached(tier.index),
                strings: strings,
              ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => sheetContext.pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.border2),
                textStyle: FactTypography.heading.copyWith(fontSize: 15),
              ),
              child: Text(strings.text('common.close')),
            ),
          ],
        ),
      ),
    );
  },
);

class _TierRow extends StatelessWidget {
  const _TierRow({
    required this.tier,
    required this.threshold,
    required this.unit,
    required this.reached,
    required this.strings,
  });

  final MedalTier tier;
  final int threshold;
  final String unit;
  final bool reached;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color tierColor = MedalLook.color(tier);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: reached ? tierColor.withValues(alpha: 0.12) : colors.surface3,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        spacing: 12,
        children: <Widget>[
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(color: tierColor, shape: BoxShape.circle),
          ),
          Expanded(
            child: WholeWordText(
              MedalLook.tierNameOf(strings, tier),
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                color: colors.ink,
              ),
            ),
          ),
          WholeWordText(
            '$threshold $unit'.trimRight(),
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              color: colors.ink3Text,
            ),
          ),
          Semantics(
            label: strings.text(reached ? 'medal.reached' : 'medal.open'),
            child: ExcludeSemantics(
              child: SizedBox(
                width: 24,
                child: reached
                    ? const SymbolIcon(
                        TextSymbols.check,
                        size: 24,
                        colors: SymbolColors(
                          main: Color(0xFF2F8A4C),
                          light: Color(0xFF2F8A4C),
                        ),
                      )
                    : WholeWordText(
                        '·',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: colors.ink3Text),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Der Stadtkenner, aufklappbar, `screen-profil.jsx:937-1017`.
class _CityExperts extends StatefulWidget {
  const _CityExperts({required this.board, required this.strings});

  final MedalBoard board;
  final AppStrings strings;

  @override
  State<_CityExperts> createState() => _CityExpertsState();
}

class _CityExpertsState extends State<_CityExperts> {
  bool _open = false;
  bool _moreOpen = false;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final AppStrings strings = widget.strings;
    final MedalBoard board = widget.board;
    final List<CityMedalProgress> started = board.startedCities;
    final String language = strings.language.code;
    final List<CityMedalProgress> untouched = board.untouchedCities
      ..sort(
        (CityMedalProgress a, CityMedalProgress b) =>
            a.nameIn(language).compareTo(b.nameIn(language)),
      );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.fromBorderSide(BorderSide(color: colors.border)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              container: true,
              expanded: _open,
              child: InkWell(
                key: MedalSection.citiesToggleKey,
                onTap: () => setState(() => _open = !_open),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    spacing: 12,
                    children: <Widget>[
                      const TonedSymbol(MedalLook.citySymbol, size: 28),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            WholeWordText(
                              strings.text('medal.cityTitle'),
                              style: FactTypography.heading.copyWith(
                                fontSize: 16,
                                color: colors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            WholeWordText(
                              started.isEmpty
                                  ? strings.text('medal.cityNoneYet')
                                  : strings.plural(
                                      'medal.cityVisitedN',
                                      started.length,
                                    ),
                              style: FactTypography.bodyText.copyWith(
                                fontSize: 13,
                                color: colors.ink3Text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ExcludeSemantics(
                        child: AnimatedRotation(
                          turns: _open ? 0.5 : 0,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          child: SymbolIcon(
                            TextSymbols.chevronDown,
                            size: MediaQuery.textScalerOf(context).scale(18),
                            colors: SymbolColors.ink(colors.ink3Text),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_open) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: WholeWordText(
                  strings.text(
                    'medal.citySub',
                    params: <String, String>{'pct': '${board.citySteps.last}'},
                  ),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 14,
                    color: colors.ink3Text,
                    height: 1.45,
                  ),
                ),
              ),
              for (final CityMedalProgress city in started)
                _CityRow(city: city, board: board, strings: strings),
              if (untouched.isNotEmpty) ...<Widget>[
                Semantics(
                  container: true,
                  expanded: _moreOpen,
                  child: Material(
                    color: colors.surface3,
                    child: InkWell(
                      onTap: () => setState(() => _moreOpen = !_moreOpen),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: colors.border)),
                        ),
                        child: Row(
                          spacing: 10,
                          children: <Widget>[
                            const TonedSymbol(AppSymbols.compass, size: 22),
                            Expanded(
                              child: WholeWordText(
                                strings.plural(
                                  'medal.cityMoreN',
                                  untouched.length,
                                ),
                                style: FactTypography.heading.copyWith(
                                  fontSize: 14,
                                  color: colors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_moreOpen)
                  ColoredBox(
                    color: colors.surface3,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final CityMedalProgress city in untouched)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface2,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(999),
                                ),
                                border: Border.fromBorderSide(
                                  BorderSide(color: colors.border2),
                                ),
                              ),
                              child: WholeWordText(
                                '${city.nameIn(language)} · ${city.total}',
                                style: FactTypography.heading.copyWith(
                                  fontSize: 13,
                                  color: colors.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.board,
    required this.strings,
  });

  final CityMedalProgress city;
  final MedalBoard board;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color tierColor = MedalLook.color(city.tier);
    final int? next = board.nextCityStep(city);
    final String line = <String>[
      MedalLook.tierName(strings, city.tier),
      strings.text(
        'medal.cityStories',
        params: <String, String>{
          'have': '${city.have}',
          'total': '${city.total}',
        },
      ),
      if (next != null)
        strings.text(
          'medal.cityNext',
          params: <String, String>{'pct': '$next'},
        ),
    ].join(' · ');
    final bool isLarge = _isLarge(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Widget seal = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: const BoxDecoration(
        color: Color(0x29D4A017),
        borderRadius: BorderRadius.all(Radius.circular(999)),
        border: Border.fromBorderSide(BorderSide(color: Color(0x99D4A017))),
      ),
      child: SymbolText(
        strings.text('medal.seal'),
        symbol: AppSymbols.medal,
        colors: symbolTones(AppSymbols.medal, isDark: isDark),
        style: FactTypography.heading.copyWith(
          fontSize: 12,
          color: isDark ? const Color(0xFFF6DD84) : const Color(0xFF7A5A00),
        ),
      ),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Row(
        spacing: 12,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: city.tier != null ? tierColor : const Color(0x73969696),
                width: 3,
              ),
            ),
            // Fester Kreis: die Zahl wächst nur, bis sie ihn füllt.
            child: WholeWordText(
              '${city.percent}%',
              style: FactTypography.heading.copyWith(
                fontSize: 12,
                color: city.tier != null ? tierColor : colors.ink3Text,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                WholeWordText(
                  city.nameIn(strings.language.code),
                  style: FactTypography.heading.copyWith(
                    fontSize: 15,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                WholeWordText(
                  line,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    color: colors.ink3Text,
                    height: 1.35,
                  ),
                ),
                if (city.sealed && isLarge) ...<Widget>[
                  const SizedBox(height: 6),
                  seal,
                ],
              ],
            ),
          ),
          if (city.sealed && !isLarge) seal,
        ],
      ),
    );
  }
}
