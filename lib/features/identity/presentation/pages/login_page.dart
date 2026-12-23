import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/navigation/return_to_origin.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/login_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_divider.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_oauth_row.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_top_glow.dart';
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
/// **Der Abstand darunter ist keine gewählte Zahl.** Am Kästchen hing
/// `margin: '6px 0 22px'`. Fällt es weg, steht zwischen Passwortfeld und Knopf
/// das, was in der Quelle dann ebenfalls dort stünde: der `marginBottom: 12`
/// des Feldes selbst (`screen-auth.jsx:82`), hier [AuthField.bottomSpacing].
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

  /// `bottom: 28` der Fußzeile.
  static const double footerBottomInset = 28;

  /// `padding: '0 24px'` der Fußzeile.
  static const double footerHorizontalPadding = 24;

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
  final TextEditingController _email = TextEditingController();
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
    final colors = context.factColors;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        // Wie beim Startbildschirm um den **ganzen** Stapel: das Inset ist in
        // der Quelle ein `padding` des `body` (`index.html:101-107`) und
        // verschiebt damit auch den Lichtkegel.
        child: Stack(
          children: <Widget>[
            const Positioned(top: 0, left: 0, right: 0, child: AuthTopGlow()),
            Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: LoginPage.topInset),
                        AuthHeader(
                          onBack: _close,
                          backLabel: strings.text('auth.back'),
                        ),
                        _hero(strings, colors),
                        _form(strings, submission),
                      ],
                    ),
                  ),
                ),
                _footer(strings, colors),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// `screen-auth.jsx:487-493`.
  Widget _hero(AppStrings strings, FactColors colors) {
    return Padding(
      padding: LoginPage.heroPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.text('login.welcomeBack').toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: colors.redText,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.text('login.heroTitle'),
            style: FactTypography.displayTitle.copyWith(
              fontSize: 32,
              color: colors.ink,
              height: 1.05,
              letterSpacing: FactTypography.displayTracking(32),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            strings.text('login.heroBody'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              color: colors.ink2,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  /// `screen-auth.jsx:495-546`. Reihenfolge wie dort, abzüglich des
  /// Kästchens: Fehlerbox, E-Mail, Passwort, Primärknopf, Trenner,
  /// Fremdanmeldungen. Warum das Kästchen fehlt, steht oben.
  Widget _form(AppStrings strings, AsyncValue<void> submission) {
    final submitting = submission.isLoading;
    final AsyncValue<String?> reset = ref.watch(passwordResetRequestProvider);
    // Eine Fehlerbox, wie in der Quelle (`AuthError msg={error}`): der Fehler
    // der letzten Handlung, sonst die Meldung zum gescheiterten Link (P74).
    final Object? error =
        submission.error ??
        reset.error ??
        ref.watch(passwordResetLinkFailureProvider);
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
          AuthDivider(label: strings.text('auth.divider.or')),
          AuthOAuthRow(
            appleLabel: strings.text('auth.appleSoon'),
            googleLabel: strings.text('auth.googleSoon'),
            comingSoonHint: strings.text('auth.comingSoon'),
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
        Text(
          strings
              .text(_passwordVisible ? 'login.pwHide' : 'login.pwShow')
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 10,
            color: context.factColors.ink3Text,
            letterSpacing: 0.15,
          ),
        ),
      ),
    );
  }

  /// `screen-auth.jsx:548-555`.
  ///
  /// ## Zwei bewusste Abweichungen
  ///
  /// 1. Die Quelle setzt die Fußzeile `position: absolute; bottom: 28` **über**
  ///    den Inhalt. Hier sitzt sie unter dem Scrollbereich, mit demselben
  ///    Abstand von 28 zum unteren Rand. Auf der Bildschirmhöhe der Quelle
  ///    (844) ist das dasselbe Bild; auf einem kurzen Bildschirm überdeckt die
  ///    Fußzeile in der Quelle das Formular, hier nicht.
  /// 2. Zwischen Text und Link steht in der Quelle ein Leerzeichen
  ///    (`{' '}`), hier eine Lücke von 4 Pixeln, und beide Teile können
  ///    umbrechen statt als ein Absatz zu fließen. Der Grund ist die
  ///    Antippbarkeit: ein `TextSpan` mit Erkenner wäre nur so groß wie die
  ///    Glyphen und bräuchte eine eigene Lebensdauer-Verwaltung.
  ///
  /// `textUnderlineOffset: 3` hat in Flutter keine Entsprechung und fehlt
  /// deshalb. Die Unterstreichungsfarbe `rgba(232,56,13,0.4)` gibt es.
  ///
  /// Der Link „Konto erstellen“ war nur so hoch wie seine Zeile, 18 Pixel
  /// (P20, E-155). Er trägt jetzt oben und unten [_linkTapInset] als
  /// durchsichtige Tippfläche; der untere Rand wird um genau so viel kleiner,
  /// damit die Schrift dort steht, wo sie stand.
  Widget _footer(AppStrings strings, FactColors colors) {
    return Padding(
      padding: const EdgeInsets.only(
        left: LoginPage.footerHorizontalPadding,
        right: LoginPage.footerHorizontalPadding,
        bottom: LoginPage.footerBottomInset - _linkTapInset,
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: <Widget>[
          Text(
            strings.text('login.noAccount'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              color: colors.ink2,
            ),
          ),
          SplashPressable(
            onPressed: _openSignup,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _linkTapInset),
              child: Text(
                strings.text('auth.createAccount'),
                style: FactTypography.heading.copyWith(
                  fontSize: 13,
                  color: colors.redText,
                  decoration: TextDecoration.underline,
                  decorationColor: const Color.fromRGBO(232, 56, 13, 0.4),
                ),
              ),
            ),
          ),
        ],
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

  /// Unsichtbarer Rand über und unter dem Link der Fußzeile: 18 Pixel Zeile
  /// plus zweimal 15 ergeben die 48 Pixel aus [AuthField.minTapSize].
  static const double _linkTapInset = 15;
}
