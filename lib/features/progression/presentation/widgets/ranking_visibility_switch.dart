import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/application/ranking_visibility_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Schalter hinter „In der Rangliste zeigen“ in den Einstellungen (P10b).
///
/// Ohne bestätigten Stand gibt es keinen Schalter, sondern „Lädt …“ oder den
/// Fehler: jede Stellung wäre eine Behauptung.
class RankingVisibilitySwitch extends ConsumerWidget {
  /// Erzeugt den Schalter.
  const RankingVisibilitySwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final AsyncValue<RankingVisibility> loaded = ref.watch(
      rankingVisibilityProvider(account),
    );
    final RankingVisibility? setting = loaded.value;

    if (setting == null) {
      if (!loaded.hasError) {
        return _note(strings.text('rally.ui.loading'), colors.ink2);
      }
      return Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          _note(strings.text('rally.ui.event.loadError'), colors.ink2),
          OutlinedButton(
            onPressed: () => ref
                .read(loadRecoveryProvider)
                .retryNow(also: rankingVisibilityProvider(account)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: colors.ink,
              side: BorderSide(color: colors.border2),
              textStyle: FactTypography.heading.copyWith(fontSize: 14),
            ),
            child: Text(strings.text('rally.ui.retry')),
          ),
        ],
      );
    }

    return Wrap(
      spacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (setting.isSaving)
          _note(strings.text('rally.org.editor.saving'), colors.ink2)
        else if (setting.saveFailed)
          _note(strings.text('profil.usernameSaveFailed'), colors.redText),
        MergeSemantics(
          child: Semantics(
            label: strings.text('ranking.showMe'),
            child: Switch(
              value: setting.visible,
              activeTrackColor: colors.red,
              onChanged: setting.isSaving
                  ? null
                  : (bool visible) => reportDetached(
                      ref
                          .read(rankingVisibilityProvider(account).notifier)
                          .change(visible: visible),
                      origin: 'progression.ranking_visibility',
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// Eine Meldung, die ein Screenreader von selbst vorliest.
  static Widget _note(String text, Color color) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: FactTypography.bodyText.copyWith(fontSize: 14, color: color),
    ),
  );
}
