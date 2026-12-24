import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/identity/domain/password_length.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/new_password_notifier.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_hero.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_page_frame.dart';
import 'package:fact_app/features/identity/presentation/widgets/password_too_long_note.dart';
import 'package:fact_app/features/identity/presentation/widgets/reveal_auth_message.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Neues Passwort“ nach dem Link aus der Rücksetz-Mail,
/// `screen-auth.jsx:907-976` (`NewPasswordScreen`), P40.
///
/// Ohne Zurück-Pfeil, wie in der Quelle: wer jetzt nicht will, nimmt
/// „Später“. Beides führt auf die Karte (`app.jsx:1903`), nach dem Speichern
/// aber erst, wenn die Bestätigung gelesen ist (P121, E-564).
class NewPasswordPage extends ConsumerStatefulWidget {
  /// Erzeugt den Bildschirm.
  const NewPasswordPage({required this.onDone, super.key});

  /// Auf die Karte, nach dem Speichern oder nach „Später“.
  ///
  /// Kommt aus `NewPasswordRoute` in `lib/app/routing/`: die Routen gehören
  /// der App, und kein Feature importiert `lib/app/` (P18).
  final VoidCallback onDone;

  /// `paddingTop: 52`.
  static const double topInset = 52;

  /// `paddingBottom: 28`.
  static const double bottomInset = 28;

  /// `padding: '32px 24px 22px'` des Kopfblocks.
  static const EdgeInsets heroPadding = EdgeInsets.fromLTRB(24, 32, 24, 22);

  /// `padding: '0 22px'` des Formularblocks.
  static const double formHorizontalPadding = 22;

  /// `fontSize: 30` des Titels.
  static const double titleFontSize = 30;

  /// Platzhalter des zweiten Feldes, in der Quelle fest
  /// (`screen-auth.jsx:959`).
  static const String repeatPlaceholder = '••••••••';

  @override
  ConsumerState<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends ConsumerState<NewPasswordPage> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _repeat = TextEditingController();

  /// Die Meldung über dem Formular, für [revealAuthMessage].
  final GlobalKey _message = GlobalKey();

  bool _visible = false;

  /// Das neue Passwort liegt beim Server.
  bool _saved = false;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bool saved = await ref
        .read(newPasswordProvider.notifier)
        .save(password: _password.text, repeat: _repeat.text);
    if (!mounted) {
      return;
    }
    if (!saved) {
      revealAuthMessage(_message);
      return;
    }
    // Erst sagen, dass es geklappt hat (P121, E-564). Der Merker bleibt so
    // lange stehen, sonst schickte die Weiche im Router gleich zur Karte.
    FocusScope.of(context).unfocus();
    setState(() => _saved = true);
  }

  /// Erst den Merker löschen, dann gehen: solange er steht, schickt die
  /// Weiche im Router jeden Weg hierher zurück.
  void _leave() {
    ref.read(passwordRecoveryProvider.notifier).finish();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<void> saving = ref.watch(newPasswordProvider);
    final FactColors colors = context.factColors;

    return AuthPageFrame(
      topInset: NewPasswordPage.topInset,
      bottomInset: NewPasswordPage.bottomInset,
      children: <Widget>[
        const AuthHeader(onBack: null),
        Semantics(
          liveRegion: _saved,
          child: AuthHero(
            kicker: strings.text('auth.newPw.kicker'),
            title: strings.text(
              _saved ? 'auth.newPw.doneTitle' : 'auth.newPw.title',
            ),
            body: strings.text(
              _saved ? 'auth.newPw.doneBody' : 'auth.newPw.body',
            ),
            titleFontSize: NewPasswordPage.titleFontSize,
            padding: NewPasswordPage.heroPadding,
          ),
        ),
        if (_saved)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NewPasswordPage.formHorizontalPadding,
            ),
            child: PrimaryButton(
              label: strings.text('app.broken.toMap'),
              onPressed: _leave,
              padding: const EdgeInsets.all(15),
              fontSize: 17,
            ),
          )
        else
          _form(strings, colors, saving),
      ],
    );
  }

  /// `screen-auth.jsx:950-972`.
  Widget _form(AppStrings strings, FactColors colors, AsyncValue<void> saving) {
    final bool busy = saving.isLoading;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NewPasswordPage.formHorizontalPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (saving.error case final Object error)
            AuthErrorBox(
              key: _message,
              message: strings.text(
                authFailureTextKey(error),
                params: authFailureTextParams(error),
              ),
            ),
          AuthField(
            label: strings.text('auth.newPw.kicker'),
            placeholder: strings.text('onboarding.passwordHint'),
            controller: _password,
            icon: '🔒',
            obscureText: !_visible,
            autofillHints: const <String>[AutofillHints.newPassword],
            trailing: SplashPressable(
              onPressed: () => setState(() => _visible = !_visible),
              child: AuthField.trailingTapArea(
                Text(
                  strings
                      .text(_visible ? 'login.pwHide' : 'login.pwShow')
                      .toUpperCase(),
                  style: FactTypography.mono.copyWith(
                    fontSize: 11,
                    color: colors.ink2,
                    letterSpacing: 0.15,
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _password,
            builder: (context, value, _) => isPasswordTooLong(value.text)
                ? const PasswordTooLongNote()
                : const SizedBox.shrink(),
          ),
          AuthField(
            label: strings.text('auth.newPw.repeat'),
            placeholder: NewPasswordPage.repeatPlaceholder,
            controller: _repeat,
            icon: '🔒',
            obscureText: !_visible,
            autofillHints: const <String>[AutofillHints.newPassword],
          ),
          const SizedBox(height: 10),
          Opacity(
            opacity: busy ? 0.6 : 1,
            child: PrimaryButton(
              label: strings.text(
                busy ? 'onboarding.loading' : 'auth.newPw.save',
              ),
              // `unawaited`: der Notifier legt jeden Fehlschlag in seinen
              // Zustand, dieses `Future` kann nicht scheitern.
              onPressed: busy ? null : () => unawaited(_save()),
              padding: const EdgeInsets.all(15),
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: SplashPressable(
              onPressed: _leave,
              // `minHeight: 44, padding: '10px 16px'`.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    strings.text('auth.later'),
                    style: FactTypography.heading.copyWith(
                      fontSize: 15,
                      color: colors.ink2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
