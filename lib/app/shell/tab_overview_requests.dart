import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:flutter/foundation.dart' show immutable, mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie oft jeder Tab erneut angetippt wurde, während er schon aktiv war (P32).
///
/// Pendant zum Ereignis `fact-tab-reselect` der PWA (`app.jsx:868-873`). Die
/// Quelle schickt es über `window`, und die Bildschirme hören zu
/// (`screen-wallet.jsx:1744-1754`, `screen-challenge.jsx:2595-2601`). Hier ist
/// es ein Zähler je Tab, und die Routen in `app/routing/app_routes.dart`
/// reichen den Wert des eigenen Tabs als `overviewRequests` an die Seite.
///
/// ## Warum ein Zähler und kein Ereignis
///
/// Ein Zähler ist Zustand, den ein Widget deklarativ bekommt: die Seite
/// vergleicht in `didUpdateWidget` den alten mit dem neuen Wert. Ein
/// Ereignisstrom müsste die Seite abonnieren und wieder abmelden, und ein
/// Tipp, der eintrifft, während der Zweig noch nicht aufgebaut ist, ginge
/// verloren oder käme zu spät an. Ein Zähler kennt diesen Fall nicht: ein
/// neu gebauter Zweig startet mit dem aktuellen Wert und sieht keine
/// Änderung.
///
/// ## Warum die Features die Shell nicht kennen
///
/// `CollectionPage` und `ChallengesPage` bekommen nur eine Zahl. Wer der Seite
/// den Zähler direkt aus diesem Provider lesen ließe, bände ein Feature an
/// `app/shell/`, und eine Seite ohne Shell (Test, späterer Einstieg über einen
/// Deep Link) bräuchte dann einen Provider, der mit ihr nichts zu tun hat.
final tabOverviewRequestsProvider =
    NotifierProvider<TabOverviewRequestsNotifier, TabOverviewRequests>(
      TabOverviewRequestsNotifier.new,
    );

/// Der Zählerstand aller Tabs.
@immutable
final class TabOverviewRequests {
  /// Erzeugt einen Stand. Fehlende Tabs zählen als 0.
  const TabOverviewRequests([this._counts = const <ShellTab, int>{}]);

  final Map<ShellTab, int> _counts;

  /// Wie oft [tab] erneut angetippt wurde.
  int of(ShellTab tab) => _counts[tab] ?? 0;

  /// Derselbe Stand, nur [tab] um eins weiter.
  TabOverviewRequests bumped(ShellTab tab) => TabOverviewRequests(
    Map<ShellTab, int>.unmodifiable(<ShellTab, int>{
      ..._counts,
      tab: of(tab) + 1,
    }),
  );

  @override
  bool operator ==(Object other) =>
      other is TabOverviewRequests && mapEquals(other._counts, _counts);

  @override
  int get hashCode => Object.hashAllUnordered(
    _counts.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Besitzer des Zählerstands. Es schreiben `AppShell` und der Weg vom Creator
/// zu „Meine Geschichten“ (P107).
class TabOverviewRequestsNotifier extends Notifier<TabOverviewRequests> {
  @override
  TabOverviewRequests build() => const TabOverviewRequests();

  /// Der aktive [tab] wurde erneut angetippt.
  void request(ShellTab tab) {
    state = state.bumped(tab);
  }
}
