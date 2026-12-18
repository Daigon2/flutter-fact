import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/widgets/fact_wordmark.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_backdrop.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_ghost_button.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_language_row.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pin_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_quote.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_stats_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Startbildschirm, `02_Frontend/app/screen-auth.jsx:357-528`.
///
/// ## Aufbau seit P34b, wie die PWA vom Oktober
///
/// Von oben: Wortmarke mit den fünf Ballons daran, ein Satz, was die App macht
/// (`splash.pitch`), das Zitat aus den Sprachdateien, die Zahlen, Abstand,
/// Sprachzeile, „Jetzt registrieren“, „Ohne Konto erkunden“ mit dem
/// Gast-Hinweis darunter, zuletzt „Schon ein Konto? Anmelden“ als Textzeile.
/// Bis P34b stand „Anmelden“ als zweiter Knopf vor dem Gast-Weg; die Quelle
/// hat das in `7ec853f` und `12f154f` umgestellt. Die Abstände stehen in
/// [SplashLayout], weil die Quelle sie mit der Bildschirmhöhe schrumpft.
///
/// ## Das ist kein Ladebildschirm
///
/// Es gibt hier keinen Timer, keine Mindestanzeigedauer und keinen
/// Ladeindikator. Was "SplashScreen" heißt, ist ein interaktiver
/// Startbildschirm, der stehen bleibt, bis der Nutzer tippt, und drei
/// gleichrangige Ausgänge hat.
///
/// Den zeitgesteuerten Lade-Splash der PWA (`index.html:229-300`, Kachel mit
/// „!“ auf `#15171A`, `MIN_MS = 1200`) gibt es seit P34 wieder, aber nicht
/// hier: er liegt als `LaunchVeil` in `lib/app/launch/` über jedem ersten
/// Bildschirm. Zwischen dem 06.06.2026 (`83be52f`) und dem 17.10.2026
/// (`f1265cf`) war er in der Quelle toter Code; `16170b2` und `316af1c` haben
/// ihn zurückgebracht und vom Blinken befreit.
///
/// Dazu kommt der Kopfhörer-Knopf, der keinen Ausgang bildet, sondern einen
/// Dialog öffnet. Warum dieser Bildschirm seine Wirkung nicht selbst kennt,
/// steht bei [SplashPage.onAudioGuidePressed].
///
/// ## Eine bewusste Abweichung vom Layout der Quelle
///
/// **Überlauf.** Die PWA positioniert absolut und kann nicht überlaufen; Flutter
/// würde auf kurzen Bildschirmen einen Overflow-Fehler zeigen. Deshalb
/// `LayoutBuilder` plus `SingleChildScrollView` plus `ConstrainedBox` plus
/// `IntrinsicHeight`: auf hohen Bildschirmen wirkt der `flex: 1`-Abstandhalter
/// weiter, kurze Bildschirme scrollen. Ohne `IntrinsicHeight` wirft ein
/// `Spacer` in einem Scrollbereich, weil er dort unbegrenzt viel Platz
/// verlangt.
///
/// ## Safe Area: der ganze Bildschirm rückt ein, nicht nur der Inhalt
///
/// Belegt, nicht abgewogen. `index.html:101-107` setzt auf Mobil
/// `padding-top: env(safe-area-inset-top)` und `padding-bottom` an den `body`
/// und rechnet `#root` auf `100dvh` minus beide Insets. `ScreenFrame` ist mit
/// `height: 100%` das Kind darin (`chrome.jsx:133-136`). Der **ganze**
/// Bildschirm wird also nach unten geschoben, Verlauf eingeschlossen. Seit
/// P34b hängen die Ballons an der Wortmarke und rücken mit ihr ohnehin ein.
///
/// Dass `chrome.jsx:128,144,146` Statusleiste und Home-Indikator nur in der
/// Desktop-Rahmenansicht zeichnet, sagt darüber nichts: das ist die Attrappe
/// für die Vorschau am Rechner, nicht die Behandlung echter Geräte-Insets.
///
/// ## Schmale Geräte und große Systemschrift: gemessen, nicht geschätzt
///
/// Die Quelle ist auf 390 logische Pixel Breite gebaut (`chrome.jsx:135`), und
/// die Sprachauswahl hat quer wenig Luft. Ein früherer Stand dieses Kommentars
/// hielt jede Messung dazu für unbrauchbar, weil `flutter test` die Schriften
/// aus `pubspec.yaml` nicht lädt und jeden Buchstaben als Quadrat der
/// Schriftgröße zeichnet. Das war richtig und ist erledigt:
/// `test/support/app_fonts.dart` lädt sie, und die Tests dieses Bildschirms
/// benutzen den Helfer. Zum Größenvergleich: "FACT" belegt mit der
/// Ersatzschrift 256 Pixel bei Größe 64, in Nunito Black 166.
///
/// Mit echten Schriften gemessen, deutscher Text, `textScaler` bis 4.0 auf
/// 390 x 844, 360 x 640 und 320 x 480: der Bildschirm läuft **nirgends** über.
/// Dafür waren zwei Eingriffe nötig, beide begründet an ihrer Stelle:
///
/// - [FactWordmark] folgt der Textgrößen-Einstellung nicht. Ohne das lief die
///   Logo-Zeile bei Skalierung 2.0 auf 390 Pixeln um 65 Pixel über.
/// - Der Kopfhörer-Knopf in [SplashLanguageRow] ist in der Breite gedeckelt.
///   Ohne das nahm er den Sprachkarten bei 360 Pixeln und Skalierung 2.0 so
///   viel Platz, dass deren innere Zeile um 3,8 Pixel überlief.
///
/// **Was das nicht sagt:** wie es aussieht. Kein Überlauf heißt nicht lesbar.
/// Bei Skalierung 2.0 auf 320 Pixeln bricht der Untertitel der Sprachkarten
/// nach jedem Wort um. Das ist am Gerät zu beurteilen, und dafür braucht es den
/// ersten Gerätebuild, siehe `HANDOFF.md`.
class SplashPage extends ConsumerStatefulWidget {
  /// Erzeugt den Startbildschirm.
  const SplashPage({
    required this.onAudioGuidePressed,
    required this.onDone,
    required this.onOpenLogin,
    required this.onOpenSignup,
    super.key,
  });

