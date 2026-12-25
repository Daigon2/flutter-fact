import 'dart:async' show unawaited;

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/account/account_deletion_overlay.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/launch/launch_veil.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/escape_is_back.dart';
import 'package:fact_app/app/routing/restored_pages.dart';
import 'package:fact_app/app/shell/story_voice_guard.dart';
import 'package:fact_app/app/theme/app_reduced_motion.dart';
import 'package:fact_app/app/theme/app_text_scale.dart';
import 'package:fact_app/app/theme/app_window_theme.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/focus_ring.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/home_city_claim_provider.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_claim_provider.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wurzel-Widget. Hält ausschließlich Routing, Theme und Localization
/// zusammen. Fachlogik hat hier nichts zu suchen.
class FactApp extends ConsumerWidget {
  const FactApp({super.key, this.launchVeilHold});

  /// Wie lange der Lade-Splash nach dem ersten Frame steht, P34.
  ///
  /// `null` heißt: kein Lade-Splash. Nur `bootstrap()` setzt ihn, siehe
  /// `LaunchVeil`; Tests, die die App direkt pumpen, warten so auf nichts.
  final Duration? launchVeilHold;

  /// Einmal aufgebaut, nicht bei jedem Rebuild: `MaterialApp` sucht in dieser
  /// Liste nach der passenden Sprache.
  static final List<Locale> _supportedLocales = AppLanguage.values
      .map((language) => Locale(language.code))
      .toList(growable: false);

