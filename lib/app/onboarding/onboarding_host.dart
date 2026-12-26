import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Entscheidet, ob über [child] ein Tutorial liegt.
///
/// Die Bedingung steht in `tutorialDueProvider` (`onboarding_providers.dart`):
/// nicht gesehen, Neuling, keine Sammlung, Karte steht nach dem Sky-Fall.
/// Hier passiert nur, was daraus folgt: das Overlay zeigen und das Ende
/// merken. Spezifikation: `docs/rebuild/p33-tutorial.md`.
///
/// ## Ist die Tour aus, gibt es kein Overlay, aber den `Stack` weiterhin
///
/// Das Overlay verschwindet vollständig aus dem Baum. Ein "unsichtbares"
/// Overlay würde weiter am Hit-Test teilnehmen und Tipps auf die Tab-Leiste
/// verschlucken.
///
/// Der `Stack` selbst bleibt trotzdem stehen, und das ist gemessen: wechselt
/// der Elterntyp je nach Zustand, verwirft Flutter beim Ende der Tour die
/// **ganze Shell** samt der vier Zweig-Navigatoren, und der Nutzer verliert
/// jeden Routenstapel. Gemeldet hat sich das am doppelt angemeldeten Anker
/// in `AnchorRegistry.register`.
///
/// ## Warum das Tutorial keine eigene Route ist
///
/// Es zeigt auf Knöpfe der Tab-Leiste. Läge es außerhalb der Shell, wären
/// deren Anker nicht angemeldet. Deshalb sitzt es in
/// `lib/app/routing/app_routes.dart` um die Shell.
///
/// ## Über der Karte
///
/// Die Quelle zeigt die Tour nur auf der Karte (`app.jsx:1594`). Hier liegt
/// sie über der Shell, beginnt aber erst, wenn `MapPage` meldet, dass die
/// Karte steht, und das meldet sie nur, wenn ihr Zweig vorn liegt. Während
/// die Tour steht, fängt sie jeden Tipp ab, die Leiste ist also nicht
/// bedienbar, wie in der Quelle (`zIndex: 5000`).
class OnboardingHost extends ConsumerWidget {
  /// [child] ist die App, über der das Tutorial liegen kann.
  const OnboardingHost({required this.child, super.key});

