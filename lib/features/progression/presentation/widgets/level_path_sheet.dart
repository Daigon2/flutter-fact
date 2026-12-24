import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/level_symbol.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Öffnet „Dein Weg“ als Blatt von unten, `ProfLevelPath` in
/// `screen-profil.jsx:1197-1268`.
///
/// `maxHeight: '88%'`, Ecken 22 oben, Abdunklung 55 Prozent
/// (`:1206-1210`). Der Aufrufer bestimmt, von wo es kommt: von der Level-Blase
/// auf der Karte (P35) oder aus dem Profil (P40).
Future<void> showLevelPathSheet(
  BuildContext context, {
  VoidCallback? onOpenKiosk,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    // Über der Tab-Leiste, wie das Blatt der Quelle über allem liegt
    // (`zIndex: 300`, `:1207`).
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.factColors.surface2,
    barrierColor: const Color(0x8C000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    constraints: BoxConstraints(
      maxWidth: PageColumn.reading,
      maxHeight: MediaQuery.sizeOf(context).height * 0.88,
    ),
    builder: (context) => LevelPathSheet(onOpenKiosk: onOpenKiosk),
  );
}

/// „Dein Weg“: alle zehn Level mit Symbol, Name, Stand und Titel (P35).
///
/// ## Münzen und Kiosk (P44b, J4, J12)
///
/// Die Quelle zeigt je Level die Münzen des Aufstiegs (`+50` bis
/// `+1000`), die Kiosk-Teile, die das Level freischaltet, und unten einen
/// Knopf „Zum Kiosk“, dazu den Untertitel `level.pathSub`. Die Münzen kommen
/// hier aus `get_my_level_rewards`, also aus der Regel, die der Server
/// wirklich zahlt, und nicht aus einer Tabelle im Bundle (E-44). Ein Gast
/// bekommt keine Münzen und sieht deshalb weder Chips noch Untertitel.
class LevelPathSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const LevelPathSheet({this.onOpenKiosk, super.key});

  /// Ziel von „Zum Kiosk“ unten im Blatt, `null` heißt: kein Knopf. Die
  /// Route gehört der App-Komposition (Regel 27).
  final VoidCallback? onOpenKiosk;

  @override
  ConsumerState<LevelPathSheet> createState() => _LevelPathSheetState();
}

class _LevelPathSheetState extends ConsumerState<LevelPathSheet> {
  final GlobalKey _currentRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    // `curRef.current.scrollIntoView({ block: 'center' })`, `:1204`: das
    // eigene Level steht beim Öffnen in der Mitte. Ohne Animation, auch die
    // Quelle springt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? row = _currentRow.currentContext;
      if (!mounted || row == null) {
        return;
      }
      // Ohne Dauer springt es sofort; das `Future` trägt nichts.
      unawaited(Scrollable.ensureVisible(row, alignment: 0.5));
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // `null`, solange der Stand unbekannt ist: dann steht an keiner Zeile, ob
    // sie erreicht ist (P117, E-330).
    final int? xp = ref.watch(knownProgressProvider)?.xp;
    final int? level = xp == null ? null : levelForXp(xp).level;
    final FactColors colors = context.factColors;
    final String? account = ref.watch(progressionAccountProvider);
    // P44b: Münzen je Level vom Server, nur mit Konto (Gäste bekommen keine
    // Münzen, Runde 2). Bis zur Antwort und ohne Netz keine Münz-Chips.
    final LevelRewards? rewards = account == null
        ? null
        : ref.watch(levelRewardsProvider(account)).valueIfCurrent;
    final List<KioskItem> kiosk =
        ref.watch(kioskCatalogProvider(account)).valueIfCurrent?.items ??
        const <KioskItem>[];
    // Bei großer Schrift rollt der Satz mit, sonst bliebe für die Stufen kein
    // Platz (E-620).
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final Widget? note = rewards != null || account == null
        ? Padding(
            padding: const EdgeInsets.only(top: 2),
            child: WholeWordText(
              // P121: „Noch 9 Geschichten“ gilt für einen Gast
              // nur mit diesem Satz.
              account == null
                  ? strings.text('level.guestNote')
                  : strings.text(
                      'level.pathSub',
                      params: <String, String>{'xp': '$xpPerStory'},
                    ),
              style: FactTypography.bodyText.copyWith(
                fontSize: 13,
                color: colors.ink3Text,
              ),
            ),
          )
        : null;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: strings.text('level.pathTitle'),
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // `padding: '20px 20px 10px'`.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              spacing: 10,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      WholeWordText(
                        strings.text('level.pathTitle'),
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 20,
                          color: colors.ink,
                        ),
                      ),
                      if (note != null && !isLarge) note,
                    ],
                  ),
                ),
                _CloseButton(
                  label: strings.text('common.close'),
                  colors: colors,
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              // `padding: '4px 16px 24px'`.
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (note != null && isLarge)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: note,
                    ),
                  for (final LevelTier tier in levelTiers)
                    LevelPathRow(
                      key: tier.level == level ? _currentRow : null,
                      tier: tier,
                      xp: xp,
                      currentLevel: level,
                      strings: strings,
                      coins: rewards?.coinsFor(tier.level),
                      unlocks: <String>[
                        for (final KioskItem item in kiosk)
                          if (item.minLevel == tier.level)
                            kioskItemName(strings, item.key, label: item.label),
                      ],
                    ),
                  if (widget.onOpenKiosk case final VoidCallback open)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: PrimaryButton(
                        label: strings.text('level.toKiosk'),
                        symbol: AppSymbols.shop,
                        onPressed: () {
                          context.pop();
                          open();
                        },
                        padding: const EdgeInsets.all(14),
                        fontSize: 15,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.label, required this.colors});

  final String label;
  final FactColors colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: label,
      onTap: () => context.pop(),
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        // `context.pop()` und nicht `Navigator.pop`: ADR-004.
        onTap: () => context.pop(),
        // `width: 40, height: 40`, rund, `card3`. Die Tippfläche ist 48.
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surface3,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 20, color: colors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Zeile des Pfads, `screen-profil.jsx:1227-1258`.
class LevelPathRow extends StatelessWidget {
  /// Erzeugt die Zeile für [tier].
  const LevelPathRow({
    required this.tier,
    required this.xp,
    required this.currentLevel,
    required this.strings,
    this.coins,
    this.unlocks = const <String>[],
    super.key,
  });

