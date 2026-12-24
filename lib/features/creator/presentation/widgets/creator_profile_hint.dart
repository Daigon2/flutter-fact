import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Einstieg im Profil (P66, P107): der eigene Ballon und eine Frage.
///
/// Offen für alle. Die Quelle sperrte bis fünf gesammelte Geschichten
/// (`CREATOR_UNLOCK`, `screen-profil.jsx:1555`); das gibt es nicht mehr, ein
/// Konto genügt (Janek, 22.12.2026). Danach fragt der Creator selbst.
class CreatorProfileHint extends ConsumerWidget {
  /// Erzeugt den Hinweis.
  const CreatorProfileHint({required this.onOpen, super.key});

  /// Öffnet den Creator.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isLarge = hasCreatorLargeText(context);
    // Ein angefangener Entwurf macht sich hier bemerkbar (P121, E-662).
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    final String title = draft.title.trim();
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: colors.border2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 18, 10),
            child: Row(
              crossAxisAlignment: isLarge
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.center,
              children: <Widget>[
                // Nur der Kopf ist zu sehen, die Schnur läuft unten hinaus.
                ExcludeSemantics(
                  child: SizedBox(
                    width: 76,
                    height: 66,
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      maxHeight: double.infinity,
                      maxWidth: double.infinity,
                      child: Transform.translate(
                        offset: const Offset(0, -12),
                        child: const CreatorBalloon(
                          headSize: 38,
                          hasGround: false,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      CreatorHeadline(
                        strings.text(
                          draft.hasStory
                              ? 'creator.hint.draftTitle'
                              : 'creator.hint.title',
                        ),
                        size: 18,
                      ),
                      const SizedBox(height: 4),
                      WholeWordText(
                        !draft.hasStory
                            ? strings.text('creator.hint.body')
                            : title.isEmpty
                            ? strings.text('creator.hint.draftUntitled')
                            : strings.text(
                                'creator.hint.draft',
                                params: <String, String>{'title': title},
                              ),
                        style: creatorText(colors),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
