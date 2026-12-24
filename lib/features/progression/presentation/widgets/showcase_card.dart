import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Vitrine im Profil (P62), `ProfShowcase` in
/// `screen-profil.jsx:1073-1160`: drei Plätze, „Auswählen“ öffnet ein Blatt
/// mit den verdienten Medaillen.
///
/// Anders als in der PWA steht die Auswahl auf dem Server
/// (`set_showcase_medal`) und nicht im Gerät; nur so sehen andere sie in der
/// Rangliste, und ein zweites Gerät zeigt dieselbe. Scheitert das Speichern,
/// sagt ein Satz es, statt still eine Auswahl zu zeigen, die keiner sieht.
class ShowcaseCard extends ConsumerWidget {
  /// Erzeugt die Vitrine für [account] mit den Medaillen aus [board].
  const ShowcaseCard({required this.account, required this.board, super.key});

  /// Das angemeldete Konto.
  final String account;

  /// Die Medaillen, aus denen gewählt wird.
  final MedalBoard board;

  /// Kennung des Knopfs „Auswählen“.
  static const Key editKey = Key('showcase-edit');

  /// Kennung des Knopfs „Fertig“ im Blatt.
  static const Key doneKey = Key('showcase-done');

  /// Kennung einer Medaille im Blatt.
  static Key pickKey(String medal) => Key('showcase-pick-$medal');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final AsyncValue<ShowcaseState> state = ref.watch(
      myShowcaseProvider(account),
    );
    if (state.hasError) {
      return const SizedBox.shrink();
    }
    final ShowcaseState? current = state.value;
    final List<MedalProgress> earned = board.medals
        .where((MedalProgress m) => m.isEarned)
        .toList();
    final List<MedalProgress> chosen =
        current?.showcase.shownFrom(board) ?? const <MedalProgress>[];

