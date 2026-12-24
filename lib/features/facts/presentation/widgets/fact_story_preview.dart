import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:fact_app/features/facts/presentation/fact_sources.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_sheet_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Geschichte, wie die Fakt-Seite sie nach der Freigabe zeigt (P107).
///
/// Dieselbe Kapsel, derselbe Titel, derselbe Absatz, dieselben Quellen. Im Kopf
/// steht das eigene Foto (P127) oder der Ballon: welche Stadt es wird,
/// entscheidet sich erst mit der Freigabe (J172). Was die Seite dazu an Knöpfen hat
/// (Vorlesen, Merken, Sammeln), gehört nicht in eine Vorschau.
class FactStoryPreview extends ConsumerWidget {
  /// Erzeugt sie.
  const FactStoryPreview({
    required this.title,
    required this.body,
    required this.source,
    required this.categoryId,
    this.author,
    this.balloon,
    this.picture,
    super.key,
  });

  /// Der Titel.
  final String title;

  /// Die Geschichte.
  final String body;

  /// Die Quelle, leer ohne.
  final String source;

  /// Die Kategorie, `null` wenn die Redaktion sie wählt.
  final String? categoryId;

  /// Der Benutzername darunter, `null` ohne.
  final String? author;

  /// Der Ballon der Geschichte. Er steht im Kopf, wo ein Fakt mit Bild sein
  /// Bild hat; ohne ihn wäre dort nur der Verlauf.
  final Widget? balloon;

  /// Das eigene Foto. Es füllt den Kopf wie das Bild eines Fakts, und der Ballon
  /// macht ihm Platz.
  final Widget? picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactDetailPalette palette = FactDetailPalette.of(
      Theme.of(context).brightness,
    );
    final FactCategory? look = switch (categoryId) {
      final String id => FactCategory.ofId(id),
      null => null,
    };
    final List<FactSource> sources = factSourcesOf(source);
    return Stack(
      children: <Widget>[
        SizedBox(
          height: FactPage.heroMinHeight,
          child: ClipRect(
            child: FactHeroBackdrop(
              colors: factHeroGradientOf(Fact.defaultHeroColors),
              tint: look?.color,
              palette: palette,
              height: FactPage.heroMinHeight,
              image: picture,
            ),
          ),
        ),
        if (balloon case final Widget balloon when picture == null)
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            left: 0,
            right: 0,
            height:
                FactPage.heroMinHeight -
                FactPage.sheetOverlap -
                MediaQuery.paddingOf(context).top,
            child: Center(child: ExcludeSemantics(child: balloon)),
          ),
        Padding(
          padding: const EdgeInsets.only(
            top: FactPage.heroMinHeight - FactPage.sheetOverlap,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(FactPage.sheetCornerRadius),
              ),
            ),
            child: Padding(
              padding: FactPage.sheetPadding.copyWith(bottom: 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FactPullHandle(palette: palette),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: look == null
                        ? WholeWordText(
                            strings.text('creator.look.openCategory'),
                            style: FactTypography.bodyText.copyWith(
                              fontSize: 13,
                              height: 1.4,
                              color: palette.ink3,
                            ),
                          )
                        : FactCategoryChip(
                            look: look,
                            label: strings.text(look.nameKey),
                            palette: palette,
                          ),
                  ),
                  const SizedBox(height: 12),
                  FactTitle(title, palette: palette),
                  if (author case final String name)
                    FactAuthorLine(
                      strings.text(
                        'fact.toldBy',
                        params: <String, String>{'name': name},
                      ),
                      palette: palette,
                    ),
                  const SizedBox(height: 14),
                  WholeWordText(body, style: factParagraphStyle(palette)),
                  const SizedBox(height: 10),
                  if (sources.isNotEmpty)
                    FactSourcesCard(
                      heading: strings.text('fact.sources'),
                      sources: sources,
                      palette: palette,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
