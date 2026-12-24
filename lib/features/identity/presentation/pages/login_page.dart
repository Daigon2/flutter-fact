import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/navigation/return_to_origin.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_email_draft.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/login_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_hero.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_oauth_section.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_page_frame.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_switch_line.dart';
import 'package:fact_app/features/identity/presentation/widgets/confirmation_mail_resend.dart';
import 'package:fact_app/features/identity/presentation/widgets/reveal_auth_message.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Anmeldung, `02_Frontend/app/screen-auth.jsx:428-556` (`LoginScreen`).
///
/// ## Passwort vergessen (P74)
///
/// „Vergessen?“ am Passwort-Label fordert die Rücksetz-Mail an, wie
/// `handleForgot` der Quelle (`screen-auth.jsx:553-571`): ohne Adresse
/// `login.errResetNoEmail`, während des Sendens `login.sending` als reiner
/// Text, danach `login.resetSent` im grünen Kasten. Anders als die Quelle
/// führt der Link nicht auf eine Web-Adresse, sondern zurück in die App
/// (`com.factguide.app://passwort-neu`, D5); `supabase_flutter` legt den
/// Code-Verifier dafür auf diesem Gerät ab (PKCE).
///
/// Ließ sich ein Link nicht einlösen, öffnet der Router diese Seite, und die
/// Meldung aus `passwordResetLinkFailureProvider` steht in der Fehlerbox. Sie
/// verschwindet, sobald der Nutzer handelt: neue Mail, Anmelden oder Zurück.
///
/// Hat die Sitzung von außen geendet, öffnet der Router diese Seite ebenso, und
/// ein Kasten sagt, dass man sich neu anmelden muss (P121, E-690). Er bleibt,
/// bis das geschehen ist oder jemand die Seite verlässt.
///
/// ## "Angemeldet bleiben" gibt es hier nicht
///
/// Die Quelle zeigt zwischen Passwortfeld und Knopf ein Kästchen
/// (`screen-auth.jsx:523-525`). Hier steht keins, und das ist entschieden
/// (E-33), nicht vergessen. Wer es wiederherstellen will, liest zuerst die
/// fünf Gründe:
///
/// 1. **Das SDK entscheidet die Frage, bevor dieser Bildschirm existiert.**
///    `persistSession` ist eine Option von `FlutterAuthClientOptions`
///    (`supabase_flutter 2.17.2`,
///    `flutter_go_true_client_options.dart:28`, Vorgabe `true` in Zeile 37)
///    und wird `Supabase.initialize` als `authOptions` übergeben
///    (`supabase.dart:92`). Erst dort fällt die Wahl zwischen
///    `SharedPreferencesLocalStorage` und `EmptyLocalStorage`
///    (`supabase.dart:128-136`). Im Neubau passiert das beim App-Start:
///    `lib/app/bootstrap.dart:55` ruft `initializeSupabase`
///    (`lib/services/supabase/supabase_initializer.dart:19`), also lange bevor
///    es eine Anmeldeseite gibt. Ein Kästchen hier kann daran nichts mehr
///    drehen; `persistSession` bleibt bewusst auf der Vorgabe.
/// 2. **Wirksam machen hieße, absichtlich das schlechtere Verhalten zu
///    bauen:** entweder die Sitzungsspeicherung selbst nachbauen oder beim
///    Schließen der App abmelden.
/// 3. **Es ist ein Web-Muster.** Das Kästchen existiert, weil Rechner geteilt
///    werden. Ein Telefon ist ein persönliches Gerät, und beide Plattformen
///    halten den Nutzer von sich aus angemeldet.
/// 4. **Für diese App wäre es feindselig.** Münzen, Punkte, Trophäen und
///    gesammelte Fakten hängen am Konto, benutzt wird sie draußen und oft im
///    Mobilfunknetz.
/// 5. **Der Fall ist schon besser gelöst.** "Ich will auf diesem Gerät nicht
///    angemeldet sein" deckt der Gastmodus des Startbildschirms ab, und ein
///    echtes Abmelden gibt es im Profil.
///
/// Verloren geht dabei kein Verhalten: die Quelle setzt `stayIn`
/// (`screen-auth.jsx:431`) und liest es nirgends wieder.
///
/// **Der Sprachschlüssel `login.stayIn` bleibt in den erzeugten Tabellen
/// stehen.** Er kommt aus der PWA, `tool/generate_i18n.dart` übernimmt jeden
/// Schlüssel von dort, und `--check` würde anschlagen, wenn er fehlte. Er ist
/// also kein vergessener Schlüssel, sondern einer, den wir nicht mehr
/// benutzen.
///
/// **Der Abstand darunter ist keine gewählte Zahl.** Die PWA hat das Kästchen
/// seit Oktober auch nicht mehr. Zwischen Passwortfeld und Knopf stehen dort der
/// `marginBottom: 12` des Feldes ([AuthField.bottomSpacing]) und der
/// `marginTop: 10` des Knopfs ([buttonTopSpacing]).
///
/// ## `joinDate` wird nicht gesetzt
///
/// Die Quelle schreibt bei **jeder** Anmeldung `new Date()` als Beitrittsdatum
/// (`screen-auth.jsx:469`). Das ist ein Defekt: das Beitrittsdatum wandert damit
/// bei jeder Anmeldung nach vorn. Nicht übernommen; einen lokalen
/// Nutzerspeicher gibt es im Neubau ohnehin nicht.
///
/// ## Ladezustand
///
/// Gesperrt wird **nur** der Primärknopf, samt Wechsel der Beschriftung auf
/// `onboarding.loading`. Kein Spinner, kein gesperrter Bildschirm: Zurück-Pfeil
/// und der Wechsel zur Registrierung bleiben bedienbar, genau wie in der Quelle.
/// Was dabei passieren kann und wofür es einen Test gibt: der Nutzer verlässt
/// den Bildschirm, während `signIn` noch läuft. Die Absicherung steckt in
/// [LoginNotifier] (`ref.mounted`) und in den `mounted`-Prüfungen unten.
class LoginPage extends ConsumerStatefulWidget {
  /// Erzeugt die Anmeldung.
  const LoginPage({
    required this.onBackToStart,
    required this.onDone,
    required this.onOpenSignup,
    super.key,
    this.returnToOrigin = false,
  });

