import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// „Konto wirklich löschen?“, `screen-profil.jsx`, P14.
///
/// Liefert `true` nur, wenn erst das Kästchen gesetzt und dann „Endgültig
/// löschen“ getippt wurde. Danebentippen und die Zurück-Geste heißen nein.
///
/// Anders als die PWA nennt der Dialog alles, was verloren geht, und was
/// bleibt (E-104).
Future<bool> confirmDeleteAccount(
  BuildContext context,
  AppStrings strings,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _DeleteAccountDialog(strings: strings),
    ) ??
    false;

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.strings});

  final AppStrings strings;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final AppStrings strings = widget.strings;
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
                strings.text('profil.deleteConfirmTitle'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
              for (final String key in const <String>[
                'profil.deleteConfirmBody',
                'profil.deleteLosses',
                'profil.deleteKept',
              ]) ...<Widget>[
                const SizedBox(height: 8),
                WholeWordText(strings.text(key), style: body),
              ],
              const SizedBox(height: 12),
              CheckboxListTile(
                value: _understood,
                onChanged: (bool? value) =>
                    setState(() => _understood = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                activeColor: colors.red,
                title: WholeWordText(
                  strings.text('profil.deleteUnderstood'),
                  style: body.copyWith(color: colors.ink),
                ),
              ),
              const SizedBox(height: 14),
              // `PrimaryButton` sieht gesperrt genauso aus wie frei.
              Opacity(
                opacity: _understood ? 1 : 0.4,
                child: PrimaryButton(
                  label: strings.text('profil.deleteConfirmBtn'),
                  onPressed: _understood ? () => context.pop(true) : null,
                  padding: const EdgeInsets.all(12),
                  fontSize: 15,
                ),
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