    final Widget title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: <Widget>[
        Semantics(
          header: true,
          child: WholeWordText(
            strings.text('showcase.title'),
            style: FactTypography.emphasis.copyWith(
              fontSize: 16,
              color: colors.ink,
            ),
          ),
        ),
        WholeWordText(
          strings.text(earned.isEmpty ? 'showcase.empty' : 'showcase.sub'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            height: 1.4,
            color: colors.ink2,
          ),
        ),
      ],
    );
    final Widget? edit = earned.isEmpty
        ? null
        : OutlinedButton(
            key: editKey,
            onPressed: current == null
                ? null
                : () =>
                      unawaited(_showPicker(context, account, earned, strings)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 44),
              foregroundColor: colors.ink,
              side: BorderSide(color: colors.border2, width: 1.5),
              textStyle: FactTypography.emphasis.copyWith(fontSize: 13),
            ),
            child: KeepWordsWhole(child: Text(strings.text('showcase.edit'))),
          );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          if (_isLarge(context)) ...<Widget>[title, ?edit] else
            Row(
              spacing: 12,
              children: <Widget>[
                Expanded(child: title),
                ?edit,
              ],
            ),
          Row(
            spacing: 12,
            children: <Widget>[
              for (int i = 0; i < MedalShowcase.slots; i++)
                Expanded(
                  child: i < chosen.length
                      ? _Slot(medal: chosen[i], strings: strings)
                      : const _EmptySlot(),
                ),
            ],
          ),
          if (current?.failed ?? false)
            Semantics(
              liveRegion: true,
              child: WholeWordText(
                ref.watch(failedTextProvider('showcase.saveFailed')),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 13,
                  color: colors.redText,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

bool _isLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;

class _Slot extends StatelessWidget {
  const _Slot({required this.medal, required this.strings});

  final MedalProgress medal;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final String name = MedalLook.name(strings, medal);
    return Semantics(
      label: '$name, ${MedalLook.tierName(strings, medal.tier)}',
      excludeSemantics: true,
      child: Column(
        spacing: 4,
        children: <Widget>[
          MedalBadge(medal: medal, size: 48),
          WholeWordText(
            name,
            textAlign: TextAlign.center,
            style: FactTypography.bodyText.copyWith(
              fontSize: 11,
              height: 1.25,
              color: context.factColors.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySlot extends ConsumerWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    return Semantics(
      label: ref.watch(appStringsProvider).text('showcase.slotEmpty'),
      image: true,
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surface3,
            border: Border.all(color: colors.border2, width: 2),
          ),
        ),
      ),
    );
  }
}

/// Das Blatt mit den verdienten Medaillen, `screen-profil.jsx:1121-1156`.
Future<void> _showPicker(
  BuildContext context,
  String account,
  List<MedalProgress> earned,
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
  builder: (BuildContext sheetContext) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) {
      final FactColors colors = context.factColors;
      final ShowcaseState? state = ref.watch(myShowcaseProvider(account)).value;
      final MedalShowcase showcase = state?.showcase ?? MedalShowcase.empty;
      final bool saving = state?.saving ?? true;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: <Widget>[
              Semantics(
                header: true,
                child: WholeWordText(
                  strings.text('showcase.pickTitle'),
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 19,
                    color: colors.ink,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: WholeWordText(
                  strings.text('showcase.pickHint'),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 14,
                    color: colors.ink2,
                  ),
                ),
              ),
              for (final MedalProgress medal in earned)
                _PickRow(
                  medal: medal,
                  strings: strings,
                  selected: showcase.contains(medal.key),
                  enabled:
                      !saving &&
                      (showcase.contains(medal.key) ||
                          showcase.canAdd(medal.key)),
                  onTap: () => unawaited(
                    ref
                        .read(myShowcaseProvider(account).notifier)
                        .toggle(medal.key),
                  ),
                ),
              if (state?.failed ?? false)
                WholeWordText(
                  ref.watch(failedTextProvider('showcase.saveFailed')),
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    color: colors.redText,
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: ShowcaseCard.doneKey,
                onPressed: () => context.pop(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: colors.redFill,
                  foregroundColor: const Color(0xFFFFFFFF),
                  textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
                ),
                child: Text(strings.text('showcase.done')),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.medal,
    required this.strings,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final MedalProgress medal;
  final AppStrings strings;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String name = MedalLook.name(strings, medal);
    final String tier = MedalLook.tierName(strings, medal.tier);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      enabled: enabled,
      label: '$name, $tier',
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      // Wie `opacity: full ? 0.5 : 1` in der Quelle, aber nur der Kreis:
      // halb durchsichtige Schrift fiele unter 4,5 : 1.
      child: Material(
        color: selected ? colors.goldSoft : colors.surface3,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(
            color: selected ? colors.gold : colors.border2,
            width: 1.5,
          ),
        ),
        child: InkWell(
          key: ShowcaseCard.pickKey(medal.key),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                spacing: 12,
                children: <Widget>[
                  Opacity(
                    opacity: enabled || selected ? 1 : 0.5,
                    child: MedalBadge(medal: medal, size: 40),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        WholeWordText(
                          name,
                          style: FactTypography.heading.copyWith(
                            fontSize: 15,
                            color: colors.ink,
                          ),
                        ),
                        WholeWordText(
                          tier,
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 13,
                            color: colors.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected) Icon(Icons.check, size: 20, color: colors.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Vitrine klein neben dem eigenen Namen, `screen-profil.jsx:1676-1681`.
/// Mit Stufenfarben, denn die eigenen Stufen sind bekannt.
class ShowcaseStrip extends ConsumerWidget {
  /// Erzeugt die Reihe; leer zeigt sie nichts.
  const ShowcaseStrip({required this.medals, this.size = 24, super.key});

  /// Die Medaillen der Vitrine in Platzfolge.
  final List<MedalProgress> medals;

  /// Durchmesser eines Kreises.
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (medals.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final String names = medals
        .map((MedalProgress m) => MedalLook.name(strings, m))
        .join(', ');
    return Semantics(
      label: '${strings.text('showcase.title')}: $names',
      image: true,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: <Widget>[
          for (final MedalProgress medal in medals)
            MedalBadge(medal: medal, size: size),
        ],
      ),
    );
  }
}
