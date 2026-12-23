import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/navigation/return_to_origin.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_suggestion.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_checkbox.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_divider.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_oauth_row.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_top_glow.dart';
import 'package:fact_app/features/identity/presentation/widgets/city_picker.dart';
import 'package:fact_app/features/identity/presentation/widgets/confirmation_mail_resend.dart';
import 'package:fact_app/features/identity/presentation/widgets/password_strength_meter.dart';
import 'package:fact_app/features/identity/presentation/widgets/reveal_auth_message.dart';
import 'package:fact_app/features/identity/presentation/widgets/signup_progress_bar.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_field.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Registrierung, `02_Frontend/app/screen-auth.jsx:569-814`
/// (`SignupScreen`).
///
/// Benutzt die geteilten Bausteine der Anmeldung (`AuthHeader`, `AuthField`,
/// `AuthCheckbox`, `AuthDivider`, `AuthOAuthRow`, `AuthErrorBox`,
/// `AuthTopGlow`, `PrimaryButton`) und ergänzt vier eigene: `SignupProgressBar`,
/// `UsernameField`, `PasswordStrengthMeter` und `CityPicker`. Jeder davon ist
/// dort begründet, wo er steht.
///
/// ## Kein `<form>`, also kein Absenden mit der Eingabetaste
///
/// Wie bei der Anmeldung: die Quelle hat kein Formularelement, die Felder sind
/// einzelne `<input>`. Eine Eingabetaste löst dort nichts aus, und hier deshalb
/// auch nicht.
///
/// ## Der Ladezustand sperrt nur den Knopf
///
/// Samt Wechsel der Beschriftung auf `onboarding.loading` und Deckkraft 0.6.
/// Zurück-Pfeil, Felder und der Wechsel zur Anmeldung bleiben bedienbar, genau
/// wie in der Quelle.
///
/// ## Was die Quelle hier tut und dieser Nachbau nicht
///
/// `Storage.setUser({ name, username, hometown, joinDate })` und
/// `onProfileSave(...)`. Beides ist ein **lokaler** Nutzerspeicher, den es im
/// Neubau nicht gibt: das Profil liest aus `profiles`.
/// Das Beitrittsdatum schreibt die Quelle zusätzlich bei jeder Anmeldung neu
/// (`screen-auth.jsx:469`), es wandert also mit; auch das ist nicht übernommen,
/// siehe die Begründung in `LoginPage`.
class SignupPage extends ConsumerStatefulWidget {
  /// Erzeugt die Registrierung.
  const SignupPage({
    required this.onBackToStart,
    required this.onDone,
    required this.onOpenLogin,
    super.key,
    this.returnToOrigin = false,
  });

  /// Zurück auf den Startbildschirm, wenn es nichts zu schließen gibt.
  ///
  /// Diese und die beiden folgenden Rückrufe kommen aus `SignupRoute` in
  /// `lib/app/routing/`, aus demselben Grund wie bei `LoginPage` (P18).
  final VoidCallback onBackToStart;

  /// Nach erfolgreicher Registrierung auf die Karte.
  final VoidCallback onDone;

  /// Wechsel zur Anmeldung, die diese Seite im Stapel ersetzt.
  final VoidCallback onOpenLogin;

  /// Ob es nach Erfolg dorthin zurückgeht, woher der Nutzer kam, statt auf
  /// die Karte (P40), siehe `LoginPage.returnToOrigin`.
  final bool returnToOrigin;

  /// `paddingTop: 52` des Scroll-Containers.
  static const double topInset = 52;

  /// `paddingBottom: 28` des Scroll-Containers.
  static const double bottomInset = 28;

  /// `padding: '28px 24px 20px'` des Hero-Blocks.
  static const EdgeInsets heroPadding = EdgeInsets.only(
    top: 28,
    left: 24,
    right: 24,
    bottom: 20,
  );

  /// `padding: '0 22px'` des Formularblocks.
  static const double formHorizontalPadding = 22;

  /// `marginBottom: 18` unter der Einwilligung.
  static const double termsBottomSpacing = 18;

  /// Abstand zwischen der Einwilligung und dem Kästchen für das Alter (P90).
  /// Die Quelle hat nur ein Kästchen; 12 setzt die beiden als Paar ab, ohne
  /// dass sie wie ein Absatz wirken.
  static const double ageCheckboxTopSpacing = 12;

  /// Das Kästchen der Datenschutz-Zustimmung (P72), für Tests.
  static const Key privacyConsentKey = ValueKey<String>('signupPrivacyConsent');

