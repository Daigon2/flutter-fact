/// Was im Vollbild an einer Stadt hängt (P64): „Hast du schon vor Ort
/// gesammelt“, Reiseliste, „Mehr über …“ und „Mehr aus einer Stadt“.
/// Quelle `daily-story.jsx:900-924`, `:968-1001`, `screen-city-intro.jsx:435-456`.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/presentation/daily_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Grün für Schrift. Das Grün der Quelle (`#16A34A`) misst auf Creme nur
/// 3,0 : 1, `#166534` misst 6,6 : 1. Im Dunkeln bleibt es, auf `#13100E`
/// misst es 5,7 : 1 (E-169).
Color dailyGreenText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF16A34A)
    : const Color(0xFF166534);

/// Unter der aufgelösten Geschichte: der Hinweis zum gesammelten Fakt, die
/// Reiseliste und „Mehr über …“.
class DailyStoryCityActions extends ConsumerWidget {
  /// Erzeugt den Block für die Stadt [cityId] und den Fakt [factId].
  const DailyStoryCityActions({
    required this.cityId,
    required this.factId,
    this.onOpenCity,
    this.share,
    super.key,
  });

  /// Der Teilen-Knopf (P94). Steht wie in der Quelle rechts neben der
  /// Reiseliste (`daily-story.jsx:899-915`), ohne Stadt allein.
  final Widget? share;

  /// „Hast du schon vor Ort gesammelt“.
  static const Key collectedKey = Key('daily-collected');

  /// „Stadt für meine Reise merken“.
  static const Key wishKey = Key('daily-wish');

  /// „Mehr über …“.
  static const Key moreKey = Key('daily-more');

  /// Die Stadt, `null` ohne Stadt.
  final String? cityId;

  /// Der Fakt hinter der Geschichte, `null` ohne.
  final int? factId;

  /// Öffnet die Stadt (Intro oder Karte), von der App-Komposition.
  final ValueChanged<String>? onOpenCity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String language = ref.watch(appLanguageProvider).code;
    final bool collected =
        factId != null &&
        ref.watch(dailyCollectedFactIdsProvider).contains(factId);
    final String? id = cityId;
    final DailyCityInfo? city = id == null
        ? null
        : ref.watch(dailyCitiesProvider)[id];
    final bool saved =
        id != null && ref.watch(tripWishlistProvider).contains(id);
    final ValueChanged<String>? open = onOpenCity;
    final Widget? share = this.share;
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (collected)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SymbolText.after(
              strings.text('daily.collected'),
              key: collectedKey,
              symbol: TextSymbols.check,
              style: FactTypography.bodyEmphasis.copyWith(
                fontSize: 14,
                color: dailyGreenText(context),
              ),
            ),
          ),
        if (share != null && (id == null || city == null)) ...<Widget>[
          const SizedBox(height: 20),
          Align(alignment: AlignmentDirectional.centerStart, child: share),
        ],
        if (id != null && city != null) ...<Widget>[
          const SizedBox(height: 20),
          // Nebeneinander, bei großer Schrift untereinander: sonst bliebe für
          // „merken“ keine ganze Zeile.
          if (isLarge)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: <Widget>[
                _wishButton(context, ref, id, city, saved),
                ?share,
              ],
            )
          else
            Row(
              // `gap: 10`, `:899`.
              spacing: 10,
              children: <Widget>[
                Expanded(child: _wishButton(context, ref, id, city, saved)),
                ?share,
              ],
            ),
          if (city.hasIntro && open != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                key: moreKey,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(58),
                  foregroundColor: colors.redText,
                  backgroundColor: colors.surface,
                  side: BorderSide(color: colors.redText, width: 2),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  textStyle: _moreStyle,
                ),
                onPressed: () => open(id),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: <Widget>[
                    if (!isLarge)
                      ClipRRect(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(9),
                        ),
                        child: SizedBox.square(
                          dimension: 30,
                          child: DailyCityPicture(city),
                        ),
                      ),
                    Flexible(
                      child: SymbolText.after(
                        strings.text(
                          'daily.more',
                          params: <String, String>{
                            'city': city.nameIn(language),
                          },
                        ),
                        symbol: TextSymbols.arrow,
                        style: _moreStyle.copyWith(color: colors.redText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  static final TextStyle _moreStyle = FactTypography.emphasis.copyWith(
    fontSize: 17.5,
  );

  /// „Stadt für meine Reise merken“.
  Widget _wishButton(
    BuildContext context,
    WidgetRef ref,
    String id,
    DailyCityInfo city,
    bool saved,
  ) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String language = ref.watch(appLanguageProvider).code;
    final Color ink = saved ? colors.redText : colors.ink;
    final TextStyle style = FactTypography.emphasis.copyWith(fontSize: 14.5);
    return MergeSemantics(
      child: Semantics(
        toggled: saved,
        child: OutlinedButton(
          key: wishKey,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: ink,
            backgroundColor: saved ? colors.redSoft : null,
            side: BorderSide(
              color: saved ? colors.redText : colors.border,
              width: 1.5,
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            textStyle: style,
          ),
          onPressed: () => _toggle(context, ref, id, city.nameIn(language)),
          child: SymbolText(
            strings.text(saved ? 'daily.saved' : 'daily.save'),
            symbol: saved ? TextSymbols.heart : TextSymbols.heartOutline,
            style: style.copyWith(color: ink),
          ),
        ),
      ),
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    String cityId,
    String name,
  ) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final bool on = await ref
        .read(tripWishlistProvider.notifier)
        .toggle(cityId);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2400),
          content: Text(
            strings.text(
              on ? 'daily.wish.saved' : 'daily.wish.removed',
              params: <String, String>{'city': name},
            ),
          ),
        ),
      );
  }
}