  /// Weiter ohne Konto, auf die Karte.
  ///
  /// Diese und die beiden folgenden Rückrufe kommen aus `SplashRoute` in
  /// `lib/app/routing/`: die Routen gehören der App, und kein Feature
  /// importiert `lib/app/` (P18).
  final VoidCallback onDone;

  /// Öffnet die Anmeldung über dem Startbildschirm.
  final VoidCallback onOpenLogin;

  /// Öffnet die Registrierung über dem Startbildschirm.
  final VoidCallback onOpenSignup;

  /// Dauer der Eintritts-Animation, `.screen-transition { animation: slideUp
  /// 0.22s ease }` (`index.html:110-112`, angewendet in `app.jsx:1051`).
  static const Duration entryDuration = Duration(milliseconds: 220);

  /// Startversatz der Eintritts-Animation, `translateY(24px)`.
  ///
  /// **Nicht** der Wert aus `styles.css:251`. `slideUp` ist zweimal definiert;
  /// der Inline-Block in `index.html:25` steht nach dem Stylesheet und gewinnt
  /// bei gleichnamigen `@keyframes`. Dort sind es 24 Pixel plus Deckkraft, in
  /// `styles.css` wären es 100 Prozent Höhe ohne Deckkraft. Wer nur das
  /// Stylesheet liest, baut das Falsche.
  static const double entryOffset = 24;

