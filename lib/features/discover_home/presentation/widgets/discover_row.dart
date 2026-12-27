import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/page_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Reihe: Überschrift und eine waagrechte Liste. Bei den Touren kommt ab
/// sechs die Wahl nach Dauer dazu. Die Einträge haben in Schritt 1 kein Ziel.
class DiscoverRow extends ConsumerStatefulWidget {
  /// Erzeugt die Reihe.
  const DiscoverRow({required this.kind, required this.items, super.key});

  /// Welche Reihe.
  final DiscoverRowKind kind;

  /// Ihre Einträge.
  final List<DiscoverItem> items;

  /// Kennung der Reihe [kind], für Tests.
  static Key rowKey(DiscoverRowKind kind) => Key('discover-row-${kind.name}');

  @override
  ConsumerState<DiscoverRow> createState() => _DiscoverRowState();
}

class _DiscoverRowState extends ConsumerState<DiscoverRow> {
  /// `null` heißt alle.
  TourLength? _length;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool offersChoice =
        widget.kind == DiscoverRowKind.tours &&
        offersLengthChoice(widget.items.length);
    final List<DiscoverItem> shown = <DiscoverItem>[
      for (final DiscoverItem item in widget.items)
        if (!offersChoice ||
            _length == null ||
            (item.minutes != null &&
                TourLength.ofMinutes(item.minutes!) == _length))
          item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
          child: Semantics(
            header: true,
            child: Text(
              _title(strings),
              style: FactTypography.emphasis.copyWith(
                fontSize: 20,
                color: colors.ink,
              ),
            ),
          ),
        ),
        if (offersChoice)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                _choice(strings.text('discover.length.all'), null),
                for (final TourLength length in TourLength.values)
                  if (widget.items.any(
                    (DiscoverItem item) =>
                        item.minutes != null &&
                        TourLength.ofMinutes(item.minutes!) == length,
                  ))
                    _choice(_lengthLabel(strings, length), length),
              ],
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final DiscoverItem item in shown)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _Tile(item: item),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _choice(String label, TourLength? length) => ChoiceChip(
    label: ChipLabel(label),
    showCheckmark: false,
    selected: _length == length,
    onSelected: (_) => setState(() => _length = length),
  );

  String _title(AppStrings strings) => switch (widget.kind) {
    DiscoverRowKind.resume => strings.text('discover.row.resume'),
    DiscoverRowKind.themes => strings.text('discover.row.themes'),
    DiscoverRowKind.districts => strings.text('discover.row.districts'),
    DiscoverRowKind.tours => strings.text('discover.row.tours'),
    DiscoverRowKind.reading => strings.text('discover.row.reading'),
    DiscoverRowKind.games => strings.text('discover.row.games'),
    DiscoverRowKind.cities => strings.text('discover.row.cities'),
  };

  static String _lengthLabel(AppStrings strings, TourLength length) =>
      switch (length) {
        TourLength.short => strings.text('discover.length.short'),
        TourLength.medium => strings.text('discover.length.medium'),
        TourLength.long => strings.text('discover.length.long'),
      };
}

class _Tile extends ConsumerWidget {
  const _Tile({required this.item});

  final DiscoverItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? meta = discoverMeta(
      strings,
      minutes: item.minutes,
      storyCount: item.storyCount,
    );
    // Mit großer Schrift wird die Kachel breiter, damit Wörter ganz bleiben.
    final double width = (MediaQuery.textScalerOf(context).scale(16) * 10.5)
        .clamp(168, MediaQuery.sizeOf(context).width - 48);
    return MergeSemantics(
      child: Container(
        width: width,
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            KeepWordsWhole(
              child: Text(
                item.title,
                style: FactTypography.heading.copyWith(
                  fontSize: 15,
                  height: 1.25,
                  color: colors.ink,
                ),
              ),
            ),
            if (meta != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  meta,
                  style: FactTypography.mono.copyWith(
                    fontSize: 11,
                    color: colors.ink3Text,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
