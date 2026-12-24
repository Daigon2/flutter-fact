import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Fragt vor dem Start, wenn der Weg zur ersten Station nicht in die gewählte
/// Zeit passt (E-526). Der Generator rechnet ihn dann nicht mit.
///
/// Eigene Fläche statt `AlertDialog`: Dessen Knöpfe laufen bei dreifacher
/// Schrift aus dem Bild, diese scrollen mit.
class HuntFarStartDialog extends StatelessWidget {
  const HuntFarStartDialog._({
    required this.strings,
    required this.walkMinutes,
    required this.huntMinutes,
  });

  final AppStrings strings;
  final int walkMinutes;
  final int huntMinutes;

  /// Losgehen, für Tests.
  static const Key goKey = Key('hunt-far-start-go');

  /// Zurück zur Auswahl, für Tests.
  static const Key otherKey = Key('hunt-far-start-other');

  /// Ob es trotzdem losgeht.
  static Future<bool> ask(
    BuildContext context, {
    required AppStrings strings,
    required int walkMinutes,
    required int huntMinutes,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => HuntFarStartDialog._(
          strings: strings,
          walkMinutes: walkMinutes,
          huntMinutes: huntMinutes,
        ),
      ) ??
      false;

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
                strings.text(
                  'hunt.farStart.title',
                  params: <String, String>{'n': '$walkMinutes'},
                ),
                style: FactTypography.heading.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              WholeWordText(
                strings.text(
                  'hunt.farStart.text',
                  params: <String, String>{'m': '$huntMinutes'},
                ),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink2,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                key: otherKey,
                label: strings.text('hunt.farStart.other'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
                onPressed: () => context.pop(false),
              ),
              const SizedBox(height: 4),
              TextButton(
                key: goKey,
                onPressed: () => context.pop(true),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: WholeWordText(
                  strings.text('hunt.farStart.go'),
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
