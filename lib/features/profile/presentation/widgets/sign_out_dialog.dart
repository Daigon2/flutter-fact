import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// „Wirklich abmelden?“, `screen-profil.jsx:2220-2260`, P40.
///
/// Liefert `true` nur nach einem Tipp auf „Abmelden“. Danebentippen und die
/// Zurück-Geste heißen nein. [note] sagt, was das Abmelden noch beendet oder
/// löscht, etwa eine laufende Runde (P126) oder die Lese-Serie (E-634).
Future<bool> confirmSignOut(
  BuildContext context,
  AppStrings strings, {
  String? note,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          _SignOutDialog(strings: strings, note: note),
    ) ??
    false;

class _SignOutDialog extends StatelessWidget {
  const _SignOutDialog({required this.strings, required this.note});

  final AppStrings strings;
  final String? note;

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
        constraints: const BoxConstraints(maxWidth: 320),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WholeWordText(
                strings.text('profil.signOutConfirmTitle'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              WholeWordText(
                strings.text('profil.signOutConfirmBody'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink2,
                ),
              ),
              if (note case final String note)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: WholeWordText(
                    note,
                    style: FactTypography.bodyEmphasis.copyWith(
                      fontSize: 15,
                      height: 1.5,
                      color: colors.ink,
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              // Untereinander statt nebeneinander wie in der Quelle: bei
              // „Groß“ und 320 px passen beide Beschriftungen sonst nicht in
              // ihre Hälfte.
              PrimaryButton(
                label: strings.text('profil.signOut'),
                onPressed: () => context.pop(true),
                padding: const EdgeInsets.all(12),
                fontSize: 15,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.pop(false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: colors.ink,
                  side: BorderSide(color: colors.border2),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                child: WholeWordText(
                  strings.text('common.cancel'),
                  style: FactTypography.heading.copyWith(
                    fontSize: 15,
                    color: colors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