  /// Was rings um den Bildschirm und hinter ihm liegt: `#0f0d0a`.
  ///
  /// Das ist der `body`-Hintergrund der PWA auf Mobil (`index.html:101-103`).
  /// Er ist an genau zwei Stellen zu sehen, und beide sind dieselbe Fläche:
  ///
  /// - in den Streifen über und unter der Safe Area, weil das Inset ein
  ///   `padding` des `body` ist und der `body` seinen Hintergrund unter das
  ///   Padding legt;
  /// - während der Eintritts-Animation, also in den 24 Pixeln, die der
  ///   einfahrende Bildschirm freilässt, und unter der Deckkraftblende.
  ///   `.screen-transition` umschließt in `app.jsx:1050-1052` den ganzen
  ///   `SplashScreen` **samt** `ScreenFrame`; es bewegt sich also alles
  ///   gemeinsam, und dahinter liegt `#root` ohne eigenen Hintergrund
  ///   (`index.html:64-70`), damit der `body`.
  ///
  /// Bewusst **nicht** `tok.bg` aus `useAuthTokens` (`screen-auth.jsx:11`).
  /// Diese Farbe ist auf diesem Bildschirm überhaupt nicht sichtbar: der
  /// vierschichtige Verlauf liegt mit `position: absolute; inset: 0` darüber
  /// (`screen-auth.jsx:274-277`) und deckt sie vollständig ab. Ein früherer
  /// Stand hatte hier `#13100E`, also `tok.bg` des **dunklen** Themes, während
  /// `app.dart` bewusst hell startet (`storage.jsx:117`). Das war zweifach
  /// falsch: falsches Theme und falsches Element.
  static const Color surface = Color(0xFF0F0D0A);

