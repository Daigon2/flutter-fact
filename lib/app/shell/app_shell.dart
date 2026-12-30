import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/discover/discover_sheet_situation.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/app/shell/mini_player_slot.dart';
import 'package:fact_app/app/shell/planning_mode.dart';
import 'package:fact_app/app/shell/reading_mode.dart';
import 'package:fact_app/app/shell/shell_anchors.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/app/shell/tab_overview_requests.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_resumed_toast.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_up_toast.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_rank_up_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Rahmen, in dem jede Tab-Seite läuft: Inhalt, Mini-Player-Platz und die
/// schwebende Tab-Leiste.
///
/// Pendant zum Zusammenspiel von `ScreenFrame`, `TabBar` und `MiniPlayer` in
/// `02_Frontend/app/chrome.jsx` und `app.jsx:1292`. Die Gerätekulisse aus
/// `ScreenFrame` (Statusleiste, Home-Indicator, 390x844-Rahmen) fehlt hier
/// absichtlich: sie existiert nur, damit die PWA im Desktop-Browser wie ein
/// Telefon aussieht (`chrome.jsx:143` und `:145` zeigen sie nur, wenn
/// `window.innerWidth > 500`). Auf einem echten Gerät liefert das
/// Betriebssystem beides.
///
/// ## Freiraum unter dem Inhalt
///
/// Die Leiste schwebt über dem Inhalt. Ohne Gegenmaßnahme endet jede Liste
/// unter ihr. Gelöst über `Scaffold.extendBody`: der `Scaffold` misst die Höhe
/// von [bottomNavigationBar] und erhöht das untere `MediaQuery`-Padding des
/// Rumpfes auf genau diesen Wert (`_BodyBuilder` in `material/scaffold.dart`).
///
/// Damit muss keine Seite die Leiste kennen:
///
/// - `ListView`, `GridView` und `CustomScrollView` ohne eigenes `padding`
///   übernehmen das untere `MediaQuery`-Padding von selbst
///   (`BoxScrollView.build`);
/// - `SafeArea` am Seitenende liefert denselben Abstand;
/// - eine Seite mit eigenem `Scaffold` reicht das Padding weiter, weil sie
///   keine eigene `bottomNavigationBar` hat.
///
/// Eine Seite, die trotzdem `padding: EdgeInsets.zero` setzt, hebelt das aus.
/// Das ist die einzige verbleibende Stelle, an der jemand aktiv etwas falsch
/// machen kann, und sie fällt in der Prüfung auf.
class AppShell extends ConsumerWidget {
  /// [navigationShell] kommt von `StatefulShellRoute` und hält je Tab einen
  /// eigenen `Navigator`.
  const AppShell({required this.navigationShell, super.key});

  /// Der Zweig-Umschalter von go_router.
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    assert(
      navigationShell.route.branches.length == ShellTab.values.length,
      'Die Zweige in app/routing/app_routes.dart und die Werte von ShellTab '
      'müssen sich eins zu eins entsprechen. Gefunden: '
      '${navigationShell.route.branches.length} Zweige, '
      '${ShellTab.values.length} Tabs.',
    );

    // P123, E-82: der Lesemodus füllt den Bildschirm. In jedem anderen Reiter
    // stehen die Reiter wieder da.
    final bool reading =
        navigationShell.currentIndex == ShellTab.collection.index &&
        ref.watch(readingModeProvider);

    // P133: beim Planen auf der Karte ebenso, sie braucht den Platz.
    final bool planning =
        navigationShell.currentIndex == ShellTab.map.index &&
        ref.watch(planningModeProvider);

    // P157: ohne „Spielen“ fehlt der Reiter. Sein Zweig bleibt, deshalb gilt
    // `ShellTab.index` weiter als Nummer des Zweigs.
    final bool hasPlay = ref.watch(playIsOnProvider);
    final bool hasDiscover = ref
        .watch(newFeaturesProvider)
        .contains(NewFeature.discover);

