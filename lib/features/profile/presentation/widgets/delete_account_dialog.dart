import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Was die Person im Löschdialog bestätigt hat.
typedef AccountDeletionConsent = ({bool removeStories});

/// Prüft das Passwort und liefert den Schlüssel der Meldung, oder `null`, wenn
/// es stimmt.
typedef PasswordConfirmation = Future<String?> Function(String password);

/// „Konto wirklich löschen?“, `screen-profil.jsx`, P14 und P79.
///
/// Liefert erst etwas, wenn das Kästchen gesetzt ist und das Passwort stimmt.
/// Danebentippen und die Zurück-Geste heißen nein.
///
/// Anders als die PWA nennt der Dialog alles, was verloren geht (E-104), fragt
/// nach dem Passwort, damit niemand an einem offenen Handy ein Konto löscht,
/// und lässt die Wahl, ob auch veröffentlichte Geschichten gehen (J346).
Future<AccountDeletionConsent?> confirmDeleteAccount(
  BuildContext context,
  AppStrings strings, {
  required PasswordConfirmation onConfirmPassword,
  required AsyncValueGetter<String?> onForgotPassword,
}) => showDialog<AccountDeletionConsent>(
  context: context,
  builder: (BuildContext context) => _DeleteAccountDialog(
    strings: strings,
    onConfirmPassword: onConfirmPassword,
    onForgotPassword: onForgotPassword,
  ),
);

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({
    required this.strings,
    required this.onConfirmPassword,
    required this.onForgotPassword,
  });

  final AppStrings strings;
  final PasswordConfirmation onConfirmPassword;
  final AsyncValueGetter<String?> onForgotPassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _password = TextEditingController();
  bool _understood = false;
  bool _removeStories = false;
  bool _isAsking = false;
  String? _messageKey;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final String? problem = await _ask(
      () => widget.onConfirmPassword(_password.text),
    );
    if (!mounted) return;
    if (problem == null) {
      context.pop<AccountDeletionConsent>((removeStories: _removeStories));
      return;
    }
    setState(() => _messageKey = problem);
  }

  Future<void> _forgot() async {
    final String? problem = await _ask(widget.onForgotPassword);
    if (!mounted) return;
    setState(() => _messageKey = problem ?? 'profil.deleteForgotSent');
  }

  Future<String?> _ask(AsyncValueGetter<String?> question) async {
    setState(() {
      _isAsking = true;
      _messageKey = null;
    });
    final String? answer = await question();
    if (mounted) {
      setState(() => _isAsking = false);
    }
    return answer;
  }

  Widget _check(
    String key, {
    required bool value,
    required ValueChanged<bool> onChanged,
    required TextStyle style,
    String? hintKey,
  }) => CheckboxListTile(
    value: value,
    onChanged: _isAsking ? null : (bool? next) => onChanged(next ?? false),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: EdgeInsets.zero,
    activeColor: context.factColors.red,
    title: WholeWordText(
      widget.strings.text(key),
      style: style.copyWith(color: context.factColors.ink),
    ),
    subtitle: hintKey == null
        ? null
        : WholeWordText(widget.strings.text(hintKey), style: style),
  );

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final AppStrings strings = widget.strings;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.5,
      color: colors.ink2,
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: color),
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
              ]) ...<Widget>[
                const SizedBox(height: 8),
                WholeWordText(strings.text(key), style: body),
              ],
              const SizedBox(height: 12),
              _check(
                'profil.deleteStories',
                value: _removeStories,
                onChanged: (bool value) =>
                    setState(() => _removeStories = value),
                style: body,
                hintKey: _removeStories
                    ? 'profil.deleteStoriesGone'
                    : 'profil.deleteStoriesKept',
              ),
              _check(
                'profil.deleteUnderstood',
                value: _understood,
                onChanged: (bool value) => setState(() => _understood = value),
                style: body,
              ),
              const SizedBox(height: 12),
              WholeWordText(strings.text('profil.deletePassword'), style: body),
              const SizedBox(height: 8),
              Semantics(
                label: strings.text('profil.deletePasswordLabel'),
                child: TextField(
                  controller: _password,
                  enabled: !_isAsking,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const <String>[AutofillHints.password],
                  onChanged: (_) => setState(() => _messageKey = null),
                  style: body.copyWith(fontSize: 16, color: colors.ink),
                  cursorColor: colors.red,
                  decoration: InputDecoration(
                    enabledBorder: border(colors.border2),
                    disabledBorder: border(colors.border),
                    focusedBorder: border(colors.red),
                  ),
                ),
              ),
              if (_messageKey case final String key) ...<Widget>[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: WholeWordText(
                    strings.text(key),
                    style: body.copyWith(color: colors.ink),
                  ),
                ),
              ],
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _isAsking ? null : _forgot,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                    foregroundColor: colors.redText,
                    textStyle: FactTypography.heading.copyWith(fontSize: 15),
                  ),
                  child: Text(strings.text('profil.deleteForgot')),
                ),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: strings.text('profil.deleteConfirmBtn'),
                onPressed:
                    _understood && !_isAsking && _password.text.isNotEmpty
                    ? _delete
                    : null,
                padding: const EdgeInsets.all(12),
                fontSize: 15,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.pop(),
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
