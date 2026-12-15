/// Das automatische Sammeln: was passiert, wenn man einem Fakt einfach nahe
/// kommt, ohne etwas anzutippen.
///
/// ## Diese Mechanik stand auf keiner Liste
///
/// Gefunden am 02.09.2026 beim Zuschnitt von Schritt 22, aufgenommen als
/// E-68. In `lib/` gab es davon keine Zeile, und `REBUILD_STATUS.md` hatte
/// kein Wort dazu; gesucht wurde nach `autoOpen`, `autoToast`, „automatisch
/// öffnen", „30 Meter" und „20 Meter".
///
/// **Sie verschiebt, was Schritt 20 eigentlich ist.** Der Tipp aus Schritt 20
/// ist nur für die **mittlere** Entfernung nötig, zwischen dem Radius hier und
/// [factProximityRadiusInMeters]. Wer nah genug herangeht, sammelt ohne jede
/// Eingabe, und das Fakt-Blatt öffnet sich als Folge davon.
///
/// ## Der Ablauf in der Quelle, `screen-map.jsx:1471-1489`
///
/// `scanAutoOpenRef` läuft bei **jeder** neuen Ortung (`:2650`) und zusätzlich
/// 600 Millisekunden nachdem ein Blatt geschlossen wurde (`:1544`, mit dem
/// Kommentar „maybe the user is still standing near another fact"). Er sucht
/// den **nächstgelegenen** Fakt, der
///
///  * eine Koordinate hat,
///  * noch nicht gesammelt ist,
///  * in dieser Sitzung noch nicht automatisch ausgelöst wurde,
///  * und höchstens [factAutoCollectRadiusInMeters] entfernt ist,
///
/// merkt ihn in `autoOpenedRef` und ruft `triggerCollect`. Übersprungen wird
/// der ganze Scan, solange ein Fakt-Blatt offen ist (`:1474`) oder eine
/// Sammel-Animation läuft (`:1475`).
///
/// ## Drei Dinge stimmen an der Fundstelle nicht
///
/// Alle drei am 02.09.2026 nachgemessen und nach der Regel aus `CLAUDE.md`
/// getrennt: das **Verhalten** ist die Referenz, ein **gemessener Defekt** ist
/// ein Fund und keine Vorlage.
///
/// 1. **Der Kommentar sagt 30 Meter, der Code prüft 18** (`d <= 18` in
///    `:1483` gegen „when entering 30m" in `:1470`). Gebaut ist das
///    Verhalten, also 18, siehe [factAutoCollectRadiusInMeters].
/// 2. **Der Kommentar sagt „pop a fact's full sheet", der Code sammelt.** Der
///    Unterschied ist keine Wortklauberei: `triggerCollect` ruft
///    `onCollectFact` und bucht damit die Belohnung. Das Blatt ist nur die
///    Folge 1400 Millisekunden später. Wer nur den Kommentar liest, hält
///    diese Mechanik für eine Anzeige; sie ist eine Buchung.
/// 3. **Die 20-Meter-Meldung ist tote Anzeige.** Der Kasten wird gerendert
///    (`:3808-3822`), aber `setAutoToast` wird in der **ganzen** PWA nie
///    aufgerufen; die einzige Fundstelle ist die Deklaration (`:1370`). Sie
///    wird nicht nachgebaut. Was dort stehen soll, ist eine Inhaltsfrage, und
///    erfundener Nutzertext ist nach derselben Linie wie bei E-28 keine
///    Lösung.
///
/// ## Und eine Bauform der Quelle wird ausdrücklich nicht übernommen
///
/// `onCollectFact` beginnt mit `if (!requireAuth()) return;`
/// (`app.jsx:681`). In der Quelle springt einem also beim **Vorbeigehen**
/// eine Anmeldeaufforderung entgegen, ohne dass man etwas angetippt hat. Der
/// Neubau hat für das Sammeln überhaupt keine Anmeldeschranke, und ob es eine
/// geben soll, ist die offene Hälfte von E-68. Die schlechteste der
/// Möglichkeiten ist jedenfalls die der Quelle.
///
/// ## Seit P29: nur beim Ankommen
///
/// Die Regel selbst, mit Radius, Schrittgrenze, Scharfschalten und
/// Vormerkung, steht seit P29 rein in
/// `lib/features/discovery/domain/fact_arrival.dart`; der PWA-Stand mit
/// Fundstellen in `docs/rebuild/p29-ankunft.md`. Diese Datei hält nur noch,
/// was Koordinaten oder Zeit braucht.
library;

import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Wie lange nach dem Schließen des Fakt-Blatts erneut gesucht wird,
/// `setTimeout(..., 600)` in `screen-map.jsx:2450`.
///
/// Der Kommentar dort nennt den Grund: „small delay so the close animation
/// finishes before the next pop". Seit `68566b7` findet diese zweite Suche
/// die Nachbarn des gerade gesammelten Fakts **nicht** mehr, sie sind
/// vorgemerkt (keine Kette, P29). Sie fängt nur noch einen Fakt, an den man
/// herangekommen ist, während das Blatt offen war.
const Duration factAutoCollectRescanDelay = Duration(milliseconds: 600);

/// Die Kandidaten für [FactArrivals.scan] aus den Punkten der
/// Fakt-Überlagerung, mit ihrer Entfernung von [user].
///
/// [isEligible] sagt für eine Kennung, ob sie überhaupt in Frage kommt (noch
/// nicht gesammelt, lesbare Kennung). **Gefragt wird vor dem Rechnen**, wie
/// in der Quelle (`screen-map.jsx:2379-2381` vor `haversine`): der Scan läuft
/// bei jeder Ortung über alle Fakten, und für ausgeschlossene wäre jede
/// Wurzel umsonst.
///
/// Punkte ohne Koordinate gibt es hier nicht; eine [MapOverlayPoint] hat
/// ihre Lage im Typ. Die Reihenfolge bleibt die der Überlagerung, weil bei
/// gleicher Entfernung der frühere gewinnt. Zur Abgrenzung vom Tipp-Radius
/// [factProximityRadiusInMeters] siehe den Kopf dieser Datei.
Iterable<FactArrivalCandidate> arrivalCandidatesOf({
  required MapPosition user,
  required Iterable<MapOverlayPoint> points,
  required bool Function(String factId) isEligible,
}) sync* {
  for (final MapOverlayPoint point in points) {
    if (!isEligible(point.id)) {
      continue;
    }
    yield FactArrivalCandidate(
      factId: point.id,
      distanceInMeters: user.distanceInMetersTo(point.position),
    );
  }
}