  /// Was der Kopfhörer-Knopf auslöst.
  ///
  /// ## Warum der Knopf seine Wirkung nicht selbst kennt
  ///
  /// Der Bildschirm gehört `identity`, die Audio-Präferenz gehört `settings`
  /// (`lib/features/README.md:22`). Regel 8 der `dependency-rules.md` verbietet
  /// einem Feature, das `presentation`-Verzeichnis eines anderen zu
  /// importieren: `identity/presentation` darf `settings/presentation` also
  /// nicht kennen, und der Dialog liegt dort.
  ///
  /// Regel 10 nennt den erlaubten Weg, "an app-level composition adapter", und
  /// die Tabelle in derselben Datei erlaubt der App-Komposition "all public
  /// feature entry points". Genau das passiert:
  /// `SplashRoute.build` in `lib/app/routing/app_routes.dart` setzt hier
  /// `showAudioActivationDialog` ein. Die Kopplung sitzt damit an der einen
  /// Stelle, die beide Features kennen darf.
  ///
  /// **Das ist keine überflüssige Indirektion, und sie darf nicht
  /// zusammengezogen werden.** Wer die Öffnen-Funktion direkt hier aufruft,
  /// bricht Regel 8, und `tool/check_architecture.dart` meldet es. Der Knopf
  /// selbst und seine Beschriftung bleiben Sache dieses Bildschirms, nur seine
  /// Wirkung kommt von außen.
  final VoidCallback onAudioGuidePressed;

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    duration: SplashPage.entryDuration,
    vsync: this,
  );
  bool? _animationsDisabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Nicht in `initState`: `MediaQuery` darf erst hier gelesen werden, und die
    // Systemeinstellung kann sich zur Laufzeit ändern.
    final disabled = MediaQuery.disableAnimationsOf(context);
    if (disabled == _animationsDisabled) {
      return;
    }
    _animationsDisabled = disabled;
    if (disabled) {
      // Statisch im Endzustand: sichtbar, ohne Versatz.
      _entry
        ..stop()
        ..value = 1;
    } else {
      // `forward()` liefert ein `TickerFuture`, das erst am Ende der Animation
      // erfüllt wird. Hier interessiert das Ende nicht.
      //
      // Bewusst `unawaited` und **nicht** `reportDetached`: ein
      // `TickerFuture` scheitert mit `TickerCanceled`, wenn das Widget
      // mitten in der Animation entsorgt wird. Das ist der Normalfall beim
      // Wegnavigieren, keine Störung, und würde als gemeldeter Fehler jeden
      // Test rot machen, der den Startbildschirm früh verlässt.
      unawaited(_entry.forward());
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  /// Der Gast-Ausgang, `onNav('map')` in der Quelle.
  ///
  /// ## Bewusste Abweichung von der PWA
  ///
  /// Die PWA setzt `fact_has_launched` in **jeder** Navigation
  /// (`app.jsx:476-477`), also auch beim Tippen auf "Jetzt registrieren". Wer
  /// die Registrierung abbricht und die App neu startet, sieht den
  /// Startbildschirm damit nie wieder. Der Kommentar in `app.jsx:525-527` zeigt,
  /// dass um diese Eigenheit herumgepatcht wurde, statt sie zu beheben.
  ///
  /// Hier wird die Merkung nur auf diesem Weg gesetzt. Anmeldung und
  /// Registrierung setzen sie bei **erfolgreichem** Abschluss, das ist Schritt 9
  /// und 10.
  void _exploreWithoutAccount() {
    // Der Zustand steht sofort, gespeichert wird im Hintergrund. Die Navigation
    // hängt nicht am Schreibvorgang, deshalb ist das Loslassen hier richtig.
    // `reportDetached` statt `unawaited`, weil ENG-FLUTTER §7 zum Helfer auch
    // eine Fehlermeldung verlangt: ein stillschweigend gescheitertes Speichern
    // führt dazu, dass der Startbildschirm nach dem Neustart wieder erscheint,
    // ohne dass irgendwo eine Spur davon liegt.
    reportDetached(
      ref.read(firstLaunchProvider.notifier).markLaunched(),
      origin: 'identity.first_launch.mark',
    );
    // Die Weiche in `route_guards.dart` würde nach dem Setzen der Merkung von
    // selbst hierher schicken. Der Aufruf steht trotzdem hier, weil dieser
    // Bildschirm sein Ziel benennen soll, statt sich auf eine Nebenwirkung zu
    // verlassen.
    widget.onDone();
  }

  /// `push` und nicht `go`: der Zurück-Pfeil der Anmeldung führt in der Quelle
  /// auf den Startbildschirm (`screen-auth.jsx:486` ruft `onNav('onboarding')`).
  /// Mit `push` erledigt das der Systemzurück-Weg von selbst. Den Aufruf
  /// führt `SplashRoute` in `lib/app/routing/` aus (P18), über
  /// [SplashPage.onOpenLogin].
  void _openLogin() => widget.onOpenLogin();

  /// Wie [_openLogin], für die Registrierung.
  void _openSignup() => widget.onOpenSignup();

  void _selectLanguage(AppLanguage language) {
    // Wie bei der Erstlauf-Merkung: die Oberfläche schaltet sofort um, das
    // Speichern läuft hinterher und meldet sich, wenn es scheitert.
    reportDetached(
      ref.read(appLanguageProvider.notifier).select(language),
      origin: 'app.language.select',
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final language = ref.watch(appLanguageProvider);
    // P34: die Zahlen aus den geladenen Fakten. `value` und nicht `when`:
    // Laden und Fehlschlag sehen hier gleich aus, der Streifen fehlt dann,
    // und ein Neuladen behält die vorigen Zahlen stehen.
    final FactCatalogStats? stats = ref.watch(factCatalogStatsProvider).value;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Dunkler Untergrund verlangt helle Symbole. `chrome.jsx:130` rechnet den
      // `tone` der Statusleiste genauso: dunkles Theme, also `'light'`. Auf
      // Mobil zeichnet die PWA keine Statusleiste und kann das nicht selbst
      // zeigen, die Absicht steht aber im Code.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SplashPage.surface,
        body: _EntryTransition(
          progress: _entry,
          // Die `SafeArea` umschließt den ganzen Stapel, weil das Inset in der
          // Quelle ein `padding` des `body` ist und damit auch Verlauf und Pins
          // verschiebt. Siehe die Rechnung im Klassenkommentar.
          child: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const SplashBackdrop(),
                _content(strings, language, stats),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    AppStrings strings,
    AppLanguage language,
    FactCatalogStats? stats,
  ) {
    final layout = SplashLayout.forHeight(MediaQuery.sizeOf(context).height);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: Padding(
              padding: layout.contentPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(height: layout.markTop),
                  // `.splash-mark { position: relative }`: die Ballons hängen
                  // am Block der Wortmarke und ragen über ihn hinaus. Zuerst
                  // die Ballons, dann die Wortmarke darüber, wie in der Quelle.
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      const Positioned.fill(child: SplashPinField()),
                      Align(
                        alignment: Alignment.topCenter,
                        heightFactor: 1,
                        child: FactWordmark(
                          subtitle: strings.text('splash.subtitle'),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: layout.pitchTop),
                  _Pitch(text: strings.text('splash.pitch')),
                  // `@media (max-height: 690px) { .splash-quote { display:
                  // none } }`: auf flachen Bildschirmen fällt das Zitat weg.
                  if (layout.showsQuote) ...<Widget>[
                    SizedBox(height: layout.quoteTop),
                    SplashQuote(
                      quote: strings.text('splash.quote'),
                      author: strings.text('splash.quoteAuthor'),
                    ),
                  ],
                  // Ohne Zahlen fehlt der Streifen samt Abstand, wie
                  // `stats.facts > 0 && (…)` in der Quelle.
                  if (SplashStatsStrip.isShown(stats)) ...<Widget>[
                    SizedBox(height: layout.statsTop),
                    SplashStatsStrip(
                      strings: strings,
                      stats: stats,
                      verticalPadding: layout.statsPadding,
                    ),
                  ],
                  // `<div className="splash-spacer" style={{ flex: 1 }}/>`
                  // mit `min-height`: der feste Teil plus der dehnbare.
                  SizedBox(height: layout.spacerMin),
                  const Spacer(),
                  SplashLanguageRow(
                    strings: strings,
                    activeLanguage: language,
                    onLanguageSelected: _selectLanguage,
                    onAudioGuidePressed: widget.onAudioGuidePressed,
                  ),
                  SizedBox(height: layout.languagesBottom),
                  PrimaryButton(
                    label: strings.text('splash.createAccountCta'),
                    onPressed: _openSignup,
                    // `.splash-cta { padding }`, `fontSize: 18,
                    // letterSpacing: 0.02` überschreiben die Maße von `.btn`.
                    padding: EdgeInsets.all(layout.ctaPadding),
                    fontSize: 18,
                    letterSpacing: 0.02,
                  ),
                  const SizedBox(height: 10),
                  SplashGhostButton(
                    label: strings.text('splash.exploreWithoutAccount'),
                    onPressed: _exploreWithoutAccount,
                    verticalPadding: layout.guestPadding,
                  ),
                  const SizedBox(height: 6),
                  _GuestHint(text: strings.text('splash.guestHint')),
                  SizedBox(height: layout.loginTop),
                  SplashLoginLink(
                    question: strings.text('splash.haveAccount'),
                    action: strings.text('auth.signIn'),
                    onPressed: _openLogin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die Abstände des Startbildschirms, `styles.css:192-219`.
///
/// Die Quelle schrumpft sie mit der Höhe des Fensters, damit übliche Handys
/// bis 667 Pixel ohne Scrollen auskommen: unter 760 Pixeln enger, unter 690
/// fällt zusätzlich das Zitat weg. Gemessen wird wie bei `@media
/// (max-height)` die ganze Fensterhöhe, Safe Area eingeschlossen.
@immutable
class SplashLayout {
  const SplashLayout._({
    required this.contentPadding,
    required this.markTop,
    required this.pitchTop,
    required this.quoteTop,
    required this.statsTop,
    required this.statsPadding,
    required this.spacerMin,
    required this.languagesBottom,
    required this.ctaPadding,
    required this.guestPadding,
    required this.loginTop,
    required this.showsQuote,
  });

  /// Höher als 760 Pixel.
  static const SplashLayout regular = SplashLayout._(
    contentPadding: EdgeInsets.fromLTRB(22, 56, 22, 28),
    markTop: 64,
    pitchTop: 18,
    quoteTop: 14,
    statsTop: 22,
    statsPadding: 12,
    spacerMin: 18,
    languagesBottom: 14,
    ctaPadding: 16,
    guestPadding: 14,
    loginTop: 8,
    showsQuote: true,
  );

  /// `@media (max-height: 760px)`.
  static const SplashLayout compact = SplashLayout._(
    contentPadding: EdgeInsets.fromLTRB(22, 30, 22, 14),
    markTop: 68,
    pitchTop: 12,
    quoteTop: 8,
    statsTop: 12,
    statsPadding: 9,
    spacerMin: 10,
    languagesBottom: 10,
    ctaPadding: 13,
    guestPadding: 11,
    loginTop: 2,
    showsQuote: true,
  );

  /// `@media (max-height: 690px)`: wie [compact], ohne Zitat.
  static const SplashLayout short = SplashLayout._(
    contentPadding: EdgeInsets.fromLTRB(22, 30, 22, 14),
    markTop: 68,
    pitchTop: 12,
    quoteTop: 8,
    statsTop: 12,
    statsPadding: 9,
    spacerMin: 10,
    languagesBottom: 10,
    ctaPadding: 13,
    guestPadding: 11,
    loginTop: 2,
    showsQuote: false,
  );

  /// Die Fassung für eine Fensterhöhe von [height] logischen Pixeln.
  /// `max-height: 760px` schließt 760 ein.
  static SplashLayout forHeight(double height) {
    if (height <= 690) {
      return short;
    }
    if (height <= 760) {
      return compact;
    }
    return regular;
  }

  /// `.splash-content { padding }`.
  final EdgeInsets contentPadding;

  /// `.splash-mark { margin-top }`.
  final double markTop;

  /// `.splash-pitch { margin-top }`.
  final double pitchTop;

  /// `.splash-quote { margin-top }`.
  final double quoteTop;

  /// `.splash-stats { margin-top }`.
  final double statsTop;

  /// `.splash-stats { padding }` oben und unten.
  final double statsPadding;

  /// `.splash-spacer { min-height }`.
  final double spacerMin;

  /// `.splash-langs { margin-bottom }`.
  final double languagesBottom;

  /// `.splash-cta { padding }`.
  final double ctaPadding;

  /// `.splash-guest { padding }`.
  final double guestPadding;

  /// `.splash-login { margin-top }`.
  final double loginTop;

  /// Ob das Zitat zu sehen ist.
  final bool showsQuote;
}

/// Der Satz unter der Wortmarke, `screen-auth.jsx:404-407`: Nunito 800,
/// 18 Punkt, Zeilenhöhe 1,35, weiß, mittig.
class _Pitch extends StatelessWidget {
  const _Pitch({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: FactTypography.heading.copyWith(
        fontSize: 18,
        height: 1.35,
        color: const Color(0xFFFFFFFF),
      ),
    );
  }
}

/// Der Gast-Hinweis unter „Ohne Konto erkunden“, `screen-auth.jsx:499-501`:
/// DM Sans 13, Zeilenhöhe 1,4, 70 Prozent Weiß, mittig.
class _GuestHint extends StatelessWidget {
  const _GuestHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: FactTypography.bodyText.copyWith(
        fontSize: 13,
        height: 1.4,
        color: const Color.fromRGBO(255, 255, 255, 0.7),
      ),
    );
  }
}

/// `@keyframes slideUp { from { translateY(24px); opacity: 0 } to
/// { translateY(0); opacity: 1 } }` über 220 Millisekunden.
///
/// `Curves.ease` ist genau die CSS-Zeitfunktion `ease`, also
/// `cubic-bezier(0.25, 0.1, 0.25, 1)`.
///
/// Kein `SlideTransition`: dessen Versatz zählt in Anteilen der eigenen Größe,
/// die Quelle verschiebt aber um absolute 24 Pixel.
class _EntryTransition extends StatelessWidget {
  const _EntryTransition({required this.progress, required this.child});

  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final t = Curves.ease.transform(progress.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, SplashPage.entryOffset * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
