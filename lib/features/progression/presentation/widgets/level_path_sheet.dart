import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Öffnet „Dein Weg“ als Blatt von unten, `ProfLevelPath` in
/// `screen-profil.jsx:1197-1268`.
///
/// `maxHeight: '88%'`, Ecken 22 oben, Abdunklung 55 Prozent
/// (`:1206-1210`). Der Aufrufer bestimmt, von wo es kommt: seit P35 von der
/// Level-Blase auf der Karte, mit P40 auch aus dem Profil.
Future<void> showLevelPathSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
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
      maxHeight: MediaQuery.sizeOf(context).height * 0.88,
    ),
    builder: (context) => const LevelPathSheet(),
  );
}

/// „Dein Weg“: alle zehn Level mit Symbol, Name, Stand und Titel (P35).
///
/// ## Was hier fehlt, mit Absicht (J4)
///
/// Die Quelle zeigt je Level die Münzen des Aufstiegs (`🪙 +50` bis
/// `+1000`, `FACT_LEVEL_REWARDS`), die Kiosk-Teile, die das Level freischaltet,
/// und unten einen Knopf „Zum Kiosk“. Der Untertitel `level.pathSub` sagt
/// „Jedes Level bringt Coins …“. Im Neubau zahlt ein Aufstieg noch nichts,
/// und den Kiosk gibt es erst mit P44. Eine Zahl, die versprochen und nicht
/// gebucht wird, ist der Fehler E-44. Deshalb nur die Anzeige; die Frage
/// steht als J12 in `docs/rebuild/fragen.md`.
class LevelPathSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const LevelPathSheet({super.key});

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
    final int xp = ref.watch(shownProgressProvider).xp;
    final int level = levelForXp(xp).level;
    final FactColors colors = context.factColors;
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
                  child: Text(
                    strings.text('level.pathTitle'),
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 20,
                      color: colors.ink,
                    ),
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
                  for (final LevelTier tier in levelTiers)
                    LevelPathRow(
                      key: tier.level == level ? _currentRow : null,
                      tier: tier,
                      xp: xp,
                      currentLevel: level,
                      strings: strings,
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
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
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
              child: Text(
                '✕',
                style: TextStyle(fontSize: 16, color: colors.ink),
                textScaler: TextScaler.noScaling,
              ),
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
    super.key,
  });

  /// Das Level dieser Zeile.
  final LevelTier tier;

  /// Die eigene XP-Zahl.
  final int xp;

  /// Das eigene Level.
  final int currentLevel;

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
    final bool done = tier.level <= currentLevel;
    final bool current = tier.level == currentLevel;
    final bool next = tier.level == currentLevel + 1;
    final int stories = storiesUntilLevel(xp: xp, level: tier.level);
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
      child: Text(
        tier.icon,
        style: const TextStyle(fontSize: 20),
        textScaler: TextScaler.noScaling,
      ),
    );
    if (!done && !next) {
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
                        color: tier.level < currentLevel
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
                      Text(
                        _name,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 16,
                          color: colors.ink,
                        ),
                      ),
                      Text(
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
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8380D),
                            borderRadius: BorderRadius.all(
                              Radius.circular(999),
                            ),
                          ),
                          child: Text(
                            strings.text('level.you'),
                            style: FactTypography.emphasis.copyWith(
                              fontSize: 11,
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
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
                    _TitleChip(
                      label:
                          '🏷 ${strings.text('level.titleReward', params: <String, String>{'name': _name})}',
                      colors: colors,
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
  const _TitleChip({required this.label, required this.colors});

  final String label;
  final FactColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: colors.border2),
      ),
      child: Text(
        label,
        style: FactTypography.bodyText.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colors.ink,
        ),
      ),
    );
  }
}
