import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein mitgeliefertes Bild samt Nachweis, von der App-Komposition.
typedef DiscoverPicture = ({String asset, Widget credit});

/// Löst die Bildkennung einer Karte auf, `null` ohne Bild.
typedef DiscoverPictureOf = DiscoverPicture? Function(String pictureId);

/// Die Zeile über dem Titel einer Karte.
String discoverKindLabel(AppStrings strings, StageKind kind) => switch (kind) {
  StageKind.dailyStory => strings.text('daily.kicker'),
  StageKind.guessQuestion => strings.text('discover.kind.guessQuestion'),
  StageKind.tour => strings.text('discover.kind.tour'),
  StageKind.theme => strings.text('discover.kind.theme'),
  StageKind.otherCity => strings.text('discover.kind.otherCity'),
};

/// Dauer oder Anzahl in Worten, `null` ohne beides.
String? discoverMeta(AppStrings strings, {int? minutes, int? storyCount}) {
  if (minutes != null) {
    return strings.text(
      'discover.minutes',
      params: <String, String>{'n': strings.number(minutes)},
    );
  }
  return storyCount == null
      ? null
      : strings.plural('discover.stories', storyCount);
}

/// Die Bühne: große Karten zum Wischen, die nächste schaut an, darunter Punkte.
class DiscoverStage extends ConsumerStatefulWidget {
  /// Erzeugt die Bühne.
  const DiscoverStage({
    required this.cards,
    required this.pictureOf,
    required this.onOpenDaily,
    super.key,
  });

  /// Die Karten in ihrer Reihenfolge.
  final List<StageCard> cards;

  /// Die Bilder.
  final DiscoverPictureOf pictureOf;

  /// Geschichte des Tages und Ratefrage.
  final VoidCallback onOpenDaily;

  /// Kennung der Karte [id], für Tests.
  static Key cardKey(String id) => Key('discover-stage-$id');

  @override
  ConsumerState<DiscoverStage> createState() => _DiscoverStageState();
}

class _DiscoverStageState extends ConsumerState<DiscoverStage> {
  /// So viel Breite hat eine Karte, der Rest zeigt die nächste.
  final PageController _pages = PageController(viewportFraction: 0.86);
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final double scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final double height =
        (MediaQuery.sizeOf(context).height * 0.4).clamp(240, 360) +
        150 * math.max(0, scale - 1);
    final int count = widget.cards.length;
    final int page = math.min(_page, count - 1);
    return Column(
      children: <Widget>[
        SizedBox(
          height: height,
          child: PageView.builder(
            controller: _pages,
            padEnds: false,
            itemCount: count,
            onPageChanged: (int next) => setState(() => _page = next),
            itemBuilder: (BuildContext context, int index) {
              final StageCard card = widget.cards[index];
              return Padding(
                padding: const EdgeInsets.only(left: 16),
                child: _StageTile(
                  key: DiscoverStage.cardKey(card.id),
                  card: card,
                  picture: switch (card.pictureId) {
                    final String id => widget.pictureOf(id),
                    null => null,
                  },
                  onTap: switch (card.kind) {
                    StageKind.dailyStory ||
                    StageKind.guessQuestion => widget.onOpenDaily,
                    // Ohne Ziel in Schritt 1.
                    StageKind.tour ||
                    StageKind.theme ||
                    StageKind.otherCity => null,
                  },
                ),
              );
            },
          ),
        ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              container: true,
              label: strings.text(
                'discover.stage.position',
                params: <String, String>{
                  'n': strings.number(page + 1),
                  'total': strings.number(count),
                },
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < count; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == page ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == page ? colors.red : colors.border2,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StageTile extends ConsumerWidget {
  const _StageTile({
    required this.card,
    required this.picture,
    required this.onTap,
    super.key,
  });

  final StageCard card;
  final DiscoverPicture? picture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? meta = discoverMeta(
      strings,
      minutes: card.minutes,
      storyCount: card.storyCount,
    );
    final Widget face = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        PictureOverGradient(
          start: const Color(0xFF3B2A1E),
          end: const Color(0xFF8A6A4A),
          asset: picture?.asset,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: <double>[0.3, 1],
              colors: <Color>[Color(0x000E0B09), Color(0xE60E0B09)],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomLeft,
          child: SingleChildScrollView(
            reverse: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                WholeWordText(
                  discoverKindLabel(strings, card.kind).toUpperCase(),
                  style: FactTypography.mono.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    letterSpacing: 0.9,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
                const SizedBox(height: 4),
                ClampedText(
                  card.title,
                  maxLines: 3,
                  style: FactTypography.displayTitle.copyWith(
                    fontSize: 24,
                    height: 1.1,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
                if (meta != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 13,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
    final Widget? credit = picture?.credit;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (onTap == null)
            MergeSemantics(child: face)
          else
            MergeSemantics(
              child: Semantics(
                button: true,
                child: TapArea(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: face,
                ),
              ),
            ),
          if (credit != null) Positioned(top: 0, right: 0, child: credit),
        ],
      ),
    );
  }
}