  /// Das Kästchen „mindestens 16“ (P90), für Tests.
  static const Key ageConfirmationKey = ValueKey<String>(
    'signupAgeConfirmation',
  );

  /// `marginBottom: 26` unter den Fremdanmeldungen.
  static const double oauthBottomSpacing = 26;

  /// `marginBottom: 14` unter der Fußzeile.
  static const double footerBottomSpacing = 14;

  /// `fontSize: 30` des Hero-Titels. **Nicht** die 32 der Anmeldung.
  static const double heroTitleFontSize = 30;

  /// Deckkraft des Primärknopfes während der Registrierung.
  static const double submittingOpacity = 0.6;

  @override
  ConsumerState<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends ConsumerState<SignupPage> {
  /// Marke für die Stelle der Datenschutzerklärung in `signup.consent`. Ein
  /// Zeichen aus dem privaten Bereich, das in keinem Text vorkommt.
  static const String _privacyMark = '\u{E000}';

  final TextEditingController _username = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _citySearch = TextEditingController();

  /// Die Meldung über dem Formular, für [revealAuthMessage].
  final GlobalKey _message = GlobalKey();

  /// Die abgeschickte Adresse, siehe [ConfirmationMailResend.address].
  String _submitted = '';

  /// Der Tipp auf „Datenschutzerklärung“ in der Einwilligung (P72). Ein
  /// Erkenner im Span braucht einen Besitzer, der ihn freigibt; das ist dieser
  /// Zustand.
  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = () => unawaited(_openPrivacy());

  /// `React.useState('')` (`screen-auth.jsx:680`): nichts ist vorausgewählt.
  CityId? _homeCityId;

  /// `React.useState(false)`: die Einwilligung ist beim Öffnen **nicht** gesetzt.
  bool _termsAccepted = false;

  /// Das Mindestalter (P90, J69), beim Öffnen ebenfalls **nicht** gesetzt:
  /// eine vorausgefüllte Bestätigung bestätigt nichts.
  bool _ageConfirmed = false;
  bool _passwordVisible = false;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _citySearch.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  /// Der Zurück-Weg, `onNav('onboarding')` in der Quelle.
  ///
  /// Dieselbe Begründung wie in `LoginPage`: über `push` erreicht gibt es etwas
  /// zu schließen, über einen Deep Link auf `/signup` nicht, und dann führt der
  /// Pfeil dorthin, wohin die Quelle ihn führt.
  void _close() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    widget.onBackToStart();
  }

  /// Wechsel zur Anmeldung, `onNav('login')`.
  ///
  /// `pushReplacement` aus demselben Grund wie umgekehrt in `LoginPage`: der
  /// Zurück-Pfeil der Anmeldung soll auf den Startbildschirm führen, nicht auf
  /// die Registrierung. Den Aufruf führt `SignupRoute` in `lib/app/routing/`
  /// aus (P18), über [SignupPage.onOpenLogin].
  void _openLogin() => widget.onOpenLogin();

  /// Die freigeschalteten Städte, leer solange sie laden oder fehlen.
  List<City> get _cities => ref.read(citiesProvider).value ?? const <City>[];

  /// Die gewählte Stadt, solange sie in der Liste steht. Nur sie geht mit:
  /// was der Nutzer nicht sieht, hat er nicht gewählt.
  City? _selectedIn(List<City> cities) =>
      cities.where((City city) => city.id == _homeCityId).firstOrNull;

  /// `unawaited` und nicht `reportDetached`: dieses `Future` trägt keinen
  /// Schreibvorgang und kann nicht scheitern, weil [SignupNotifier.submit]
  /// jeden Fehlschlag in seinen Zustand legt statt zu werfen.
  void _submit() => unawaited(_signUp());

  Future<void> _signUp() async {
    if (!ref.read(signupProvider).isLoading) {
      _submitted = _email.text;
      if (!ref.read(confirmationMailProvider).isLoading) {
        ref.invalidate(confirmationMailProvider);
      }
    }
    final signedIn = await ref
        .read(signupProvider.notifier)
        .submit(
          email: _email.text,
          password: _password.text,
          username: _username.text,
          usernameStatus: ref.read(usernameCheckProvider),
          termsAccepted: _termsAccepted,
          ageConfirmed: _ageConfirmed,
          homeCity: _selectedIn(_cities)?.id,
        );
    if (!mounted) {
      return;
    }
    if (!signedIn) {
      // `false` heißt: Eingabefehler, Serverfehler oder der Bestätigungsfall.
      // Alle drei bleiben auf dem Formular, den Text liefert der Zustand.
      revealAuthMessage(_message);
      return;
    }
    // Die Erstlauf-Merkung erst **nach** erfolgreicher Registrierung, wie bei
    // der Anmeldung. `reportDetached` statt `unawaited`, weil hier ein
    // Schreibvorgang dranhängt.
    reportDetached(
      ref.read(firstLaunchProvider.notifier).markLaunched(),
      origin: 'identity.first_launch.mark',
    );
    if (!mounted) {
      return;
    }
    // Navigation gehört in die Seite, nicht in den Notifier (Regel 12).
    if (widget.returnToOrigin && context.canPop()) {
      await returnToOrigin(context);
      return;
    }
    widget.onDone();
  }