  /// Zurück auf den Startbildschirm, wenn es nichts zu schließen gibt.
  ///
  /// Diese und die beiden folgenden Rückrufe kommen aus `LoginRoute` in
  /// `lib/app/routing/`: die Routen gehören der App, und kein Feature
  /// importiert `lib/app/` (P18).
  final VoidCallback onBackToStart;

  /// Nach erfolgreicher Anmeldung auf die Karte.
  final VoidCallback onDone;

  /// Wechsel zur Registrierung, die diese Seite im Stapel ersetzt.
  final VoidCallback onOpenSignup;

  /// Ob es nach Erfolg dorthin zurückgeht, woher der Nutzer kam, statt auf
  /// die Karte (P40, `authReturnRoute` in `app.jsx:983` und `:1001`).
  ///
  /// Vorgabe `false`: vom Startbildschirm geht es auf die Karte, wie in der
  /// Quelle, wenn `authReturnRoute` leer ist.
  final bool returnToOrigin;

  /// `paddingTop: 52` des Scroll-Containers.
  static const double topInset = 52;

  /// `padding: '32px 24px 22px'` des Hero-Blocks.
  static const EdgeInsets heroPadding = EdgeInsets.only(
    top: 32,
    left: 24,
    right: 24,
    bottom: 22,
  );

  /// `padding: '0 22px'` des Formularblocks.
  static const double formHorizontalPadding = 22;

  /// `marginTop: 10` am Primärknopf, zusätzlich zum Abstand des Feldes.
  static const double buttonTopSpacing = 10;

  /// `marginTop: 22` über „Noch kein Konto?“ (P123: direkt unter dem Knopf,
  /// vorher am unteren Rand).
  static const double switchTopSpacing = 22;

  /// Abstand unter der letzten Zeile, damit sie auf kurzen Bildschirmen nicht
  /// am Rand klebt.
  static const double bottomInset = 28;

  /// Deckkraft des Primärknopfes während der Anmeldung, `opacity: loading ? 0.6
  /// : 1`.
  static const double submittingOpacity = 0.6;

  /// Platzhalter des Passwortfeldes, in der Quelle hartcodiert
  /// (`screen-auth.jsx:509`). Es gibt dafür keinen i18n-Schlüssel.
  static const String passwordPlaceholder = '••••••••';

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  /// Beginnt mit dem, was schon einmal getippt wurde ([AuthEmailDraft]).
  late final TextEditingController _email =
      TextEditingController(text: ref.read(authEmailDraftProvider))
        ..addListener(
          () => ref.read(authEmailDraftProvider.notifier).typed(_email.text),
        );
  final TextEditingController _password = TextEditingController();

  /// Die Meldung über dem Formular, für [revealAuthMessage].
  final GlobalKey _message = GlobalKey();

  bool _passwordVisible = false;