    final Widget shell = Scaffold(
      extendBody: true,
      // P21b: „Schnitzeljagd fortgesetzt" liegt über jedem Reiter, wie in
      // der Quelle (`app.jsx:1720-1742`).
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          navigationShell,
          if (hasPlay) const HuntResumedToast(),
          // P62: der Hinweis beim Aufstieg, über jedem Reiter.
          const MedalRankUpToast(),
          // P44b: der Hinweis beim Level-Aufstieg, nach den Medaillen.
          const LevelUpToast(),
        ],
      ),
      // Der Anker zeichnet nichts und ändert nichts am Layout. Er macht die
      // Oberkante dieses Rahmens messbar, damit das Tutorial-Chrome darüber
      // liegen kann, ohne die Höhe der Leiste zu raten. Siehe `ShellAnchors`.
      bottomNavigationBar: AnchorTarget(
        anchorId: ShellAnchors.bottomBar,
        child: reading
            // Der Rand des Geräts bleibt frei, sonst läge der Fuß der
            // Buchseite im Gestenstreifen.
            ? const SafeArea(top: false, child: MiniPlayerSlot())
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const MiniPlayerSlot(),
                  _Sinking(
                    isAway: planning,
                    child: FloatingTabBar(
                      tabs: <ShellTab>[
                        for (final ShellTab tab in ShellTab.values)
                          if (hasPlay || tab != ShellTab.challenges) tab,
                      ],
                      current: ShellTab.values[navigationShell.currentIndex],
                      onSelected: (ShellTab tab) => _select(ref, tab),
                      // P173: Auf der Karte klappt ihr Reiter das Blatt auf,
                      // das hört man ihm sonst nicht an.
                      hints: <ShellTab, String>{
                        if (hasDiscover &&
                            navigationShell.currentIndex ==
                                ShellTab.map.index &&
                            ref.watch(
                              discoverSheetVisibleProvider.select(
                                (SheetStage? stage) => stage != null,
                              ),
                            ))
                          ShellTab.map: ref
                              .watch(appStringsProvider)
                              .text('tab.map.sheetHint'),
                      },
                      // P129d: neue Kommentare an eigenen Geschichten.
                      marked: <ShellTab>{
                        if (ref.watch(storyNewsProvider).isNotEmpty)
                          ShellTab.collection,
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
    // P117, J116: an der Wurzel eines Tabs geht die Zurück-Taste von Android
    // erst zur Karte, dort verlässt sie die App. Seiten im Tab, Stufen des
    // Buchs und alles, was über der Shell liegt, kommen vorher dran:
    // `popRoute` fragt den innersten Navigator zuerst, dieser [PopScope] hängt
    // am äußersten.
    return PopScope<Object?>(
      canPop:
          navigationShell.currentIndex == ShellTab.map.index ||
          defaultTargetPlatform != TargetPlatform.android,
      onPopInvokedWithResult: (bool didPop, _) => _onBack(ref, didPop: didPop),
      child: shell,
    );
  }

  void _onBack(WidgetRef ref, {required bool didPop}) {
    // Auf der Karte ruft auch die Einladung zur Stadt diesen Weg auf; dort ist
    // nichts zu tun.
    if (didPop || navigationShell.currentIndex == ShellTab.map.index) {
      return;
    }
    // Die Meldung zum Löschen des Kontos liegt über allen Routen und wechselt
    // sie selbst.
    if (ref.read(accountDeletionProvider) != AccountDeletionStatus.idle) {
      return;
    }
    navigationShell.goBranch(ShellTab.map.index);
  }

  /// Ob im Stapel von [tab] mehr liegt als seine Wurzel.
  bool _isCovered(ShellTab tab) =>
      navigationShell.route.branches[tab.index].navigatorKey.currentState
          ?.canPop() ??
      false;

  void _select(WidgetRef ref, ShellTab tab) {
    final bool reselect = tab.index == navigationShell.currentIndex;
    // `initialLocation: true` nur beim erneuten Tipp auf den aktiven Tab: dann
    // fällt dessen Stapel auf die Wurzel zurück. Bei einem Wechsel bleibt der
    // Stapel des Ziels stehen, wo der Nutzer ihn verlassen hat. Das ist die
    // Bedingung aus `architecture-overview.md` §11.
    navigationShell.goBranch(tab.index, initialLocation: reselect);
    // E24: der Tipp zeigt „Entdecken“ halb offen. Nur er: Zurück und ein Flug
    // kommen nicht hier vorbei. Liegt nach dem Wechsel noch eine Seite über der
    // Karte, bleibt das Blatt darunter, wie es war: dorthin führt ihr Zurück.
    if (tab == ShellTab.map &&
        (reselect || !_isCovered(tab)) &&
        ref.read(newFeaturesProvider).isOn(NewFeature.discover)) {
      ref.read(discoverSheetStageProvider.notifier).onMapTab();
    }
    if (reselect) {
      // P32, `app.jsx:868-873`: der erneute Tipp führt zur Übersicht. Den
      // Stapel räumt `goBranch` oben, den Zustand **innerhalb** der Wurzelseite
      // (Buchdeckel, Lesemodus, Assistent) räumt die Seite selbst, sobald
      // dieser Zähler steigt. Siehe `docs/rebuild/p32-tabs.md`.
      ref.read(tabOverviewRequestsProvider.notifier).request(tab);
    }
  }
}

/// Fährt [child] nach unten aus dem Bild und gibt dabei seinen Platz frei. Übrig
/// bleibt der Rand des Geräts.
class _Sinking extends StatelessWidget {
  const _Sinking({required this.isAway, required this.child});

  final bool isAway;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double edge = MediaQuery.paddingOf(context).bottom;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isAway ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : MapTopChrome.planningDuration,
      curve: MapTopChrome.planningCurve,
      builder: (BuildContext context, double away, Widget? child) =>
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: edge * away),
            child: away == 1
                ? const SizedBox(width: double.infinity)
                : IgnorePointer(
                    ignoring: isAway,
                    child: ExcludeSemantics(
                      excluding: isAway,
                      child: Align(
                        alignment: Alignment.topCenter,
                        heightFactor: 1 - away,
                        child: Transform.translate(
                          offset: Offset(0, edge * away),
                          child: child,
                        ),
                      ),
                    ),
                  ),
          ),
      child: child,
    );
  }
}
