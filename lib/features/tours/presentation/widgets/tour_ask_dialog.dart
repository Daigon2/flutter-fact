/// Eine Frage mit Ja und Nein, bevor etwas am Rundgang verloren geht.
library;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Liefert `true` für Ja.
///
/// Eigene Fläche statt `AlertDialog`: Dessen Knöpfe laufen bei dreifacher
/// Schrift aus dem Bild, diese scrollen mit.
class TourAskDialog extends StatelessWidget {
  /// Erzeugt ihn.
  const TourAskDialog({
    required this.question,
    required this.yes,
    required this.no,
    this.detail,
    super.key,
  });

  /// Die Frage.
  final String question;

  /// Mehr dazu.
  final String? detail;

  /// Der rote Knopf.
  final String yes;

  /// Der leise.
  final String no;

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
                question,
                style: FactTypography.heading.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              if (detail case final String detail) ...<Widget>[
                const SizedBox(height: 8),
                WholeWordText(
                  detail,
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 15,
                    height: 1.5,
                    color: colors.ink2,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: yes,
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
                  no,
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
