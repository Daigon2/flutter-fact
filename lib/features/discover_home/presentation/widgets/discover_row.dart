import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/page_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_entry_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Reihe: Überschrift und eine waagrechte Liste. Bei den Touren kommt ab
/// sechs die Wahl nach Dauer dazu.
class DiscoverRow extends ConsumerStatefulWidget {
  /// Erzeugt die Reihe.
  const DiscoverRow({
    required this.kind,
    required this.items,
    required this.pictureOf,
    required this.onOpen,
    super.key,
  });

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  /// Öffnet das Ziel eines Eintrags.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Kennung des Eintrags [id], für Tests.
  static Key tileKey(String id) => Key('discover-tile-$id');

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
    // „Zum Reinlesen“ hält immer Platz für Bild und Titel: Echte Geschichten
    // kommen später, und darunter soll dann nichts springen.
    final bool hasPictures =
        widget.kind == DiscoverRowKind.reading ||
        widget.items.any((DiscoverItem item) => item.pictureId != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DiscoverHeading(_title(strings)),
        if (offersChoice)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 6,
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
                    child: _Tile(
                      key: DiscoverRow.tileKey(item.id),
                      item: item,
                      pictureOf: widget.pictureOf,
                      hasPictures: hasPictures,
                      titleLines: widget.kind == DiscoverRowKind.reading
                          ? 3
                          : null,
                      onOpen: widget.onOpen,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Eng gesetzt, damit die vier ab 360 Pixeln in eine Zeile passen.
  Widget _choice(String label, TourLength? length) => ChoiceChip(
    label: ChipLabel(label),
    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    materialTapTargetSize: MaterialTapTargetSize.padded,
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
  const _Tile({
    required this.item,
    required this.pictureOf,
    required this.hasPictures,
    required this.titleLines,
    required this.onOpen,
    super.key,
  });

  final DiscoverItem item;
  final DiscoverPictureOf pictureOf;

  /// Ob die Reihe Bilder hat. Ein Eintrag ohne eigenes zeigt dann den
  /// Verlauf, damit die Titel auf einer Höhe stehen.
  final bool hasPictures;

  /// So viele Zeilen bekommt der Titel, auch wenn er kürzer ist. `null`: so
  /// viele, wie er braucht.
  final int? titleLines;
  final ValueChanged<DiscoverTarget> onOpen;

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
    final TextStyle titleStyle = FactTypography.heading.copyWith(
      fontSize: 15,
      height: 1.25,
      color: colors.ink,
    );
    final Widget box = Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 92),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Ohne Schild: der Nachweis steht auf der Seite dahinter und in
          // „Bildnachweise“ im Profil.
          if (hasPictures)
            SizedBox(
              height: 104,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  PictureOverGradient(
                    start: const Color(0xFF3B2A1E),
                    end: const Color(0xFF8A6A4A),
                    asset: switch (item.pictureId) {
                      final String id => pictureOf(id)?.asset,
                      null => null,
                    },
                  ),
                  // Ohne Netz bleibt der Verlauf stehen.
                  if (item.pictureUrl case final String url)
                    Image.network(
                      url,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      cacheWidth:
                          (width * MediaQuery.devicePixelRatioOf(context))
                              .round(),
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: switch (titleLines) {
              null => KeepWordsWhole(
                child: Text(item.title, style: titleStyle),
              ),
              final int lines => ConstrainedBox(
                constraints: BoxConstraints(
                  // Aufgerundet wie die Zeilen selbst.
                  minHeight:
                      (MediaQuery.textScalerOf(context).scale(15) *
                              1.25 *
                              lines)
                          .ceilToDouble(),
                ),
                child: KeepWordsWhole(
                  child: Text(
                    item.title,
                    style: titleStyle,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            },
          ),
          const Spacer(),
          if (meta == null)
            const SizedBox(height: 12)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
    );
    final VoidCallback? onTap = switch (item.target) {
      final DiscoverTarget target => () => onOpen(target),
      null => null,
    };
    // Ohne Ziel weder antippbar noch als Knopf vorgelesen.
    return onTap == null
        ? MergeSemantics(child: box)
        : MergeSemantics(
            child: Semantics(
              button: true,
              child: TapArea(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: box,
              ),
            ),
          );
  }
}
