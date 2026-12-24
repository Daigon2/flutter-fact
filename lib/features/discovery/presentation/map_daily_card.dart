/// Die Geschichte des Tages unten auf der Karte, `DailyStoryCard` in
/// `daily-story.jsx:362-413` (P54).
///
/// Wann sie statt der Fakten-Karte steht, entscheidet `showsDailyCard`
/// (`domain/map_daily.dart`); gesetzt wird sie in `fact_collect_overlay.dart`,
/// an derselben Stelle wie die Fakten-Karte.
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/core/widgets/rolling_area.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Karte. Ein Tipp öffnet die Geschichte, das Kreuz blendet sie für
/// heute aus.
class MapDailyCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const MapDailyCard({
    required this.invite,
    required this.onOpen,
    this.onHide,
    super.key,
  });

  /// Was die Karte zeigt.
  final MapDailyInvite invite;

  /// Öffnet `/daily`.
  final VoidCallback onOpen;

  /// „Für heute ausblenden“. Ohne Ziel gibt es kein Kreuz.
  final VoidCallback? onHide;

  /// Kennung für Tests.
  static const Key cardKey = Key('map-daily-card');

  /// Kennung für Tests.
  static const Key hideKey = Key('map-daily-card-hide');

  /// `nfbCardIn 0.32s`.
  static const Duration enterIn = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? const Color(0xFFF5F0E8) : const Color(0xFF1A1208);
    final Color ink3 = dark ? const Color(0xFFB0A898) : const Color(0xFF5C4A30);
    final String? city = invite.cityName;
    final String kicker = invite.hidesCity
        ? strings.text('daily.card.kickerCity')
        : city == null
        ? strings.text('daily.today')
        : strings.text(
            'daily.card.kicker',
            params: <String, String>{'city': city},
          );

    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final TextStyle headline = FactTypography.heading.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      height: 1.2,
      color: ink,
    );
    final Widget card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        color: dark ? const Color(0xF01C1814) : const Color(0xF7FFFDF9),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x38140C06),
            offset: Offset(0, 10),
            blurRadius: 28,
          ),
          BoxShadow(
            color: Color(0x1F140C06),
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: <Widget>[
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  button: true,
                  child: InkWell(
                    key: cardKey,
                    onTap: onOpen,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: mapCardMaxHeight(
                          screenHeight: MediaQuery.sizeOf(context).height,
                          bottomOffset:
                              math.max(
                                24,
                                MediaQuery.paddingOf(context).bottom,
                              ) +
                              70,
                        ),
                      ),
                      child: RollingArea(
                        padding: EdgeInsets.fromLTRB(
                          10,
                          10,
                          onHide == null ? 10 : 6,
                          10,
                        ),
                        child: Row(
                          children: <Widget>[
                            // Bei großer Schrift braucht der Text die ganze Breite.
                            if (!isLarge) ...<Widget>[
                              ExcludeSemantics(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(14),
                                  ),
                                  child: SizedBox.square(
                                    dimension: 58,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: <Widget>[
                                        PictureOverGradient(
                                          start: Color(invite.gradientStart),
                                          end: Color(invite.gradientEnd),
                                          asset: invite.pictureAsset,
                                        ),
                                        if (invite.hidesCity)
                                          Center(
                                            child: Text(
                                              '?',
                                              textScaler: TextScaler.noScaling,
                                              style: FactTypography.displayTitle
                                                  .copyWith(
                                                    fontSize: 28,
                                                    color: const Color(
                                                      0xFFF5C518,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  WholeWordText(
                                    kicker.toUpperCase(),
                                    style: FactTypography.mono.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.9,
                                      // `#E8380D` misst hier nur 4,0 : 1.
                                      color: context.factColors.redText,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  if (isLarge)
                                    WholeWordText(
                                      invite.headline,
                                      style: headline,
                                    )
                                  else
                                    Text(
                                      invite.headline,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: headline,
                                    ),
                                  if (invite.answered) ...<Widget>[
                                    const SizedBox(height: 3),
                                    Text(
                                      strings.text('daily.card.done'),
                                      style: FactTypography.bodyText.copyWith(
                                        fontSize: 12.5,
                                        color: ink3,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (onHide case final VoidCallback hide)
              Semantics(
                container: true,
                onTap: hide,
                button: true,
                label: strings.text('daily.card.hide'),
                excludeSemantics: true,
                child: InkWell(
                  key: hideKey,
                  onTap: hide,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(20),
                  ),
                  child: SizedBox(
                    width: 48,
                    height: 78,
                    // Die vier Punkte mehr liegen links, das Kreuz steht, wo
                    // es stand (P121, E-621).
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Center(
                        child: Text(
                          '×',
                          style: TextStyle(
                            fontSize: 20,
                            height: 1,
                            color: ink3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return card;
    }
    // `nfbCardIn`: von unten herein, einmal beim Erscheinen.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: enterIn,
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (BuildContext context, double t, Widget? child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: Transform.scale(
            scale: 0.96 + 0.04 * t,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
      ),
      child: card,
    );
  }
}
