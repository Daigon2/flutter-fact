import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/reveal_auth_message.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Knopf „Mail noch einmal senden“ samt Antwort (P117, J112).
///
/// Steht auf der Anmeldung unter „Bitte zuerst E-Mail bestätigen.“ und auf der
/// Registrierung unter dem Hinweis auf die Mail. Die PWA kennt ihn nicht: geht
/// dort die Mail verloren, kommt niemand mehr ins Konto (E-331).
///
/// Solange die Sperre läuft, zählt der Knopf herunter und tut nichts.
class ConfirmationMailResend extends ConsumerStatefulWidget {
  /// Erzeugt den Knopf für [address].
  const ConfirmationMailResend({required this.address, super.key});

  /// Die Adresse, mit der die Anmeldung oder Registrierung lief. Nicht der
  /// Inhalt des Feldes: das kann der Nutzer danach geändert haben.
  final String address;

  @override
  ConsumerState<ConfirmationMailResend> createState() =>
      _ConfirmationMailResendState();
}

class _ConfirmationMailResendState
    extends ConsumerState<ConfirmationMailResend> {
  final GlobalKey _answer = GlobalKey();
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    await ref
        .read(confirmationMailProvider.notifier)
        .resend(email: widget.address);
    if (mounted) {
      revealAuthMessage(_answer);
    }
  }

  /// Läuft nur, solange es etwas herunterzuzählen gibt.
  void _keepTicking({required bool locked}) {
    if (!locked) {
      _tick?.cancel();
      _tick = null;
      return;
    }
    _tick ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<String?> mail = ref.watch(confirmationMailProvider);
    ref.watch(confirmationMailLockProvider);
    final Duration remaining = ref
        .read(confirmationMailLockProvider.notifier)
        .remaining(widget.address);
    final bool locked = remaining > Duration.zero;
    _keepTicking(locked: locked);

    final String label = switch ((mail.isLoading, locked)) {
      (true, _) => strings.text('login.sending'),
      (false, true) => strings.text(
        'login.confirmResendWait',
        params: <String, String>{
          'n': '${(remaining.inMilliseconds / 1000).ceil()}',
        },
      ),
      _ => strings.text('login.confirmResend'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AuthErrorBox.bottomSpacing),
          child: _button(
            context,
            label: label,
            enabled: !locked && !mail.isLoading,
          ),
        ),
        if (mail.error case final Object error when !mail.isLoading)
          Semantics(
            key: _answer,
            liveRegion: true,
            child: AuthErrorBox(
              message: strings.text(
                confirmationMailFailureTextKey(error),
                params: authFailureTextParams(error),
              ),
            ),
          ),
        if (mail case AsyncData<String?>(value: final String address))
          Semantics(
            key: _answer,
            liveRegion: true,
            child: AuthNoticeBox(
              message: strings.text(
                'login.confirmResent',
                params: <String, String>{'email': address},
              ),
            ),
          ),
      ],
    );
  }

  Widget _button(
    BuildContext context, {
    required String label,
    required bool enabled,
  }) {
    final FactColors colors = context.factColors;
    final Widget face = Container(
      constraints: const BoxConstraints(minHeight: AuthField.minTapSize),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.all(
          Radius.circular(AuthErrorBox.cornerRadius),
        ),
        border: Border.all(color: colors.border2, width: 1.5),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(
          fontSize: 14,
          color: enabled ? colors.redText : colors.ink3Text,
        ),
      ),
    );
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        container: true,
        child: face,
      );
    }
    return SplashPressable(onPressed: () => unawaited(_resend()), child: face);
  }
}