  /// Der Basisstil, den das `Material` des Overlays vorgibt.
  ///
  /// **Er steht ausdrücklich da, weil ein `Material` ohne eigenen `textStyle`
  /// `theme.textTheme.bodyMedium` an jeden Text darunter vererbt**, und darin
  /// steckt Materials Geometrie: `fontSize: 14`, `height: 1.43` und, ohne
  /// E-38, auch `letterSpacing: 0.25`. Wer das `Material` nur einzieht, um die
  /// gelbe Doppellinie loszuwerden, holt sich damit genau die Typografie
  /// zurück, die E-38 aus FACT-Text herausgenommen hat. Gemessen am
  /// Tutorial: ohne diese Zeile erbten Schrittanzeige und Knopftexte eine
  /// Zeilenhöhe von 1.43, die `screen-tour.jsx` nirgends angibt.
  ///
  /// **Das ist nicht die einzige Sperre.** Die Zeilenhöhe ist wie die
  /// Laufweite (E-38) aus `ThemeData.typography` heraus, siehe
  /// `FactTheme._withoutTrackingAndLineHeight`. Diese Zeile bleibt trotzdem
  /// stehen, denn sie setzt mit Familie und Gewicht etwas, das aus der Quelle
  /// kommt und nicht aus Material.
  ///
  /// Gesetzt ist deshalb nur, was FACT selbst vorgibt:
  ///
  /// - Familie und Gewicht aus [FactTypography.bodyText], also `body` aus
  ///   `styles.css:113-119`. Heute setzt jeder Text des Overlays beides
  ///   selbst; der Wert ist der Auffangwert für den nächsten, der es nicht
  ///   tut, und er ist derselbe wie in der Quelle.
  /// - **Keine** Zeilenhöhe, **keine** Laufweite, **keine** Schriftgröße.
  ///   Weder `styles.css` noch `screen-tour.jsx` setzen `line-height`
  ///   irgendwo im Vorfahrenpfad des Overlays, der berechnete Wert dort ist
  ///   also `normal`, und das sind die Metriken der Schrift. In Flutter heißt
  ///   das `height: null`.
  ///
  /// ## Warum [TextLeadingDistribution.even] bleibt und nicht mitfällt
  ///
  /// Es kommt zwar aus derselben Material-Geometrie, ist aber kein
  /// Material-Geschmack, sondern das Umbruchmodell der Quelle: CSS verteilt
  /// den Durchschuss aus `line-height` je zur Hälfte über und unter den Text
  /// (Half-Leading, `css-inline-3`), und `even` ist laut Flutters eigener
  /// Dokumentation genau diese Strategie. Flutters Standard `proportional`
  /// verteilt ihn im Verhältnis von Ober- zu Unterlänge und setzt damit die
  /// Grundlinie woanders hin als der Browser.
  ///
  /// Betroffen sind die zwei Texte, die ihre Zeilenhöhe selbst setzen
  /// (Blasentitel 1.18, Blasentext 1.45). Ihre Zeilenkästen sind
  /// in beiden Varianten gleich hoch; nur die Schrift säße darin anders. Der Rest der App rendert ohnehin mit
  /// `even`, weil dort das `Material` des `Scaffold` darüber liegt.
  static final TextStyle overlayTextStyle = FactTypography.bodyText.copyWith(
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Die laufende App.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool due = ref.watch(tutorialDueProvider);

    // Ein Konto mit Fortschritt ist nie Neuling, auch nach Ab- und Anmelden
    // auf diesem Gerät (`app.jsx:928-933`). Nur ein Konto: der erste Fund
    // eines Gasts nähme ihm sonst die Einladung in der nächsten Stadt (P43).
    ref.listen<bool>(accountHasProgressProvider, (bool? previous, bool next) {
      if (next) {
        reportDetached(
          ref.read(tutorialNewcomerProvider.notifier).end(),
          origin: 'app.onboarding.newcomer_end',
        );
      }
    });

    // Wer etwas gesammelt hat, braucht die Tour nicht mehr, auch als Gast.
    // `tutorialDueProvider` hält sie dann schon zurück; hier wird es gemerkt,
    // damit ein späteres Abmelden mit leerer Gast-Sammlung die Tour nicht doch
    // noch öffnet.
    ref.listen<int>(
      collectedFactsProvider.select((List<FactId> facts) => facts.length),
      (int? previous, int next) {
        if (next == 0) {
          return;
        }
        reportDetached(
          ref.read(tutorialShownProvider.notifier).markSeen(),
          origin: 'app.onboarding.tour_shown',
        );
      },
    );

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        if (due)
          // `Material` mit `transparency`, und das ist keine Kosmetik: ohne
          // einen `Material`-Vorfahren zeichnet Flutter unter **jeden** Text
          // die gelbe Doppellinie, mit der es fehlenden Textstil meldet. Der
          // `child` daneben bringt sein eigenes über sein `Scaffold` mit, das
          // Geschwisterkind im `Stack` erbt davon nichts.
          //
          // Auf dem Emulator gesehen, nicht im Test: kaum ein Test prüft
          // `TextStyle.decoration`. `tutorial_overlay_test.dart` hält es fest.
          //
          // `transparency` und nicht `canvas`: die Ebene soll keine Fläche
          // malen, der Verdunkler des Overlays macht das selbst und wäre sonst
          // doppelt.
          //
          // Und der Basisstil ausdrücklich, damit dieses `Material` die
          // Schrift der Quelle weiterreicht statt Materials eigener. Die
          // Begründung samt Messung steht bei [overlayTextStyle].
          Material(
            type: MaterialType.transparency,
            textStyle: overlayTextStyle,
            child: TutorialOverlay(
              // P157: ohne „Spielen“ zeigt kein Schritt auf den Reiter.
              steps: TutorialSteps.forSwitcher(
                switcherVisible: MapMode.switcherVisible,
                playVisible: ref.watch(playIsOnProvider),
              ),
              // Der Zustand liegt im Provider und nicht im Overlay: verschwinden
              // soll es, weil die Merkung gesetzt ist, nicht weil es sich selbst
              // ausblendet. Sonst gäbe es zwei Wahrheiten darüber, ob das Tutorial
              // erledigt ist.
              //
              // `reportDetached` und nicht `unawaited`, weil ENG-FLUTTER §7 zum
              // Helfer auch eine Fehlermeldung verlangt: scheitert das Speichern,
              // ist der Zustand im Speicher richtig und auf der Platte falsch, und
              // ohne Meldung merkt das niemand bis zum nächsten Start.
              onFinished: () {
                // Erst die Merkung, dann das Wiederholen: andersherum stünde
                // die Tour eines Neulings für einen Aufruf noch einmal an.
                reportDetached(
                  ref.read(tutorialShownProvider.notifier).markSeen(),
                  origin: 'app.onboarding.tour_shown',
                );
                ref.read(tutorialReplayProvider.notifier).finish();
              },
            ),
          ),
      ],
    );
  }
}