  /// Münzen, die das Level zahlt (P44b), `null` ohne Konto oder Antwort.
  final int? coins;

  /// Namen der Kiosk-Teile, die das Level freischaltet.
  final List<String> unlocks;

  /// Das Level dieser Zeile.
  final LevelTier tier;

  /// Die eigene XP-Zahl, `null` wenn unbekannt.
  final int? xp;

  /// Das eigene Level, `null` wenn unbekannt.
  final int? currentLevel;

  /// Texte der aktiven Sprache.
  final AppStrings strings;

  /// Ausgegraut wird, was weder erreicht noch das nächste ist (`:1236`).
  static const List<double> _grayscale = <double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  String get _name =>
      strings.language == AppLanguage.de ? tier.nameDe : tier.nameEn;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final int? currentLevel = this.currentLevel;
    final int? xp = this.xp;
    final bool known = currentLevel != null && xp != null;
    final bool done = known && tier.level <= currentLevel;
    final bool current = tier.level == currentLevel;
    final bool next = known && tier.level == currentLevel + 1;
    final int stories = known
        ? storiesUntilLevel(xp: xp, level: tier.level)
        : 0;
    final bool isLast = tier.level == levelTiers.length;

    Widget disc = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done
            ? const LinearGradient(
                begin: Alignment(-0.574, -0.819),
                end: Alignment(0.574, 0.819),
                colors: <Color>[Color(0xFFFFE066), Color(0xFFF5C518)],
              )
            : null,
        color: done ? null : colors.surface3,
        border: Border.all(
          color: current
              ? const Color(0xFFE8380D)
              : done
              ? const Color(0xFFD4A017)
              : colors.border2,
          width: current ? 3 : 2,
        ),
      ),
      child: switch (levelSymbolFor(tier.level)) {
        final AppSymbol symbol when done => SymbolIcon(
          symbol,
          size: 30,
          colors: symbolOnGold,
        ),
        final AppSymbol symbol => TonedSymbol(symbol, size: 30),
      },
    );
    if (known && !done && !next) {
      disc = Opacity(
        opacity: 0.6,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(_grayscale),
          child: disc,
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          SizedBox(
            width: 44,
            child: Column(
              children: <Widget>[
                ExcludeSemantics(child: disc),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 3,
                      constraints: const BoxConstraints(minHeight: 18),
                      decoration: BoxDecoration(
                        color: known && tier.level < currentLevel
                            ? const Color(0xFFD4A017)
                            : colors.border2,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      WholeWordText(
                        _name,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 16,
                          color: colors.ink,
                        ),
                      ),
                      WholeWordText(
                        strings.text(
                          'level.label',
                          params: <String, String>{'n': '${tier.level}'},
                        ),
                        style: FactTypography.mono.copyWith(
                          fontSize: 11,
                          color: colors.ink3Text,
                        ),
                      ),
                      if (current)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            // Trägt weiße Schrift in 11 Pixeln: auf
                            // `#E8380D` maß die 4,2 : 1, auf `redFill` 4,6
                            // (J45, P67).
                            color: colors.redFill,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(999),
                            ),
                          ),
                          child: WholeWordText(
                            strings.text('level.you'),
                            style: FactTypography.emphasis.copyWith(
                              fontSize: 11,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (known) const SizedBox(height: 2),
                  if (known)
                    WholeWordText(
                      done
                          ? strings.text('level.reached')
                          : strings.text(
                              stories == 1
                                  ? 'level.storiesToGo.one'
                                  : 'level.storiesToGo.other',
                              params: <String, String>{'n': '$stories'},
                            ),
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 13,
                        color: colors.ink3Text,
                      ),
                    ),
                  if (tier.level >= 2) ...<Widget>[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        if (coins case final int n when n > 0)
                          _TitleChip(
                            label: '+${strings.number(n)}',
                            colors: colors,
                          ),
                        _TitleChip(
                          label: strings.text(
                            'level.titleReward',
                            params: <String, String>{'name': _name},
                          ),
                          symbol: BookSymbols.nameTag,
                          colors: colors,
                        ),
                        for (final String unlock in unlocks)
                          _TitleChip(
                            label: unlock,
                            symbol: BookSymbols.lockOpen,
                            colors: colors,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Der Titel-Chip, `profLvChip` in `screen-profil.jsx:1269-1275`.
class _TitleChip extends StatelessWidget {
  const _TitleChip({required this.label, required this.colors, this.symbol});

  final String label;

  /// Das Zeichen davor, `null` für die Münze.
  final AppSymbol? symbol;
  final FactColors colors;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: colors.border2),
      ),
      child: switch (symbol) {
        null => SymbolText.coin(label, style: style),
        final AppSymbol symbol => SymbolText(
          label,
          symbol: symbol,
          style: style,
          colors: symbolTones(
            symbol,
            isDark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      },
    );
  }
}