/// Überschrift eines Abschnitts, `sectionLabel` der Quelle.
class DailySectionLabel extends StatelessWidget {
  /// Erzeugt die Überschrift.
  const DailySectionLabel(this.text, {super.key});

  /// Der Text, gezeigt in Großbuchstaben.
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: WholeWordText(
      text.toUpperCase(),
      style: FactTypography.emphasis.copyWith(
        fontSize: 11,
        letterSpacing: 1.5,
        color: context.factColors.ink3Text,
      ),
    ),
  );
}

/// Eine Pille der Stadtleiste und der Reiseliste, 44 hoch und für den Finger
/// 48.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.onTap,
    required this.child,
    this.isSelected = false,
    this.isPlain = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    super.key,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool isSelected;

  /// Ohne Fläche, für „Alle Städte“.
  final bool isPlain;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color ink = isSelected
        ? colors.redText
        : isPlain
        ? colors.ink2
        : colors.ink;
    return Semantics(
      button: true,
      selected: isSelected,
      container: true,
      onTap: onTap,
      // Für die Tastatur steht darin schon das `InkWell`.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: isSelected
                ? colors.redSoft
                : isPlain
                ? Colors.transparent
                : colors.surface,
            shape: StadiumBorder(
              side: BorderSide(
                color: isSelected ? colors.redText : colors.border,
                width: 1.5,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              excludeFromSemantics: true,
              customBorder: const StadiumBorder(),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
                child: Padding(
                  padding: padding,
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: DefaultTextStyle.merge(
                      style: FactTypography.heading.copyWith(
                        fontSize: 14,
                        color: ink,
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// „Mehr aus einer Stadt“: die Städte mit offenen Geschichten, die gewählte
/// ist markiert, davor „Alle Städte“, solange eine gewählt ist.
class DailyCityStrip extends ConsumerWidget {
  /// Erzeugt die Leiste.
  const DailyCityStrip({
    required this.choices,
    required this.selected,
    required this.onPick,
    required this.onClear,
    super.key,
  });

  /// Kennung eines Stadt-Chips.
  static Key chipKey(String cityId) => Key('daily-city-$cityId');

  /// Die waagerechte Leiste.
  static const Key stripKey = Key('daily-city-strip');

  /// „Alle Städte“.
  static const Key allKey = Key('daily-city-all');

  /// Die Städte mit Zahl.
  final List<DailyCityChoice> choices;

  /// Die gewählte Stadt.
  final String? selected;

  /// Wählt eine Stadt.
  final ValueChanged<String> onPick;

  /// „Alle Städte“.
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String language = ref.watch(appLanguageProvider).code;
    final Map<String, DailyCityInfo> cities = ref.watch(dailyCitiesProvider);
    final List<DailyCityChoice> named = <DailyCityChoice>[
      for (final DailyCityChoice choice in choices)
        if (cities.containsKey(choice.cityId)) choice,
    ];
    if (named.isEmpty) {
      return const SizedBox.shrink();
    }
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DailySectionLabel(strings.text('daily.cities.title')),
          ),
          SingleChildScrollView(
            key: stripKey,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
            child: Row(
              spacing: 8,
              children: <Widget>[
                if (selected != null)
                  _Pill(
                    key: allKey,
                    isPlain: true,
                    onTap: onClear,
                    child: Text(strings.text('daily.cities.all')),
                  ),
                for (final DailyCityChoice choice in named)
                  _Pill(
                    key: chipKey(choice.cityId),
                    isSelected: choice.cityId == selected,
                    padding: const EdgeInsets.fromLTRB(5, 4, 14, 4),
                    onTap: () => onPick(choice.cityId),
                    child: Row(
                      spacing: 8,
                      children: <Widget>[
                        ClipOval(
                          child: SizedBox.square(
                            dimension: 34,
                            child: DailyCityPicture(cities[choice.cityId]),
                          ),
                        ),
                        Text(cities[choice.cityId]!.nameIn(language)),
                        WholeWordText(
                          '${choice.count}',
                          style: FactTypography.mono.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: choice.cityId == selected
                                ? colors.redText
                                : colors.ink3Text,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// „Deine Reiseliste“: jede gemerkte Stadt mit Namen, Antippen öffnet sie.
///
/// Die Quelle zeigt nur Städte mit Intro (`:979`); wer eine Stadt ohne Intro
/// merkt, sieht sie nie wieder (E-167). Hier steht jede Stadt da.
class DailyWishList extends ConsumerWidget {
  /// Erzeugt die Liste.
  const DailyWishList({this.onOpenCity, super.key});

  /// Kennung eines Eintrags.
  static Key entryKey(String cityId) => Key('daily-wish-$cityId');

  /// Öffnet die Stadt, von der App-Komposition.
  final ValueChanged<String>? onOpenCity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String language = ref.watch(appLanguageProvider).code;
    final Map<String, DailyCityInfo> cities = ref.watch(dailyCitiesProvider);
    final List<String> saved = <String>[
      for (final String id in ref.watch(tripWishlistProvider))
        if (cities.containsKey(id)) id,
    ];
    if (saved.isEmpty) {
      return const SizedBox.shrink();
    }
    final ValueChanged<String>? open = onOpenCity;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DailySectionLabel(strings.text('daily.wish.title')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final String id in saved)
                _Pill(
                  key: entryKey(id),
                  onTap: open == null ? null : () => open(id),
                  child: SymbolText(
                    cities[id]!.nameIn(language),
                    symbol: TextSymbols.heart,
                    style: FactTypography.heading.copyWith(
                      fontSize: 14,
                      color: context.factColors.ink,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Der Knopf am Ende des Stadt-Intros, wenn es aus der Geschichte des Tages
/// kommt (`screen-city-intro.jsx:435-456`): „Stadt für meine Reise merken“,
/// danach „Auf deiner Reiseliste“ mit Haken. Farben vom Intro.
class TripWishIntroButton extends ConsumerWidget {
  /// Erzeugt den Knopf für [cityId].
  const TripWishIntroButton({
    required this.cityId,
    required this.accent,
    required this.ink,
    super.key,
  });

  /// Kennung für Tests.
  static const Key buttonKey = Key('city-intro-wish');

  /// Die Stadt.
  final String cityId;

  /// Fläche des Knopfs, solange die Stadt nicht gemerkt ist.
  final Color accent;

  /// Schrift und Rand, wenn sie gemerkt ist.
  final Color ink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool saved = ref.watch(tripWishlistProvider).contains(cityId);
    const Color onAccent = Color(0xFFFDF5E8);
    final TextStyle style = FactTypography.emphasis.copyWith(
      fontSize: 15,
      letterSpacing: 0.3,
    );
    final ButtonStyle shape = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size(44, 52)),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      textStyle: WidgetStatePropertyAll<TextStyle>(style),
    );
    void toggle() =>
        ref.read(tripWishlistProvider.notifier).toggle(cityId).ignore();
    return MergeSemantics(
      child: Semantics(
        toggled: saved,
        child: saved
            ? OutlinedButton(
                key: buttonKey,
                style: shape.merge(
                  OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: BorderSide(color: ink, width: 1.5),
                  ),
                ),
                onPressed: toggle,
                child: SymbolText.after(
                  strings.text('daily.intro.saved'),
                  symbol: TextSymbols.check,
                  style: style.copyWith(color: ink),
                ),
              )
            : FilledButton(
                key: buttonKey,
                style: shape.merge(
                  FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                  ),
                ),
                onPressed: toggle,
                child: SymbolText(
                  strings.text('daily.intro.save'),
                  symbol: TextSymbols.heartOutline,
                  style: style.copyWith(color: onAccent),
                ),
              ),
      ),
    );
  }
}
