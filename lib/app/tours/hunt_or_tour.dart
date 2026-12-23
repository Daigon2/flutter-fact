/// Schnitzeljagd oder Rundgang, nie beides (N5).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Ob eine Jagd beginnen darf. Läuft ein Rundgang, fragt erst ein Dialog. Bei
/// Ja ist der Rundgang gelöscht, bevor die Jagd etwas schreibt.
///
/// Andersherum gibt es nichts zu fragen: Während einer Jagd fehlt der
/// Umschalter, ein Rundgang lässt sich also gar nicht anfangen.
Future<bool> mayStartHunt(BuildContext context, WidgetRef ref) async {
  if (!ref.read(tourIsWalkingProvider)) {
    return true;
  }
  final AppStrings strings = ref.read(appStringsProvider);
  final bool ends =
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => _EndTourDialog(strings),
      ) ??
      false;
  if (!ends || !context.mounted) {
    return false;
  }
  ref.read(activeTourProvider.notifier).finish();
  return true;
}

/// Eigene Fläche statt `AlertDialog`: Dessen Knöpfe laufen bei dreifacher
/// Schrift aus dem Bild, diese scrollen mit.
class _EndTourDialog extends StatelessWidget {
  const _EndTourDialog(this.strings);

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Dialog(
      backgroundColor: colors.surface2,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: colors.border2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WholeWordText(
                strings.text('walk.endAsk'),
                style: FactTypography.heading.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              WholeWordText(
                strings.text('walk.huntAsk'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink2,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: strings.text('walk.end'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
                onPressed: () => context.pop(true),
              ),
              TextButton(
                onPressed: () => context.pop(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: WholeWordText(
                  strings.text('walk.goOn'),
                  style: FactTypography.heading.copyWith(
                    fontSize: 15,
                    color: colors.ink2,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
