import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/profile/presentation/widgets/delete_account_by_mail_dialog.dart';
import 'package:fact_app/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_audio_settings.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_kiosk_tile.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_passport.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_section.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_setting_row.dart';
import 'package:fact_app/features/profile/presentation/widgets/sign_out_dialog.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Profil, `02_Frontend/app/screen-profil.jsx` (`ProfilScreen`), P40.
///
/// Gebaut sind die Rangliste (P10), Einstellungen (Sprache, Schriftgröße,
/// Tutorial erneut), der aufklappbare Bereich Rechtliches und An- oder
/// Abmelden, die Medaillen (P23), Pass, Design und Figur (P60) sowie der
/// Audio-Guide (P61). Die Vitrine fehlt noch. Der
/// Benutzername ist einmalig (Runde 2) und hat deshalb keinen Knopf zum
/// Ändern.
///
/// Sitzung und Tutorial gehören anderen Features; die Route reicht Zustand und
/// Handlungen herein (`ProfileRoute` in `lib/app/routing/app_routes.dart`).
class ProfilePage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const ProfilePage({
    required this.isSignedIn,
    required this.isSigningOut,
    required this.onSignIn,
    required this.onSignOut,
    required this.onDeleteAccount,
    required this.inAppDeletion,
    required this.onReplayTutorial,
    required this.ranking,
    required this.rankingVisibility,
    required this.onOpenImprint,
    required this.onOpenImageCredits,
    required this.onOpenBlocked,
    required this.appVersion,
    this.medals,
    this.dailyOnMap,
    this.creatorHint,
    this.onOpenKiosk,
    this.passport = ProfilePassportFacts.empty,
    super.key,
  });

  /// Adresse der Datenschutzerklärung, dieselbe Seite wie `privacy.html` in
  /// der PWA (`screen-profil.jsx:2157`).
  ///
  /// Seit P72 ein Link, der die Seite im Browser öffnet (D6). Das Impressum,
  /// das die PWA bis zu einer fertigen Seite ausblendet
  /// (`FACT_IMPRESSUM_READY`, `screen-profil.jsx:2162`), zeigt die App seit
  /// P83 selbst an ([onOpenImprint]).
  static const String privacyAddress = privacyPolicyAddress;

  /// Der Name auf der Lizenzseite, wie `MaterialApp.title`.
  static const String appName = 'FACT';

  /// Öffnet das Impressum in der App (P83). Die Route gehört der App.
  final VoidCallback onOpenImprint;

  /// Öffnet die Bildnachweise der Stadt-Intros (P95). Sie gehören `city`, die
  /// Route reicht das Ziel herein.
  final VoidCallback onOpenImageCredits;

  /// Öffnet „Blockierte Personen“ (P98), nur mit Konto. Die Seite gehört
  /// `moderation`, die Route reicht das Ziel herein.
  final VoidCallback onOpenBlocked;

  /// Die Version der App, etwa `1.0.0 (1)` (P83). Sie gehört der App
  /// (`lib/app/app_version.dart`), die Route reicht sie herein.
  final String appVersion;

  /// Ob ein Konto angemeldet ist.
  final bool isSignedIn;

  /// Ob das Abmelden gerade läuft.
  final bool isSigningOut;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Das Abmelden ist bestätigt.
  final VoidCallback onSignOut;

  /// Das Löschen des Kontos ist bestätigt (P14). Nur gerufen, wenn
  /// [inAppDeletion] an ist.
  final VoidCallback onDeleteAccount;

  /// Ob „Konto löschen“ den Server-Weg aus P14 nimmt. Aus heißt: der Eintrag
  /// erklärt das Löschen per E-Mail (P73, D10). Der Schalter gehört der App
  /// (`inAppAccountDeletionProvider`), die Route reicht ihn herein.
  final bool inAppDeletion;

  /// „Einführung noch einmal zeigen“.
  final VoidCallback onReplayTutorial;

  /// Die Rangliste. Nur mit Konto zu sehen (`screen-profil.jsx:1830`), und
  /// erst im Baum, wenn der Bereich offen ist.
  final Widget ranking;

  /// Der Schalter zu „In der Rangliste zeigen“ (P10b). Nur mit Konto.
  final Widget rankingVisibility;

  /// Die Medaillen (P23), `screen-profil.jsx:1819-1828`. Sie gehören
  /// `progression`, die Route reicht sie herein. Ohne Konto zeigen sie selbst
  /// einen Satz statt der Stufen.
  final Widget? medals;

  /// Der Schalter „Geschichte des Tages auf der Karte“ (P54),
  /// `screen-profil.jsx:2007-2029`. Er gehört `daily`, die Route reicht ihn
  /// herein. Für Gast und Konto, wie in der PWA.
  final Widget? dailyOnMap;

  /// Der Hinweis „Eigene Geschichten schreiben“ (P66),
  /// `screen-profil.jsx:1780-1817`. Er gehört `creator`, die Route reicht ihn
  /// herein.
  final Widget? creatorHint;

  /// Öffnet den Kiosk (P44b), `screen-profil.jsx:1765-1780`. Der Kiosk
  /// gehört `progression`, die Route reicht das Ziel herein. Ohne Ziel kein
  /// Eingang.
  final VoidCallback? onOpenKiosk;

  /// Name, Fakten, Münzen und Serie für den Pass (P60). Sie gehören
  /// `identity`, `progression` und `facts`; die Route reicht sie herein.
  final ProfilePassportFacts passport;

  Future<void> _askSignOut(BuildContext context, AppStrings strings) async {
    if (await confirmSignOut(context, strings)) {
      onSignOut();
    }
  }

  Future<void> _askDelete(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    if (!inAppDeletion) {
      return _askDeleteByMail(context, ref, strings);
    }
    if (await confirmDeleteAccount(context, strings)) {
      onDeleteAccount();
    }
  }

  /// P73: erklärt den Weg per E-Mail und öffnet auf Wunsch eine vorbereitete
  /// Mail. Geht kein Mailprogramm auf, nennt eine kurze Meldung die Adresse.
  Future<void> _askDeleteByMail(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    // Vor den Lücken holen: danach ist der Kontext womöglich nicht mehr da.
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final LinkOpener links = ref.read(linkOpenerProvider);
    final bool wantsMail = await askDeleteAccountByMail(
      context,
      strings,
      address: accountDeletionEmailAddress,
    );
    if (!wantsMail) return;
    final bool opened = await links.open(
      accountDeletionMailUri(
        subject: strings.text('profil.deleteMailSubject'),
        body: strings.text('profil.deleteMailBody'),
      ),
    );
    if (opened) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.text(
              'profil.deleteByMailOpenFailed',
              params: const <String, String>{
                'address': accountDeletionEmailAddress,
              },
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Material(
      color: colors.bg,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ProfilePassport(
                strings: strings,
                facts: passport,
                isSignedIn: isSignedIn,
                isDark: ref.watch(themeChoiceProvider) == ThemeChoice.dark,
                figure: _figureGlyph(ref.watch(shownFigureProvider)),
                onToggleTheme: () => reportDetached(
                  ref.read(themeChoiceProvider.notifier).toggle(),
                  origin: 'profile.theme',
                ),
              ),
              const SizedBox(height: 16),
              if (onOpenKiosk case final VoidCallback open) ...<Widget>[
                ProfileKioskTile(
                  strings: strings,
                  coins: isSignedIn ? passport.coins : null,
                  onOpen: open,
                ),
                const SizedBox(height: 12),
              ],
              if (creatorHint case final Widget hint) ...<Widget>[
                hint,
                const SizedBox(height: 12),
              ],
              if (medals case final Widget board) ...<Widget>[
                ProfileSection(
                  icon: '🏅',
                  title: strings.text('medal.title'),
                  child: board,
                ),
                const SizedBox(height: 12),
              ],
              if (isSignedIn) ...<Widget>[
                ProfileSection(
                  icon: '🏆',
                  title: strings.text('ranking.title'),
                  child: ranking,
                ),
                const SizedBox(height: 22),
              ],
              Text(
                strings.text('profil.settings'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 18,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 12),
              _settings(ref, strings, colors),
              const SizedBox(height: 12),
              // P61, `screen-profil.jsx:2047`: nach den Einstellungen und
              // aufklappbar wie Rechtliches.
              ProfileSection(
                icon: '🎧',
                title: strings.text('audio.settings.section'),
                child: const ProfileAudioSettings(),
              ),
              const SizedBox(height: 12),
              ProfileSection(
                icon: '§',
                title: strings.text('profil.legalSection'),
                child: _legal(context, ref, strings, colors),
              ),
              const SizedBox(height: 20),
              if (isSignedIn)
                _signOutButton(context, strings, colors)
              else
                PrimaryButton(
                  label: strings.text('profil.signInOrCreate'),
                  onPressed: onSignIn,
                  padding: const EdgeInsets.all(15),
                  fontSize: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// `screen-profil.jsx:1844-2045`, soweit es die Einstellung im Neubau gibt.
  Widget _settings(WidgetRef ref, AppStrings strings, FactColors colors) {
    final Widget divider = Divider(height: 1, color: colors.border);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.fromBorderSide(BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ProfileSettingRow(
            icon: '🌐',
            label: strings.text('profil.language'),
            trailing: ProfileChoice<AppLanguage>(
              options: <AppLanguage, String>{
                for (final AppLanguage language in AppLanguage.values)
                  language: language.isoLabel,
              },
              selected: ref.watch(appLanguageProvider),
              onSelected: (AppLanguage language) => reportDetached(
                ref.read(appLanguageProvider.notifier).select(language),
                origin: 'profile.language',
              ),
            ),
          ),
          divider,
          ProfileSettingRow(
            icon: '🔠',
            label: strings.text('profil.textSize'),
            trailing: ProfileChoice<TextSize>(
              options: <TextSize, String>{
                TextSize.normal: strings.text('profil.textSizeNormal'),
                TextSize.large: strings.text('profil.textSizeLarge'),
              },
              selected: ref.watch(textSizeProvider),
              onSelected: (TextSize size) => reportDetached(
                ref.read(textSizeProvider.notifier).select(size),
                origin: 'profile.text_size',
              ),
            ),
          ),
          divider,
          _themeRow(ref, strings),
          divider,
          _figureRow(ref, strings),
          divider,
          if (dailyOnMap case final Widget daily) ...<Widget>[
            ProfileSettingRow(
              icon: '🎈',
              label: strings.text('daily.setting'),
              subtitle: strings.text('daily.settingSub'),
              trailing: daily,
            ),
            divider,
          ],
          if (isSignedIn) ...<Widget>[
            ProfileSettingRow(
              icon: '👀',
              label: strings.text('ranking.showMe'),
              trailing: rankingVisibility,
            ),
            divider,
          ],
          ProfileSettingRow(
            icon: '↻',
            label: strings.text('profil.replayTutorial'),
            onTap: onReplayTutorial,
          ),
        ],
      ),
    );
  }

  /// Die Figur im Pass, `screen-profil.jsx:1665`.
  static String _figureGlyph(FigureChoice figure) => switch (figure) {
    FigureChoice.male => '👦',
    FigureChoice.female => '👧',
  };

  /// Design hell und dunkel, `screen-profil.jsx:1933-1951` (P60). Dieselbe
  /// Wahl wie der Knopf im Pass, als Wahlchips wie die Schriftgröße.
  Widget _themeRow(WidgetRef ref, AppStrings strings) {
    final ThemeChoice theme = ref.watch(themeChoiceProvider);
    return ProfileSettingRow(
      icon: theme == ThemeChoice.dark ? '🌙' : '☀️',
      label: strings.text('profil.theme'),
      trailing: ProfileChoice<ThemeChoice>(
        options: <ThemeChoice, String>{
          ThemeChoice.light: strings.text('profil.themeLight'),
          ThemeChoice.dark: strings.text('profil.themeDark'),
        },
        selected: theme,
        onSelected: (ThemeChoice choice) => reportDetached(
          ref.read(themeChoiceProvider.notifier).select(choice),
          origin: 'profile.theme',
        ),
      ),
    );
  }

  /// Die Figur, `screen-profil.jsx:1967-2004` (P60, E-84). Der Hinweis steht,
  /// bis einmal gewählt wurde, wie `avatarChosen` der Quelle. Die Farbe des
  /// Shirts daneben gehört zum Kiosk; sie fehlt, bis die Figur Kleidung
  /// tragen kann (P44c).
  Widget _figureRow(WidgetRef ref, AppStrings strings) => ProfileSettingRow(
    icon: '🧑',
    label: strings.text('profil.avatarLabel'),
    subtitle: ref.watch(figureChoiceProvider) == null
        ? strings.text('profil.avatarHint')
        : null,
    trailing: ProfileChoice<FigureChoice>(
      options: <FigureChoice, String>{
        FigureChoice.male: strings.text('profil.avatarMale'),
        FigureChoice.female: strings.text('profil.avatarFemale'),
      },
      selected: ref.watch(shownFigureProvider),
      onSelected: (FigureChoice choice) => reportDetached(
        ref.read(figureChoiceProvider.notifier).select(choice),
        origin: 'profile.figure',
      ),
    ),
  );

  /// Öffnet die Datenschutzerklärung; geht sie nicht auf, nennt eine kurze
  /// Meldung die Adresse (P72).
  Future<void> _openPrivacy(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    // Vor der Lücke holen: danach ist der Kontext womöglich nicht mehr da.
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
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
              params: const <String, String>{'address': privacyAddress},
            ),
          ),
        ),
      );
  }

  /// Öffnet eine vorbereitete Mail an den Support, mit der Version im Text
  /// (P83). Geht kein Mailprogramm auf, nennt eine Meldung die Adresse.
  Future<void> _openSupport(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
  ) async {
    // Vor der Lücke holen: danach ist der Kontext womöglich nicht mehr da.
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final bool opened = await ref
        .read(linkOpenerProvider)
        .open(
          supportMailUri(
            subject: strings.text('profil.supportMailSubject'),
            body: strings.text(
              'profil.supportMailBody',
              params: <String, String>{'version': appVersion},
            ),
          ),
        );
    if (opened) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.text(
              'profil.supportOpenFailed',
              params: const <String, String>{'address': supportEmailAddress},
            ),
          ),
        ),
      );
  }

  /// Flutters Lizenzseite mit Name, Version und dem Nachweis der Kartendaten
  /// (P83). Über dem ganzen Bildschirm, ohne Tab-Leiste: die Liste ist lang.
  void _openLicenses(BuildContext context, AppStrings strings) =>
      showLicensePage(
        context: context,
        applicationName: appName,
        applicationVersion: appVersion,
        applicationLegalese: strings.text('imprint.mapDataBody'),
        useRootNavigator: true,
      );

  /// `screen-profil.jsx:2155-2179`, dazu Impressum, Hilfe, Lizenzen und
  /// Version (P83).
  Widget _legal(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    FactColors colors,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        strings.text('profil.privacy'),
        style: FactTypography.heading.copyWith(fontSize: 14, color: colors.ink),
      ),
      // P72: ein Link statt markierbaren Texts. Die Adresse bleibt sichtbar,
      // damit sie auch ohne Browser abzuschreiben ist. Kein Abstand darüber
      // mehr: die Tippfläche von 48 Pixeln trägt ihn schon.
      TextButton(
        onPressed: () => unawaited(_openPrivacy(context, ref, strings)),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          alignment: Alignment.centerLeft,
          foregroundColor: colors.ink2,
          textStyle: FactTypography.bodyText.copyWith(
            fontSize: 14,
            decoration: TextDecoration.underline,
          ),
        ),
        // Innen und nicht außen: der Knopf fasst seine Kinder zu einem
        // Knoten zusammen, ein `Semantics` außen bliebe ein eigener ohne
        // Wirkung auf die Ansage.
        child: Semantics(link: true, child: const Text(privacyAddress)),
      ),
      const SizedBox(height: 4),
      _LegalRow(label: strings.text('profil.imprint'), onTap: onOpenImprint),
      _LegalRow(
        label: strings.text('profil.support'),
        subtitle: supportEmailAddress,
        onTap: () => unawaited(_openSupport(context, ref, strings)),
      ),
      _LegalRow(
        label: strings.text('profil.licenses'),
        onTap: () => _openLicenses(context, strings),
      ),
      _LegalRow(
        label: strings.text('cityintro.credit.pageTitle'),
        onTap: onOpenImageCredits,
      ),
      if (isSignedIn) ...<Widget>[
        _LegalRow(
          label: strings.text('moderation.blocks.title'),
          onTap: onOpenBlocked,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: isSigningOut
              ? null
              : () => unawaited(_askDelete(context, ref, strings)),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
            foregroundColor: colors.redText,
            textStyle: FactTypography.heading.copyWith(fontSize: 14),
          ),
          child: Text(strings.text('profil.deleteAccount')),
        ),
      ],
      // P83: die Hilfe fragt nach der Version (`docs/legal/support.de.md`).
      const SizedBox(height: 8),
      Text(
        strings.text(
          'profil.version',
          params: <String, String>{'version': appVersion},
        ),
        style: FactTypography.bodyText.copyWith(
          fontSize: 12.5,
          color: colors.ink3Text,
        ),
      ),
    ],
  );

  /// `screen-profil.jsx:2195-2204`.
  Widget _signOutButton(
    BuildContext context,
    AppStrings strings,
    FactColors colors,
  ) => OutlinedButton(
    onPressed: isSigningOut
        ? null
        : () => unawaited(_askSignOut(context, strings)),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: colors.redText,
      side: BorderSide(color: colors.red.withValues(alpha: 0.4)),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
    ),
    child: Text(strings.text('profil.signOut')),
  );
}

/// Ein Eintrag unter Rechtliches, der eine Seite oder Mail öffnet (P83):
/// Beschriftung, darunter wahlweise ein Hinweis, rechts ein Pfeil wie bei
/// `linkRow` der PWA (`screen-profil.jsx:2157-2167`).
///
/// Bündig mit dem Link zur Datenschutzerklärung darüber, deshalb ohne
/// eigenen Seitenabstand und nicht als [ProfileSettingRow].
class _LegalRow extends StatelessWidget {
  const _LegalRow({required this.label, required this.onTap, this.subtitle});

  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      button: true,
      container: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: FactTypography.heading.copyWith(
                          fontSize: 14,
                          color: colors.ink,
                        ),
                      ),
                      if (subtitle case final String sub)
                        Text(
                          sub,
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 12.5,
                            color: colors.ink3Text,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 20, color: colors.ink3Text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
