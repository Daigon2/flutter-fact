import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// „Konto löschen“, solange die App nicht selbst löschen darf (P73, D10).
///
/// Sagt, dass das Löschen per E-Mail an [address] beantragt wird und in
/// welcher Frist es erledigt ist, und was dabei verloren geht. Liefert `true`
/// nur, wenn „E-Mail schreiben“ getippt wurde; die Mail öffnet der Aufrufer.
/// Danebentippen und die Zurück-Geste heißen nein.
///
/// Kein Kästchen und kein „Endgültig löschen“: hier wird nichts gelöscht,
/// und die App soll nichts versprechen, was sie gerade nicht kann.
Future<bool> askDeleteAccountByMail(
  BuildContext context,
  AppStrings strings, {
  required String address,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          _DeleteByMailDialog(strings: strings, address: address),
    ) ??
    false;

class _DeleteByMailDialog extends StatelessWidget {
  const _DeleteByMailDialog({required this.strings, required this.address});

  final AppStrings strings;
  final String address;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.5,
      color: colors.ink2,
    );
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
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WholeWordText(
                strings.text('profil.deleteByMailTitle'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              // Markierbar, damit die Adresse auch ohne Mailprogramm zu
              // übernehmen ist.
              SelectableText(
                strings.text(
                  'profil.deleteByMailBody',
                  params: <String, String>{'address': address},
                ),
                style: body.copyWith(color: colors.ink),
              ),
              for (final String key in const <String>[
                'profil.deleteConfirmBody',
                'profil.deleteLosses',
                'profil.deleteKept',
              ]) ...<Widget>[
                const SizedBox(height: 8),
                WholeWordText(strings.text(key), style: body),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: strings.text('profil.deleteByMailBtn'),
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
                  textStyle: FactTypography.heading.copyWith(fontSize: 15),
                ),
                child: Text(strings.text('common.cancel')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