  /// Android soll die Zurück-Taste immer erst der App geben (P115, E-329).
  ///
  /// Von Haus aus meldet Flutter dem System den Stand des Navigators, der
  /// sich zuletzt geändert hat. Jeder Tab hat einen eigenen, und ein
  /// Tab-Wechsel meldet nichts: nach dem Schließen einer Seite im Profil
  /// verließ die Taste im offenen Reisebuch die App. Ist wirklich nichts mehr
  /// offen, schließt `handlePopRoute` die App wie bisher.
  static bool _keepBackInApp(NavigationNotification notification) {
    final AppLifecycleState? state = WidgetsBinding.instance.lifecycleState;
    // Wie in `WidgetsApp`: vorher ist die Engine nicht bereit.
    if (state != null && state != AppLifecycleState.detached) {
      unawaited(SystemNavigator.setFrameworkHandlesBack(true));
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(appLanguageProvider);
    // P121, E-553: holt nach, was ohne Netz nicht zu laden war.
    ref.listen<LoadRecovery>(loadRecoveryProvider, (_, _) {});
    // P09b: hält den Abgleich der Sammlung wach. `listen` statt `watch`,
    // damit sein Ende die App nicht neu baut. Er läuft beim Anmelden, bei
    // jedem Kontowechsel und wenn nach einem Funkloch etwas offen ist.
    ref.listen<AsyncValue<void>>(collectionSyncProvider, (_, _) {});

    // P52: was dieses Konto schon gelöst hat, ebenso.
    ref.listen<AsyncValue<void>>(puzzleProgressSyncProvider, (_, _) {});
    // P09c: die Merkliste.
    ref.listen<AsyncValue<void>>(savedFactsSyncProvider, (_, _) {});
    // P22: was ein Gast bei der Geschichte des Tages geraten hat, geht beim
    // Anmelden ins Konto.
    ref.listen<AsyncValue<void>>(dailyHandoverProvider, (_, _) {});
    // P129a: Herzen eines Gastes, nur mit dem Schalter `comments`.
    ref.listen<void>(commentsBackgroundProvider, (_, _) {});

    // P126: die eigene Runde mit Freunden, nur mit dem Schalter `rally`.
    ref.listen<void>(rallyBackgroundProvider, (_, _) {});

    // P127: räumt Fotos ohne Entwurf weg und holt eines zurück, bei dem Android
    // die App während der Kamera beendet hat.
    ref.listen<Future<void>>(creatorPhotoStartProvider, (_, _) {});

    // P40: löscht die Daten eines Kontos am Gerät, sobald es nicht mehr
    // angemeldet ist.
    ref.listen<void>(accountDataWipeGuardProvider, (_, _) {});
    // P14: bringt ein Löschen zu Ende, dessen Ausgang offen blieb.
    ref.listen<void>(accountDeletionFollowUpProvider, (_, _) {});
    // P12b: der Heimatort aus der Registrierung geht nach der Anmeldung hoch,
    // oder beim nächsten Start, wenn das nicht klappte.
    ref.listen<void>(homeCityClaimProvider, (_, _) {});
    // P121, E-555: ebenso der Benutzername, auf jedem Weg hinein.
    ref.listen<void>(usernameClaimProvider, (_, _) {});
    // P131b: wann das Vorlesen aufhört oder wartet.
    ref.listen<void>(storyVoiceGuardProvider, (_, _) {});
    final TextSize textSize = ref.watch(textSizeProvider);
    final ThemeChoice theme = ref.watch(themeChoiceProvider);

    // P36: der Lebenszyklus des Systems als Provider, für GPS und Figur.
    return AppForegroundBinding(
      // P121, E-697: was nach dem Abräumen durch Android wieder dasteht.
      child: RestoredForAccount(
        account: ref.watch(
          authSessionProvider.select((AuthSession session) => session.userId),
        ),
        child: MaterialApp.router(
          title: 'FACT',
          routerConfig: ref.watch(appRouterConfigProvider),
          restorationScopeId: RestoredForAccount.pagesId,
          debugShowCheckedModeBanner: false,
          onNavigationNotification: _keepBackInApp,
          // Der Anker-Scope liegt über allem, was der Router baut, und ist damit
          // die Bezugsfläche für jedes Overlay, das auf ein Bedienelement zeigt.
          //
          // Warum hier und nicht in `app/shell/`: die Bezugsfläche der Quelle ist
          // die `.app-frame` (`screen-tour.jsx:185-186`), also der ganze Rahmen und
          // nicht nur der Tab-Bereich. Und die Placement rules in
          // `docs/architecture/project-structure.md` verbieten `app/shell/`
          // ausdrücklich jeden Feature-Import; die Liste der bekannt fehlenden
          // Anker kommt aber aus `features/discovery`. `app.dart` ist
          // App-Komposition und darf das.
          //
          // `builder` und nicht ein Widget um `MaterialApp.router` herum: der
          // Scope muss **unterhalb** des Navigators liegen, sonst wäre seine
          // Bezugsfläche der Bildschirm statt des dargestellten Rahmens.
          builder: (context, child) {
            final Widget anchored = AnchorScope(
              // P131d: ein neuer Router baut jede Seite neu, während die alten noch
              // stehen. Mit derselben Verwaltung läge jeder Anker doppelt darin.
              key: ObjectKey(router),
              knownMissingAnchors: DiscoveryAnchors.knownMissing,
              // `child` ist bei `MaterialApp.router` nur in Ausnahmefällen null;
              // ein `SizedBox.shrink()` ist dann die ehrlichere Antwort als ein
              // `!`.
              child: child ?? const SizedBox.shrink(),
            );
            // P14: über allen Routen, weil das Löschen des Kontos die Route
            // wechselt. Wie der Lade-Splash ein `Stack` in derselben Größe.
            final Widget scoped = AccountDeletionOverlay(child: anchored);
            // Der Lade-Splash liegt über dem Anker-Scope und ändert dessen
            // Bezugsfläche nicht: er ist ein `Stack` in derselben Größe.
            final Duration? hold = launchVeilHold;
            // P40: Schriftgröße „Groß“ aus dem Profil, auf alles darunter.
            return AnnotatedRegion<SystemUiOverlayStyle>(
              // E-110: gilt überall, wo eine Seite nichts Eigenes setzt. Ohne
              // ihn bliebe der Stil des Startbildschirms für die ganze App
              // stehen, helle Symbole auf heller Karte.
              value: Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              // P98: „Bewegung reduzieren“ vom iPhone, auf alles darunter.
              child: AppReducedMotion(
                child: AppTextScale(
                  size: textSize,
                  child: AppWindowTheme(
                    // E-874: zeigt, was die Tastatur gewählt hat.
                    child: FocusRing(
                      child: EscapeIsBack(
                        router: router,
                        child: hold == null
                            ? scoped
                            : LaunchVeil(hold: hold, child: scoped),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          // Die App-Texte kommen aus `core/localization`, nicht von hier.
          // `flutter_localizations` liefert nur die Rahmentexte von Material und
          // Cupertino sowie Datums- und Zahlenformate in der gewählten Sprache.
          locale: Locale(language.code),
          supportedLocales: _supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: FactTheme.light(),
          darkTheme: FactTheme.dark(),
          // P60: Hell oder Dunkel aus dem Profil, am Gerät gespeichert. Ohne
          // Wahl hell, wie die PWA: `storage.jsx:237` liefert `'light'`, wenn
          // `localStorage` leer ist. Dem System folgt die App nicht, die PWA
          // kennt keinen dritten Wert.
          themeMode: switch (theme) {
            ThemeChoice.light => ThemeMode.light,
            ThemeChoice.dark => ThemeMode.dark,
          },
        ),
      ),
    );
  }
}