  void _toggleTerms() => setState(() => _termsAccepted = !_termsAccepted);

  void _toggleAge() => setState(() => _ageConfirmed = !_ageConfirmed);

  void _togglePasswordVisibility() =>
      setState(() => _passwordVisible = !_passwordVisible);

  void _onUsernameChanged(String value) =>
      ref.read(usernameCheckProvider.notifier).onChanged(value);

  /// Ein Tap auf eine Stadt. Ein zweiter nimmt sie zurück, das Feld ist
  /// freiwillig.
  ///
  /// Nebenwirkung der Quelle: ist das Username-Feld **leer**, erzeugt die
  /// Stadtwahl einen Vorschlag und prüft ihn sofort. Bei gefülltem Feld passiert
  /// nichts davon, ein vom Nutzer getippter Name wird also nie überschrieben.
  void _onCityTapped(City city) {
    final bool remove = city.id == _homeCityId;
    setState(() => _homeCityId = remove ? null : city.id);
    if (remove || _username.text.isNotEmpty) {
      return;
    }
    final suggestion = suggestUsername(
      // Der Slug und nicht der Name: `fuchs_ü` wäre kein gültiger Name.
      city.slug,
      randomIndex: ref.read(randomIndexProvider),
    );
    _username.text = suggestion;
    // Die Quelle ruft `handleUsernameChange(sug)` ausdrücklich mit auf: ein
    // programmatisch gesetzter Wert löst kein `onChange` aus.
    _onUsernameChanged(suggestion);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final submission = ref.watch(signupProvider);
    final colors = context.factColors;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        // Wie bei Startbildschirm und Anmeldung um den **ganzen** Stapel: das
        // Inset ist in der Quelle ein `padding` des `body`
        // (`index.html:101-107`) und verschiebt damit auch den Lichtkegel.
        child: Stack(
          children: <Widget>[
            // Der Lichtkegel liegt **außerhalb** des Scrollbereichs und bleibt
            // beim Scrollen stehen. In der Quelle liegt er als erstes Kind
            // *innerhalb* des Scrollers und wandert mit nach oben. Übernommen
            // von der Anmeldung, damit Anmeldung und Registrierung denselben Kopf
            // haben; sichtbar wird der Unterschied nur, wenn man weit scrollt.
            const Positioned(top: 0, left: 0, right: 0, child: AuthTopGlow()),
            // Die Fußzeile ist hier, anders als bei der Anmeldung, **im Fluss**:
            // die Quelle setzt sie nicht `absolute`. Sie scrollt also mit.
            SingleChildScrollView(
              padding: const EdgeInsets.only(
                top: SignupPage.topInset,
                bottom: SignupPage.bottomInset,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Anders als die Anmeldung **mit** Titel
                  // (`screen-auth.jsx:764`).
                  AuthHeader(
                    onBack: _close,
                    backLabel: strings.text('auth.back'),
                    title: strings.text('signup.stepTitle'),
                  ),
                  const SignupProgressBar(),
                  _hero(strings, colors),
                  _form(strings, colors, submission),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// `screen-auth.jsx:775-782`.
  ///
  /// Der Titel steht in der Quelle in einem `dangerouslySetInnerHTML`. Geprüft:
  /// `signup.heroTitle` enthält in **beiden** Sprachen kein Markup ("Leg los.",
  /// "Get started."), ein einfacher Text ist also nicht nur einfacher, sondern
  /// gleichwertig.
  Widget _hero(AppStrings strings, FactColors colors) {
    return Padding(
      padding: SignupPage.heroPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strings.text('signup.kicker').toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: colors.redText,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.text('signup.heroTitle'),
            style: FactTypography.displayTitle.copyWith(
              fontSize: SignupPage.heroTitleFontSize,
              color: colors.ink,
              height: 1.05,
              letterSpacing: FactTypography.displayTracking(
                SignupPage.heroTitleFontSize,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            strings.text('signup.heroBody'),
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

  /// `screen-auth.jsx:784-812`. Reihenfolge wie dort.
  Widget _form(
    AppStrings strings,
    FactColors colors,
    AsyncValue<SignupStatus> submission,
  ) {
    final submitting = submission.isLoading;
    final List<City> cities = ref.watch(citiesProvider).value ?? const <City>[];
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SignupPage.formHorizontalPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (submission.error case final Object error)
            AuthErrorBox(
              key: _message,
              message: strings.text(
                authFailureTextKey(error),
                params: authFailureTextParams(error),
              ),
            ),
          if (submission case AsyncData<SignupStatus>(
            value: SignupStatus.emailConfirmationPending,
          ))
            Column(
              key: _message,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AuthNoticeBox(message: strings.text('signup.confirmEmailHint')),
                // P117, J112.
                ConfirmationMailResend(address: _submitted),
              ],
            ),
          UsernameField(
            controller: _username,
            status: ref.watch(usernameCheckProvider),
            onChanged: _onUsernameChanged,
            label: strings.text('username.label'),
            placeholder: strings.text('username.placeholder'),
            hint: strings.text('username.hintOnce'),
            checkingBadge: strings.text('username.checking'),
            takenBadge: strings.text('username.taken'),
            notAllowedBadge: strings.text('username.notAllowed'),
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
            // Anders als die Anmeldung: der Platzhalter ist hier ein Text
            // ("Mind. 6 Zeichen") und nicht eine Reihe von Punkten.
            placeholder: strings.text('onboarding.passwordHint'),
            controller: _password,
            icon: '🔒',
            obscureText: !_passwordVisible,
            // `autoComplete="new-password"`: der Passwortspeicher soll ein neues
            // Passwort vorschlagen, nicht das gespeicherte einsetzen.
            autofillHints: const <String>[AutofillHints.newPassword],
            trailing: _passwordVisibilityToggle(strings, colors),
          ),
          // `{password.length > 0 && <AuthPwStrength .../>}`: bei leerem Feld
          // gibt es die Anzeige nicht.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _password,
            builder: (context, value, _) {
              if (value.text.isEmpty) {
                return const SizedBox.shrink();
              }
              final int score = passwordStrengthScore(value.text);
              return PasswordStrengthMeter(
                score: score,
                label: strings.text(PasswordStrengthMeter.labelKey(score)),
              );
            },
          ),
          // Ohne Städte gibt es nichts zu wählen, und die Registrierung geht
          // ohne Heimatort durch (P12b).
          if (cities.isNotEmpty)
            CityPicker(
              cities: cities,
              selected: _selectedIn(cities),
              languageCode: strings.language.code,
              searchController: _citySearch,
              onTapped: _onCityTapped,
              label: strings.text('signup.homeCity'),
              optionalSuffix: strings.text('signup.optional'),
              searchPlaceholder: strings.text('signup.citySearchPlaceholder'),
              noMatchLabel: strings.text('onboarding.noCityFound'),
            ),
          Padding(
            padding: const EdgeInsets.only(
              bottom: SignupPage.termsBottomSpacing,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _terms(strings, colors),
                const SizedBox(height: SignupPage.ageCheckboxTopSpacing),
                // P90: ein eigenes Kästchen und kein Zusatz im Satz der
                // Einwilligung. Die Datenschutz-Zustimmung bleibt, wie P72 sie
                // gebaut hat; wer nur eins von beiden setzt, bekommt eine
                // Meldung, die genau das fehlende nennt.
                AuthCheckbox(
                  key: SignupPage.ageConfirmationKey,
                  checked: _ageConfirmed,
                  label: strings.text('signup.ageConfirm'),
                  onChanged: _toggleAge,
                ),
              ],
            ),
          ),
          Opacity(
            opacity: submitting ? SignupPage.submittingOpacity : 1,
            child: PrimaryButton(
              label: strings.text(
                submitting ? 'onboarding.loading' : 'splash.createAccountCta',
              ),
              onPressed: submitting ? null : _submit,
              // `padding: '15px', fontSize: 17` überschreiben die Maße von
              // `.btn`.
              padding: const EdgeInsets.all(15),
              fontSize: 17,
            ),
          ),
          AuthDivider(label: strings.text('auth.divider.or')),
          Padding(
            padding: const EdgeInsets.only(
              bottom: SignupPage.oauthBottomSpacing - _linkTapInset,
            ),
            child: AuthOAuthRow(
              appleLabel: strings.text('auth.appleSoon'),
              googleLabel: strings.text('auth.googleSoon'),
              comingSoonHint: strings.text('auth.comingSoon'),
            ),
          ),
          _footer(strings, colors),
        ],
      ),
    );
  }

  /// Der Sichtbarkeitsschalter im Passwortfeld, `screen-auth.jsx:729-731`.
  Widget _passwordVisibilityToggle(AppStrings strings, FactColors colors) {
    return SplashPressable(
      onPressed: _togglePasswordVisibility,
      child: AuthField.trailingTapArea(
        Text(
          strings
              .text(_passwordVisible ? 'login.pwHide' : 'login.pwShow')
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 10,
            color: colors.ink3Text,
            letterSpacing: 0.15,
          ),
        ),
      ),
    );
  }

  /// Die Einwilligung, `screen-auth.jsx:878-886`.
  ///
  /// Ein Satz (`signup.consent`) mit der Datenschutzerklärung an der Stelle
  /// `{privacy}`, rot, fett und unterstrichen. Seit P72 ein Link, der die
  /// Seite im Browser öffnet (D6), wie `AuthPrivacyLink` der PWA
  /// (`screen-auth.jsx:191-199`). Ein Tipp daneben setzt weiter das Kästchen,
  /// ein Tipp auf den Link nicht; die Quelle sorgt dafür mit
  /// `stopPropagation`.
  Widget _terms(AppStrings strings, FactColors colors) {
    final privacy = strings.text('signup.agbPrivacy');
    // Der Platzhalter wird zu einer Marke, an der sich der Satz teilen lässt:
    // `AppStrings.text` verlangt einen Wert für jeden Platzhalter.
    final parts = strings
        .text(
          'signup.consent',
          params: const <String, String>{'privacy': _privacyMark},
        )
        .split(_privacyMark);
    final highlight = TextStyle(
      color: colors.redText,
      fontWeight: FontWeight.w700,
      // `textDecoration: 'underline'` aus `AuthPrivacyLink`, seit P72.
      decoration: TextDecoration.underline,
    );
    return AuthCheckbox(
      key: SignupPage.privacyConsentKey,
      checked: _termsAccepted,
      label: parts.join(privacy),
      labelSpans: <InlineSpan>[
        TextSpan(text: parts.first),
        TextSpan(text: privacy, style: highlight, recognizer: _privacyTap),
        TextSpan(text: parts.skip(1).join(privacy)),
      ],
      link: (label: privacy, onTap: () => unawaited(_openPrivacy())),
      onChanged: _toggleTerms,
    );
  }

  /// Öffnet die Datenschutzerklärung; geht sie nicht auf, nennt eine kurze
  /// Meldung die Adresse (P72).
  Future<void> _openPrivacy() async {
    // Vor der Lücke holen: danach ist der Zustand womöglich schon weg.
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final AppStrings strings = ref.read(appStringsProvider);
    final bool opened = await ref
        .read(linkOpenerProvider)
        .open(privacyPolicyUri);
    if (opened) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.text(
              'legal.privacyOpenFailed',
              params: const <String, String>{'address': privacyPolicyAddress},
            ),
          ),
        ),
      );
  }

  /// `screen-auth.jsx:806-811`.
  ///
  /// Im Fluss und mittig, mit denselben zwei bewussten Abweichungen wie bei der
  /// Anmeldung: eine Lücke von 4 Pixeln statt eines Leerzeichens, und beide Teile
  /// dürfen umbrechen. Der Grund ist die Antippbarkeit des Links.
  ///
  /// Der Link „Anmelden“ war nur so hoch wie seine Zeile, 18 Pixel (P57, wie
  /// E-155 auf der Anmeldung). Er trägt jetzt oben und unten [_linkTapInset]
  /// als durchsichtige Tippfläche. Der Abstand darüber wird um genau so viel
  /// kleiner. Unten reicht der Rand von 14 nicht für 15, dort fällt er weg,
  /// und die Schrift rückt 1 Pixel nach oben.
  Widget _footer(AppStrings strings, FactColors colors) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: <Widget>[
          Text(
            strings.text('signup.alreadyMember'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              color: colors.ink2,
            ),
          ),
          SplashPressable(
            onPressed: _openLogin,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _linkTapInset),
              child: Text(
                strings.text('auth.signIn'),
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

  /// Unsichtbarer Rand über und unter dem Link der Fußzeile: 18 Pixel Zeile
  /// plus zweimal 15 ergeben 48, die Tippfläche, die Android verlangt (J46).
  static const double _linkTapInset = 15;
}
