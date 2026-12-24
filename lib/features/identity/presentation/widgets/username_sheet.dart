import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_choice_notifier.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Fragt das Konto [userId] nach seinem Benutzernamen (P129c, Fall B10).
/// `true`, wenn es danach einen hat.
Future<bool> showUsernameSheet(
  BuildContext context, {
  required String userId,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.factColors.surface2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => UsernameSheet(userId: userId),
    ) ??
    false;

/// Das Blatt mit demselben Feld wie bei der Registrierung.
class UsernameSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt für [userId].
  const UsernameSheet({required this.userId, super.key});

  /// „Namen nehmen“.
  static const Key saveKey = Key('username-sheet-save');

  /// Das Konto, für das gefragt wird.
  final String userId;

  @override
  ConsumerState<UsernameSheet> createState() => _UsernameSheetState();
}

class _UsernameSheetState extends ConsumerState<UsernameSheet> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bool isSet = await ref
        .read(usernameChoiceProvider.notifier)
        .save(userId: widget.userId, username: _name.text);
    if (isSet && mounted) {
      context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final UsernameChoice choice = ref.watch(usernameChoiceProvider);
    final UsernameStatus status = switch (choice) {
      UsernameChoice.taken => UsernameStatus.taken,
      UsernameChoice.notAllowed => UsernameStatus.notAllowed,
      _ => ref.watch(usernameCheckProvider),
    };
    final bool isSaving = choice == UsernameChoice.saving;
    final bool canSave =
        !isSaving && _name.text.isNotEmpty && !blocksSignup(status);
    // Außen und nicht als Rand der Rolle: sonst reicht sie unter die Tastatur
    // und hält für sichtbar, was dort liegt (P121, E-694).
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                strings.text('comments.name.title'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.text('comments.name.body'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14.5,
                height: 1.45,
                color: colors.ink2,
              ),
            ),
            const SizedBox(height: 14),
            UsernameField(
              controller: _name,
              status: status,
              onChanged: (String value) {
                ref.read(usernameChoiceProvider.notifier).onChanged();
                ref.read(usernameCheckProvider.notifier).onChanged(value);
                setState(() {});
              },
              label: strings.text('username.label'),
              placeholder: strings.text('username.placeholder'),
              hint: strings.text('comments.name.hint'),
              checkingBadge: strings.text('username.checking'),
              takenBadge: strings.text('username.taken'),
              notAllowedBadge: strings.text('username.notAllowed'),
              problem: switch (usernameProblemKey(_name.text)) {
                final String key => strings.text(key),
                null => null,
              },
            ),
            if (choice == UsernameChoice.failed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    strings.text('comments.name.failed'),
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      height: 1.4,
                      color: colors.redText,
                    ),
                  ),
                ),
              ),
            // `PrimaryButton` sperrt nur, blass macht ihn der Aufrufer.
            Opacity(
              opacity: canSave ? 1 : 0.45,
              child: PrimaryButton(
                key: UsernameSheet.saveKey,
                label: strings.text('comments.name.save'),
                onPressed: canSave ? () => unawaited(_save()) : null,
              ),
            ),
            TextButton(
              onPressed: isSaving ? null : () => context.pop(false),
              style: TextButton.styleFrom(
                foregroundColor: colors.ink2,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.text('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}
