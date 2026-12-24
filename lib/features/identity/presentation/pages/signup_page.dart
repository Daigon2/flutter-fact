import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/identity/domain/password_length.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/navigation/return_to_origin.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_email_draft.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_suggestion.dart';
import 'package:fact_app/features/identity/presentation/state/home_city_choices.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_checkbox.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_hero.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_oauth_section.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_page_frame.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_switch_line.dart';
import 'package:fact_app/features/identity/presentation/widgets/city_picker.dart';
import 'package:fact_app/features/identity/presentation/widgets/confirmation_mail_resend.dart';
import 'package:fact_app/features/identity/presentation/widgets/password_strength_meter.dart';
import 'package:fact_app/features/identity/presentation/widgets/password_too_long_note.dart';
import 'package:fact_app/features/identity/presentation/widgets/reveal_auth_message.dart';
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
/// `AuthCheckbox`, `AuthOAuthSection`, `AuthErrorBox`, `AuthPageFrame`,
/// `AuthSwitchLine`, `PrimaryButton`) und ergänzt drei eigene: `UsernameField`,
/// `PasswordStrengthMeter` und `CityPicker`. Jeder davon ist dort begründet, wo
/// er steht. Die Fortschrittsleiste „Schritt 1 von 2“ ist seit P123 weg, einen
/// zweiten Schritt gab es nie.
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

  /// `padding: '24px 24px 18px'` des Hero-Blocks.
  static const EdgeInsets heroPadding = EdgeInsets.only(
    top: 24,
    left: 24,
    right: 24,
    bottom: 18,
  );

  /// `padding: '0 22px'` des Formularblocks.
  static const double formHorizontalPadding = 22;

  /// `marginBottom: 16` unter der Einwilligung.
  static const double termsBottomSpacing = 16;

  /// Abstand zwischen der Einwilligung und dem Kästchen für das Alter (P90).
  /// Die Quelle hat nur ein Kästchen. Jede Zeile ist schon 48 Pixel hoch, mehr
  /// als 2 dazwischen ließe das Paar auseinanderfallen.
  static const double ageCheckboxTopSpacing = 2;

  /// Das Kästchen der Datenschutz-Zustimmung (P72), für Tests.
  static const Key privacyConsentKey = ValueKey<String>('signupPrivacyConsent');

  /// Das Kästchen „mindestens 16“ (P90), für Tests.
  static const Key ageConfirmationKey = ValueKey<String>(
    'signupAgeConfirmation',
  );

  /// `margin: '18px 0 14px'` über „Bereits Mitglied?“. Die 14 darunter trägt
  /// die Tippfläche des Links.
  static const double switchTopSpacing = 18;

  /// `fontSize: 30` des Hero-Titels. **Nicht** die 32 der Anmeldung.
  static const double heroTitleFontSize = 30;

  /// Deckkraft des Primärknopfes während der Registrierung.
  static const double submittingOpacity = 0.6;

  @override
  ConsumerState<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends ConsumerState<SignupPage> with RestorationMixin {
  /// Marke für die Stelle der Datenschutzerklärung in `signup.consent`. Ein
  /// Zeichen aus dem privaten Bereich, das in keinem Text vorkommt.
  static const String _privacyMark = '\u{E000}';

  /// Was Räumen aus dem Speicher übersteht (P121, E-697): Name, Adresse, Stadt
  /// und ob die Mail schon unterwegs ist. Das Passwort nie, und die Häkchen auch
  /// nicht: eine vorausgefüllte Zustimmung stimmt nichts zu.
  final RestorableString _savedUsername = RestorableString('');
  final RestorableString _savedEmail = RestorableString('');
  final RestorableStringN _savedCity = RestorableStringN(null);
  final RestorableStringN _savedConfirmation = RestorableStringN(null);

  late final TextEditingController _username = TextEditingController()
    ..addListener(() => _savedUsername.value = _username.text);

  /// Beginnt mit dem, was schon einmal getippt wurde ([AuthEmailDraft]).
  late final TextEditingController _email =
      TextEditingController(text: ref.read(authEmailDraftProvider))
        ..addListener(() {
          _savedEmail.value = _email.text;
          ref.read(authEmailDraftProvider.notifier).typed(_email.text);
        });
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
  String? get restorationId => 'signup';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_savedUsername, 'username');
    registerForRestoration(_savedEmail, 'email');
    registerForRestoration(_savedCity, 'city');
    registerForRestoration(_savedConfirmation, 'confirmation');
    final String username = _savedUsername.value;
    final String email = _savedEmail.value;
    final String? confirmation = _savedConfirmation.value;
    if (_savedCity.value case final String city) {
      _homeCityId = CityId(city);
    }
    // Danach, denn beides schreibt in Provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (email.isEmpty) {
        _savedEmail.value = _email.text;
      } else {
        _email.text = email;
      }
      if (username.isNotEmpty) {
        _username.text = username;
        _onUsernameChanged(username);
      }
      if (confirmation != null) {
        _submitted = confirmation;
        ref.read(signupProvider.notifier).confirmationStillPending();
      }
    });
  }

  @override
  void dispose() {
    _savedUsername.dispose();
    _savedEmail.dispose();
    _savedCity.dispose();
    _savedConfirmation.dispose();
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
      _savedConfirmation.value =
          ref.read(signupProvider).value ==
              SignupStatus.emailConfirmationPending
          ? _submitted
          : null;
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

  void _toggleTerms() {
    _inputChanged();
    setState(() => _termsAccepted = !_termsAccepted);
  }

  void _toggleAge() {
    _inputChanged();
    setState(() => _ageConfirmed = !_ageConfirmed);
  }

  /// Die Meldung oben galt der alten Eingabe (P121, E-507).
  void _inputChanged() => ref.read(signupProvider.notifier).inputChanged();

  void _togglePasswordVisibility() =>
      setState(() => _passwordVisible = !_passwordVisible);

  void _onUsernameChanged(String value) {
    _inputChanged();
    ref.read(usernameCheckProvider.notifier).onChanged(value);
    // Der Satz am Feld hängt am Text, nicht nur am Zustand der Prüfung.
    setState(() {});
  }

  /// Was unter der Suche steht, wenn keine Stadt passt (P121, E-562): welche es
  /// gibt, und dass es auch ohne geht. „Keine Stadt gefunden“ allein klang, als
  /// kenne die App London nicht.
  static String _noCityText(AppStrings strings, List<City> cities) =>
      cities.length <= homeCityChoicesLimit
      ? strings.text(
          'signup.cityMissing',
          params: <String, String>{
            'cities': <String>[
              for (final City city in cities)
                city.nameIn(strings.language.code),
            ].join(', '),
          },
        )
      : strings.text(
          'signup.cityMissingMany',
          params: <String, String>{'n': strings.number(cities.length)},
        );

  /// Ein Tap auf eine Stadt. Ein zweiter nimmt sie zurück, das Feld ist
  /// freiwillig.
  ///
  /// Nebenwirkung der Quelle: ist das Username-Feld **leer**, erzeugt die
  /// Stadtwahl einen Vorschlag und prüft ihn sofort. Bei gefülltem Feld passiert
  /// nichts davon, ein vom Nutzer getippter Name wird also nie überschrieben.
  void _onCityTapped(City city) {
    final bool remove = city.id == _homeCityId;
    setState(() => _homeCityId = remove ? null : city.id);
    _savedCity.value = _homeCityId?.value;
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

    return AuthPageFrame(
      topInset: SignupPage.topInset,
      bottomInset: SignupPage.bottomInset,
      children: <Widget>[
        // Anders als die Anmeldung **mit** Titel (`screen-auth.jsx:764`).
        AuthHeader(
          onBack: _close,
          backLabel: strings.text('auth.back'),
          title: strings.text('signup.stepTitle'),
        ),
        AuthHero(
          kicker: strings.text('signup.kicker'),
          title: strings.text('signup.heroTitle'),
          body: strings.text('signup.heroBody'),
          titleFontSize: SignupPage.heroTitleFontSize,
          padding: SignupPage.heroPadding,
        ),
        _form(strings, colors, submission),
      ],
    );
  }

  /// `screen-auth.jsx:784-812`. Reihenfolge wie dort.
  Widget _form(
    AppStrings strings,
    FactColors colors,
    AsyncValue<SignupStatus> submission,
  ) {
    final submitting = submission.isLoading;
    final Widget login = AuthSwitchLine(
      question: strings.text('signup.alreadyMember'),
      action: strings.text('auth.signIn'),
      onPressed: _openLogin,
    );
    // Nach dem Anlegen ist „Anmelden“ der nächste Schritt. Bei großer Schrift
    // läge es fünf Bildschirme weiter unten (P121, E-622).
    final bool loginFirst =
        MediaQuery.textScalerOf(context).scale(10) > 14 &&
        submission.value == SignupStatus.emailConfirmationPending;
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
                if (loginFirst) ...<Widget>[
                  login,
                  const SizedBox(height: SignupPage.switchTopSpacing),
                ],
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
            problem: switch (usernameProblemKey(_username.text)) {
              final String key => strings.text(key),
              null => null,
            },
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
              if (isPasswordTooLong(value.text)) {
                return const PasswordTooLongNote();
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
              noMatchLabel: _noCityText(strings, cities),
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
          AuthOAuthSection(strings: strings),
          const SizedBox(height: SignupPage.switchTopSpacing),
          if (!loginFirst) login,
        ],
      ),
    );
  }

  /// Der Sichtbarkeitsschalter im Passwortfeld, `screen-auth.jsx:729-731`.
  Widget _passwordVisibilityToggle(AppStrings strings, FactColors colors) {
    return SplashPressable(
      onPressed: _togglePasswordVisibility,
      child: AuthField.trailingTapArea(
        WholeWordText(
          strings
              .text(_passwordVisible ? 'login.pwHide' : 'login.pwShow')
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: colors.ink2,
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
}