  /// Die Adresse des letzten Versuchs, für „Mail noch einmal senden“.
  String _attempted = '';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Der Zurück-Weg, `onNav('onboarding')` in der Quelle.
  ///
  /// Der Startbildschirm öffnet die Anmeldung mit `push`, es gibt also etwas zu
  /// schließen. Über einen Deep Link auf `/login` gibt es das nicht, und
  /// `context.pop()` würde werfen; dann führt der Pfeil dorthin, wo die Quelle
  /// ihn hinführt.
  void _close() {
    _dismissLinkFailure();
    ref.read(endedSessionProvider.notifier).dismiss();
    if (context.canPop()) {
      context.pop();
      return;
    }
    widget.onBackToStart();
  }

  /// `unawaited` und nicht `reportDetached`: dieses `Future` trägt keinen
  /// Schreibvorgang. Es kann auch nicht scheitern, weil [LoginNotifier.signIn]
  /// jeden Fehlschlag in seinen Zustand legt statt zu werfen.
  void _submit() {
    _dismissLinkFailure();
    // Die Quelle leert beim Anmelden die Meldung zur Mail (`setResetMsg('')`).
    if (!ref.read(passwordResetRequestProvider).isLoading) {
      ref.invalidate(passwordResetRequestProvider);
    }
    if (!ref.read(confirmationMailProvider).isLoading) {
      ref.invalidate(confirmationMailProvider);
    }
    unawaited(_signIn());
  }

  /// „Vergessen?“, P74. `unawaited` aus demselben Grund wie bei [_submit]:
  /// [PasswordResetRequestNotifier.request] legt jeden Fehlschlag in seinen
  /// Zustand.
  void _forgot() {
    _dismissLinkFailure();
    // Die Quelle leert die Fehlerbox der Anmeldung (`setError('')`). Nicht
    // während einer laufenden Anmeldung: die verlöre sonst ihren Notifier.
    if (!ref.read(loginProvider).isLoading) {
      ref.invalidate(loginProvider);
    }
    unawaited(_requestReset());
  }

  Future<void> _requestReset() async {
    await ref
        .read(passwordResetRequestProvider.notifier)
        .request(email: _email.text);
    if (mounted) {
      revealAuthMessage(_message);
    }
  }

  /// Die Meldung zu einem gescheiterten Link ist mit der ersten Handlung
  /// verbraucht.
  void _dismissLinkFailure() =>
      ref.read(passwordResetLinkFailureProvider.notifier).dismiss();

  Future<void> _signIn() async {
    if (!ref.read(loginProvider).isLoading) {
      _attempted = _email.text;
    }
    final succeeded = await ref
        .read(loginProvider.notifier)
        .signIn(email: _email.text, password: _password.text);
    if (!mounted) {
      return;
    }
    if (!succeeded) {
      revealAuthMessage(_message);
      return;
    }
    // Die Erstlauf-Merkung erst **nach** erfolgreicher Anmeldung, anders als in
    // der PWA, die sie in jeder Navigation setzt (`app.jsx:476-477`) und das in
    // `app.jsx:525-527` selbst nachbessern muss.
    //
    // `reportDetached` statt `unawaited`: hier hängt ein Schreibvorgang dran,
    // und ein stilles Scheitern hieße, dass der Startbildschirm nach dem
    // Neustart wieder erscheint, ohne Spur davon.
    reportDetached(
      ref.read(firstLaunchProvider.notifier).markLaunched(),
      origin: 'identity.first_launch.mark',
    );
    if (!mounted) {
      return;
    }
    if (widget.returnToOrigin && context.canPop()) {
      await returnToOrigin(context);
      return;
    }
    // Navigation gehört in die Seite, nicht in den Notifier (Regel 12). `go`
    // und nicht `pop`: nach der Anmeldung soll der Startbildschirm nicht mehr
    // im Stapel liegen.
    widget.onDone();
  }

  void _togglePasswordVisibility() =>
      setState(() => _passwordVisible = !_passwordVisible);

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final submission = ref.watch(loginProvider);

