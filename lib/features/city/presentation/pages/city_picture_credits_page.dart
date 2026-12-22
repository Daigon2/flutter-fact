import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle Bildnachweise der Stadt-Intros, `/profile/image-credits` (P95).
///
/// Erreichbar aus dem Profil neben Impressum und Lizenzen, damit man einen
/// Nachweis auch findet, wenn das Intro der Stadt nicht mehr erscheint.
class CityPictureCreditsPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const CityPictureCreditsPage({required this.onClose, super.key});

  /// „‹ Profil“ oben links. Die Route entscheidet, wohin es zurückgeht.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: strings.text('cityintro.credit.pageTitle'),
              backLabel: '‹ ${strings.text('tab.profil')}',
              onClose: onClose,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: <Widget>[
                  Text(
                    strings.text('cityintro.credit.pageIntro'),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 15,
                      color: colors.ink2,
                    ),
                  ),
                  for (final CityIntro intro
                      in cityIntrosBySlug.values) ...<Widget>[
                    const SizedBox(height: 22),
                    Semantics(
                      header: true,
                      child: Text(
                        intro.welcome.title.inLanguage(strings.language.code),
                        style: FactTypography.heading.copyWith(
                          fontSize: 17,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    for (final CityIntroCard card in intro.cards)
                      if (cityPictureOf(card) case final CityPicture picture)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: CityPictureAttribution(
                            picture: picture,
                            tint: isTintedInIntro(picture)
                                ? CityPictureTint.onSomeCards
                                : CityPictureTint.none,
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
