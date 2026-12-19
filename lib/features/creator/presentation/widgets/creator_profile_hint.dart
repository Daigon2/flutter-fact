import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab so vielen gesammelten Geschichten öffnet der Creator,
/// `CREATOR_UNLOCK` (`screen-profil.jsx:1555`).
const int creatorUnlockCount = 5;

/// Der Hinweis „Eigene Geschichten schreiben“ im Profil (P66),
/// `screen-profil.jsx:1780-1817`.
///
/// Gesperrt bis [creatorUnlockCount] Funde, dann ein Tipp zum Creator. Ein
/// Gast bekommt den Weg zur Anmeldung, wie das Konto-Blatt der Quelle.
/// Gesammeltes und Sitzung gehören anderen Features; die Route reicht sie
/// herein (Regel 8).
class CreatorProfileHint extends ConsumerWidget {
  /// Erzeugt den Hinweis.
  const CreatorProfileHint({
    required this.collectedCount,
    required this.isSignedIn,
    required this.onOpen,
    required this.onSignIn,
    super.key,
  });

  /// Wie viele Geschichten gesammelt sind.
  final int collectedCount;

  /// Ob ein Konto angemeldet ist.
  final bool isSignedIn;

  /// Öffnet den Creator.
  final VoidCallback onOpen;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool unlocked = collectedCount >= creatorUnlockCount;
    final String subtitle = !unlocked
        ? '${strings.text('profil.creatorTeaser', params: <String, String>{'n': '$creatorUnlockCount'})} '
              '${strings.plural('profil.creatorLockedNP', creatorUnlockCount - collectedCount)}'
        : strings.text(
            isSignedIn
                ? 'profil.creatorUnlocked'
                : 'profil.creatorNeedsAccount',
          );
    final Widget body = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: unlocked ? colors.redSoft : colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(
          color: unlocked ? colors.red.withValues(alpha: 0.45) : colors.border2,
          width: 1.5,
        ),
      ),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            child: Text(
              unlocked ? '✏️' : '🔒',
              style: const TextStyle(fontSize: 20, height: 1),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.text(
                    unlocked
                        ? 'profil.creatorTitleUnlocked'
                        : 'profil.creatorTitleLocked',
                  ),
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    height: 1.2,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 13,
                    height: 1.4,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
          if (unlocked)
            ExcludeSemantics(
              child: Text(
                '›',
                style: FactTypography.heading.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: colors.redText,
                ),
              ),
            ),
        ],
      ),
    );
    if (!unlocked) {
      return body;
    }
    return Semantics(
      button: true,
      child: InkWell(
        onTap: isSignedIn ? onOpen : onSignIn,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        child: body,
      ),
    );
  }
}