    return AuthPageFrame(
      topInset: LoginPage.topInset,
      bottomInset: LoginPage.bottomInset,
      children: <Widget>[
        AuthHeader(onBack: _close, backLabel: strings.text('auth.back')),
        AuthHero(
          kicker: strings.text('login.welcomeBack'),
          title: strings.text('login.heroTitle'),
          body: strings.text('login.heroBody'),
          titleFontSize: 32,
          padding: LoginPage.heroPadding,
        ),
        _form(strings, submission),
      ],
    );
  }

  /// `screen-auth.jsx:495-546`. Reihenfolge wie dort, abzüglich des
  /// Kästchens: Fehlerbox, E-Mail, Passwort, Primärknopf, Wechsel zur
  /// Registrierung. Warum das Kästchen fehlt, steht oben.
  Widget _form(AppStrings strings, AsyncValue<void> submission) {
    final submitting = submission.isLoading;
    final AsyncValue<String?> reset = ref.watch(passwordResetRequestProvider);
    // Eine Fehlerbox, wie in der Quelle (`AuthError msg={error}`): der Fehler
    // der letzten Handlung, sonst die Meldung zum gescheiterten Link (P74).
    final Object? error =
        submission.error ??
        reset.error ??
        ref.watch(passwordResetLinkFailureProvider);
    final bool isEnded = ref.watch(endedSessionProvider) != null;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: LoginPage.formHorizontalPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (error != null)
            Column(
              key: _message,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AuthErrorBox(
                  message: strings.text(
                    authFailureTextKey(error),
                    params: authFailureTextParams(error),
                  ),
                ),
                // P117, J112.
                if (error is AuthEmailNotConfirmed)
                  ConfirmationMailResend(address: _attempted),
              ],
            )
          else if (isEnded && reset.value == null)
            Semantics(
              liveRegion: true,
              child: AuthErrorBox(message: strings.text('login.sessionEnded')),
            ),
          // `screen-auth.jsx:611-617`, derselbe grüne Kasten wie der Hinweis
          // zur Bestätigungsmail der Registrierung.
          if (reset case AsyncData<String?>(value: final String address))
            AuthNoticeBox(
              key: error == null ? _message : null,
              message: strings.text(
                'login.resetSent',
                params: <String, String>{'email': address},
              ),
            ),
          AuthField(
            label: strings.text('onboarding.email'),
            placeholder: strings.text('onboarding.emailPlaceholder'),
            controller: _email,
            icon: '✉',
            keyboardType: TextInputType.emailAddress,
            // Die Zeile mit „Vergessen?“ bringt ihren Abstand selbst mit.
            spacingBelow: 0,
            autofillHints: const <String>[AutofillHints.email],
          ),
          AuthField(
            label: strings.text('onboarding.password'),
            placeholder: LoginPage.passwordPlaceholder,
            controller: _password,
            icon: '🔒',
            obscureText: !_passwordVisible,
            autofillHints: const <String>[AutofillHints.password],
            trailing: _passwordVisibilityToggle(strings),
            // `screen-auth.jsx:624-625`: während des Sendens reiner Text.
            labelAction: reset.isLoading
                ? AuthLabelAction(text: strings.text('login.sending'))
                : AuthLabelAction(
                    text: strings.text('login.forgot'),
                    onPressed: _forgot,
                  ),
          ),
          const SizedBox(height: LoginPage.buttonTopSpacing),
          Opacity(
            opacity: submitting ? LoginPage.submittingOpacity : 1,
            child: PrimaryButton(
              label: strings.text(
                submitting ? 'onboarding.loading' : 'onboarding.loginBtn',
              ),
              onPressed: submitting ? null : _submit,
              // `padding: '15px', fontSize: 17` überschreiben die Maße von
              // `.btn`.
              padding: const EdgeInsets.all(15),
              fontSize: 17,
            ),
          ),
          AuthOAuthSection(strings: strings),
          const SizedBox(height: LoginPage.switchTopSpacing),
          AuthSwitchLine(
            question: strings.text('login.noAccount'),
            action: strings.text('auth.createAccount'),
            onPressed: _openSignup,
          ),
        ],
      ),
    );
  }

  /// Der Sichtbarkeitsschalter im Passwortfeld, `screen-auth.jsx:516-518`.
  Widget _passwordVisibilityToggle(AppStrings strings) {
    return SplashPressable(
      onPressed: _togglePasswordVisibility,
      child: AuthField.trailingTapArea(
        WholeWordText(
          strings
              .text(_passwordVisible ? 'login.pwHide' : 'login.pwShow')
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: context.factColors.ink2,
            letterSpacing: 0.15,
          ),
        ),
      ),
    );
  }

  /// Wechsel zur Registrierung.
  ///
  /// `pushReplacement` wäre der naheliegende Weg und der falsche: die Quelle
  /// ruft `onNav('signup')`, und der Zurück-Pfeil der Registrierung führt dort
  /// wieder auf den Startbildschirm (`screen-auth.jsx:816`), nicht auf die
  /// Anmeldung. `pushReplacement` ersetzt die Anmeldung im Stapel, der
  /// Startbildschirm bleibt darunter liegen, und der Pfeil landet genau dort.
  ///
  /// Den Aufruf selbst führt `LoginRoute` in `lib/app/routing/` aus (P18),
  /// über [LoginPage.onOpenSignup].
  void _openSignup() => widget.onOpenSignup();
}
