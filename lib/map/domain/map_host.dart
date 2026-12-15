/// Die veröffentlichte Fassade des Karten-Hosts.
///
/// ## Warum eine Fassade in der Domäne liegt, obwohl das sonst falsch wäre
///
/// Regel 18 des Prüfskripts (`tool/check_architecture.dart:236-240`) macht
/// `map/domain/` zur **einzigen öffentlichen Fläche** des Hosts: ein Feature,
/// das `map/presentation/` oder `map/data/` importiert, wird gemeldet. Es gibt
/// also keinen zweiten Ort, an dem dieser Vertrag stehen könnte.
///
/// **Das ist ausdrücklich nicht das Muster von `AuthRepository`.** Dort liegt
/// der Vertrag in der Domäne, weil die Domäne ihn selbst braucht, um ihre
/// Arbeit zu tun; die Implementierung in `data/` ist die umgekehrte
/// Abhängigkeit (Abhängigkeitsumkehr). Diese Fassade braucht in `map/domain/`
/// **niemand**: keine Funktion dieses Verzeichnisses ruft sie auf. Sie liegt
/// hier allein, weil Regel 18 keinen anderen Platz lässt.
///
/// Wer die beiden verwechselt, zieht die falsche Lehre und legt die nächste
/// Fassade nach `features/tours/domain/`, wo sie nichts zu suchen hat.
///
/// ## Hier steht nur, was ein Feature nicht selbst kann
///
/// Eine Fassade zieht Methoden an. Jede, die dazukommt, macht den Host zu
/// einem Dienstleister für Dinge, die das Feature selbst entscheiden sollte.
/// Der Prüfstein ist eng: kommt hin, was ohne die Karte gar nicht geht, also
/// der Kamerazustand und die Bitte um eine Kamerabewegung. Nicht hin kommt,
/// was ein Feature aus dem Kamerazustand selbst ableiten kann, etwa welche
/// Stadt in der Mitte liegt oder welche Fakten in der Nähe sind. Dieser eine
/// Satz ist der einzige billige Schutz davor.
library;

import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

/// Was ein Feature vom Karten-Host sehen darf.
///
/// `abstract interface class` und nicht `abstract class`: ein versehentliches
/// `extends` geht damit nicht durch, und jeder Fake in einem Test schreibt
/// sichtbar `implements MapHost`.
abstract interface class MapHost {
  /// Wo die Kamera gerade steht, oder `null`, solange keine Karte steht.
  ///
  /// `null` ist der Normalfall beim Start und nicht ein Fehler: die Karte
  /// entsteht erst, wenn das Widget gebaut und das SDK bereit ist.
  MapCameraView? get camera;

  /// Ob die Kamera dem Nutzer gerade folgt: weder verschoben (P26b) noch von
  /// Hand gedreht. `camMode === 'follow'` ohne `manualBearingRef` in
  /// `screen-map.jsx:4738-4749`; davon hängt ab, was der Kompass-Knopf tut.
  bool get followsUser;

  /// Meldet jede Kamerabewegung, sobald die Karte steht.
  ///
  /// [Stream] ist hier die **einzige** erlaubte reaktive Primitive. Ein
  /// `ValueListenable` wäre Flutter, ein Provider wäre Riverpod, und beides
  /// verbietet die Domäne (`tool/check_architecture.dart`, Regel 1 und 2).
  /// `Stream` stammt aus `dart:async` und ist über `dart:core` sichtbar, ein
  /// eigener Import wäre überflüssig.
  ///
  /// Es gibt heute einen Aufrufer dafür, das ist kein Vorrat:
  /// `lib/features/discovery/presentation/pages/map_page.dart:45-52` zeigt den
  /// Stadtnamen aus der **Kartenmitte** an, nicht aus dem GPS. In der Quelle
  /// läuft `detectCity` dafür über zwölf Städte
  /// (`02_Frontend/app/screen-map.jsx:310-322`), und der Kommentar dort sagt
  /// warum: wer nach Rom schiebt, soll „Rom" sehen, ohne etwas auszuwählen.
  /// Mehrstädtigkeit hängt also direkt an diesem Strom.
  ///
  /// **Vor der Anzeige ist dieser Strom auf einen abgeleiteten Wert zu
  /// verdichten.** Er meldet jeden Bewegungsschritt, auf Android und iOS also
  /// bis zu einmal je Bild. Wer ihn direkt in einem Widget beobachtet, baut die
  /// Stadt-Pille bei jedem Schritt neu, obwohl sich der Stadtname beim Schieben
  /// über eine Straße nie ändert. Zu verdichten ist auf das, was angezeigt
  /// wird, also auf die erkannte Stadt, und erst dieser Wert gehört in den
  /// Aufbau der Oberfläche.
  Stream<MapCameraView> get cameraChanges;

  /// Meldet, wenn der Nutzer die Kamera durch **Verschieben** freistellt.
  /// P27e.
  ///
  /// Das Gegenstück zu `map.on('dragstart', ...)` mit `e.originalEvent` in
  /// `screen-map.jsx:2948-2952`, samt dessen Sperre `camModeRef.current ===
  /// 'free'`: gemeldet wird einmal, wenn die Kamera **vorher gefolgt** hat
  /// oder von einer Absicht freigestellt war (die Übersicht von „Weg
  /// zeigen“), und nicht noch einmal, solange sie vom letzten Verschieben
  /// her frei steht. Ein Zoomen mit zwei Fingern ist kein Verschieben, und
  /// die eigene Bewegung des Hosts auch nicht.
  ///
  /// ## Warum das hier steht und nicht aus [cameraChanges] folgt
  ///
  /// Weil `maplibre_gl` die Ursache einer Bewegung wegwirft und nur der Host
  /// weiß, ob er gerade selbst steuert (`MapCameraHost.handleCameraMove`).
  /// Ein Feature, das aus [cameraChanges] und [followsUser] selbst ableitete,
  /// „der Nutzer hat geschoben“, sähe eine Übersicht-Fahrt genauso wie eine
  /// Geste: beide bewegen die Kamera, und in beiden folgt sie danach nicht.
  ///
  /// [Stream] aus demselben Grund wie bei [cameraChanges]. `void`, weil das
  /// Ereignis selbst die ganze Aussage ist; wo die Kamera steht, sagt
  /// [camera].
  Stream<void> get cameraFreedByUser;

  /// Wie groß die Kartenfläche gerade ist, oder `null`, solange sie nicht
  /// gemessen ist.
  ///
  /// `null` ist der Normalfall beim Start, genau wie bei [camera]: die Fläche
  /// entsteht erst mit dem ersten Layout des Kartenwidgets.
  ///
  /// ## Warum das hier steht und nicht in `MediaQuery` des Features
  ///
  /// Die Fläche ist nichts, was ein Feature aus dem Kamerazustand ableiten
  /// kann, und `MediaQuery.size` im Feature wäre die Größe des
  /// **Bildschirms**, nicht die der Kartenfläche. Heute ist beides dieselbe
  /// Zahl, weil die Karte den ganzen Bildschirm füllt; ein Feature, das sich
  /// auf diese stille Gleichsetzung verließe, bräche lautlos, sobald die
  /// Karte einmal nicht mehr den ganzen Bildschirm einnimmt, etwa hinter einem
  /// Sheet. Genau solche stillen Gleichsetzungen sind in diesem Projekt schon
  /// teuer geworden, siehe `REBUILD_STATUS.md`, „Wie Tests hier blind werden".
  ///
  /// In **Stilpixeln**, siehe [MapViewport].
  MapViewport? get viewport;

  /// Gibt eine Absicht ab.
  ///
  /// Bewusst ohne Rückgabewert: der Host entscheidet mit
  /// `decideMapCameraIntent`, ob die Absicht ausgeführt wird, und ein Feature
  /// hat aus dieser Antwort nichts zu folgern. Wer sie doch auswertet, baut
  /// die Kamerahoheit Stück für Stück zurück ins Feature.
  ///
  /// **Offen und hier absichtlich nicht entschieden:** eine Absicht kann
  /// abgegeben werden, **bevor** eine Karte gemountet ist. In Schritt 12
  /// taucht das sofort auf, weil der Sky-Fall am ersten GPS-Fix hängt und
  /// nicht am Kartenwidget (`screen-map.jsx:1743-1747` merkt sich die Funktion
  /// in einem Ref und ruft sie später). Drei Möglichkeiten stehen im Raum: die
  /// Absicht fallen lassen, die letzte aufheben und beim Mounten nachholen,
  /// oder alle aufheben. Die Quelle löst es für ihren einen Fall mit
  /// „aufheben und nachholen", verallgemeinert das aber nicht. Welche Antwort
  /// gilt, gehört in den Schritt, der den Host baut, nicht in diesen Vertrag.
  ///
  /// **Beantwortet in Schritt 12, und zwar mit „fallen lassen":** der Host
  /// verwirft eine Absicht, die vor der Karte eintrifft, und meldet sie als
  /// eigenes Diagnose-Ereignis. Der Sky-Fall, der einzige belegte Fall für
  /// „aufheben und nachholen", entsteht erst in einem späteren Schritt; bis
  /// dahin wäre die Warteschlange Vorrat, den niemand prüft (ADR-002). Die
  /// Begründung und der Auslöser für eine Änderung stehen bei
  /// `MapCameraHost.submitIntent`.
  void submitIntent(MapCameraIntent intent);

  /// Registriert die Bilder, mit denen Punkte gezeichnet werden.
  ///
  /// **Vor [setOverlay] zu rufen, und der Grund ist ein lautloser Ausfall:**
  /// ein Symbol-Layer, dessen `icon-image` auf eine unbekannte Kennung zeigt,
  /// zeichnet gar nichts, ohne Fehler. Der Host meldet eine unbekannte
  /// Kennung deshalb als Diagnose-Ereignis; das ist der einzige Schutz, den
  /// ein Vertrag mit freien Zeichenketten haben kann, siehe [MapOverlayPoint].
  ///
  /// Ein zweiter Aufruf mit derselben [MapOverlayImage.styleId] ersetzt das
  /// Bild. Bereits registrierte Bilder bleiben, bis der Host stirbt: sie
  /// hängen an der Karte, nicht an einer Überlagerung, und dieselben zwölf
  /// Kategorienbilder tragen jede weitere Überlagerung mit.
  void registerOverlayImages(List<MapOverlayImage> images);

  /// Legt [overlay] auf die Karte oder ersetzt eine gleichnamige.
  ///
  /// **Anders als [submitIntent] geht hier nichts verloren.** Eine Absicht ist
  /// ein Ereignis und verfällt, eine Überlagerung ist Zustand: kommt sie an,
  /// bevor die Karte steht, hält der Host sie fest und legt sie auf, sobald es
  /// eine Karte gibt. Die Begründung steht bei [MapOverlay].
  void setOverlay(MapOverlay overlay);

  /// Nimmt die Überlagerung mit der Kennung [overlayId] wieder herunter.
  ///
  /// Eine unbekannte Kennung ist kein Fehler und tut nichts: das Aufräumen
  /// eines Bildschirms, der nie eine Überlagerung gesetzt hat, soll nicht
  /// melden müssen, ob er es getan hat.
  void removeOverlay(String overlayId);

  /// Zeichnet [line] oder ersetzt die Punkte einer gleichnamigen. P27d.
  ///
  /// Dieselbe Zusage wie [setOverlay]: **Zustand, der wartet.** Kommt die
  /// Linie vor der Karte, zeichnet der Host sie beim Binden. Sie liegt
  /// **unter** den Überlagerungen, damit die Ballons über ihren Punkten
  /// stehen, wie die DOM-Marker der Quelle über ihrer Linie.
  ///
  /// Warum das ohne die Karte nicht geht und deshalb hier steht: Quelle und
  /// Ebenen gibt es nur im SDK, und ein Feature darf `lib/map/presentation/`
  /// nicht sehen (Regel 18).
  void setRouteLine(MapRouteLine line);

  /// Nimmt die Linie [lineId] wieder herunter. Unbekannt heißt: nichts tun,
  /// aus demselben Grund wie bei [removeOverlay].
  void removeRouteLine(String lineId);

  /// Meldet jeden Tipp auf eine **Gruppe** einer Überlagerung.
  ///
  /// ## Höchstens ein Ereignis je Tipp, und warum das gilt
  ///
  /// Das Karten-SDK prüft ein kleines Rechteck um die Antippstelle gegen alle
  /// interaktiven Layer, von oben nach unten, und nimmt den **ersten** Treffer
  /// (`maplibre_gl 0.26.2`, Android `MapLibreMapController.java:2123-2135`,
  /// Auswahl `:816-822`; iOS `firstFeatureOnLayers(at:)`,
  /// `MapLibreMapController.swift:1386-1432`, gemessen am 31.08.2026). Ein
  /// Tipp erzeugt also nie zwei Ereignisse, auch dort nicht, wo sich mehrere
  /// Layer einer Gruppe überlappen.
  ///
  /// ## Der Tipp auf einen einzelnen Punkt liegt daneben, nicht hier
  ///
  /// Bis Schritt 20 stand an dieser Stelle, dass es für einen Punkt-Tipp
  /// keinen Empfänger gibt und deshalb keinen Vertrag (ADR-002). **Der
  /// Auslöser ist eingetreten**, und zwar genau der, der hier benannt war:
  /// das Sammel-Erlebnis öffnet einen einzelnen Fakt von der Karte aus.
  /// [pointTaps] ist deshalb ein zweiter Strom neben diesem, kein Feld an
  /// [MapOverlayGroupTap], siehe die Begründung an [MapOverlayPointTap].
  ///
  /// [Stream] aus demselben Grund wie bei [cameraChanges]: die einzige
  /// erlaubte reaktive Primitive in `map/domain/`
  /// (`tool/check_architecture.dart`, Regel 1 und 2).
  Stream<MapOverlayGroupTap> get groupTaps;

  /// Meldet jeden Tipp auf einen **einzelnen Punkt** einer Überlagerung.
  ///
  /// Dieselbe Bauart und dieselbe Zusage wie [groupTaps], einschließlich
  /// „höchstens ein Ereignis je Tipp": das SDK nimmt den ersten getroffenen
  /// Layer, und Gruppen- und Punkt-Layer schließen sich über ihre Filter
  /// ohnehin aus (`groupFilter` gegen `singlePointFilter`).
  ///
  /// ## Was dieser Strom **nicht** meldet
  ///
  /// Einen Tipp auf einen Punkt, der gerade nicht nativ liegt. Wer nahe
  /// Punkte aus der Überlagerung nimmt und als eigene Widgets über die Karte
  /// zeichnet, bekommt deren Tipps auch von seinen Widgets und nicht von
  /// hier. Das ist keine Lücke, sondern die Folge davon, wem der Punkt gerade
  /// gehört; `discovery` tut genau das innerhalb von 150 Metern.
  Stream<MapOverlayPointTap> get pointTaps;

  /// Rechnet [positions] in Bildschirmlagen um, in derselben Reihenfolge.
  ///
  /// ## Warum das hier steht, obwohl der Prüfstein oben eng ist
  ///
  /// Der Klassenkommentar lässt nur herein, „was ohne die Karte gar nicht
  /// geht". Das ist genau dieser Fall: aus einem Breiten- und Längengrad wird
  /// eine Bildschirmlage erst mit Sichtfeld, Kamerahöhe, Neigung und
  /// Blickrichtung, und alle vier gehören dem Host. Ein Feature, das das
  /// selbst rechnete, baute die Kamerahoheit nach.
  ///
  /// Gebraucht wird es, seit die Fakt-Ballons im Sammelradius als
  /// Flutter-Widgets über der Karte liegen statt als Symbole in ihr: ein
  /// Widget braucht eine Bildschirmlage, ein Symbol-Layer nicht.
  ///
  /// ## Die Rückgabe ist elementweise nullfähig, und das ist kein Vorrat
  ///
  /// Die Liste hat immer die Länge von [positions]. Ein Eintrag ist `null`,
  /// wenn dieser Punkt gerade **keine** Bildschirmlage hat. Das ist ein
  /// realer Fall und keine Vorsicht: bei 58 Grad Neigung liegt alles jenseits
  /// des Horizonts hinter der Kamera, und `maplibre_gl 0.26.2` sagt dazu
  /// selbst „Returns null if [latLng] is not currently visible on the map"
  /// (`lib/src/controller.dart:1784`), bei einer Signatur, die
  /// `Future<Point>` und damit **nicht** nullfähig ist (`:1785`). Eines von
  /// beidem stimmt nicht, und welches, entscheidet erst ein Gerät. Wer hier
  /// eine nicht nullfähige Liste verspricht, muss sich im Zweifel eine Lage
  /// ausdenken.
  ///
  /// **Wirft nicht.** Eine gescheiterte Umrechnung kommt als Liste aus lauter
  /// `null` zurück. Der Aufrufer zeichnet dann nichts, und das ist die
  /// richtige Seite: eine Überlagerung, die bei einem Kanalfehler an der
  /// falschen Stelle stehen bleibt, ist schlechter als keine.
  ///
  /// ## Ein Punkt hinter der Kamera hat eine Lage, und sie ist gespiegelt
  ///
  /// Das ist die zweite Aussage dieser Methode, seit D-17 am 31.08.2026
  /// entschieden ist: jeder gelieferte [MapScreenPoint] trägt in
  /// [MapScreenPoint.isInFrontOfCamera] mit, ob seine Lage überhaupt etwas
  /// bedeutet. `null` heißt weiterhin **keine** Lage, `isInFrontOfCamera:
  /// false` heißt „Lage bekannt, aber gespiegelt". Die Trennung ist gewollt und
  /// hat einen Verbraucher, der sie braucht, siehe `map_screen_point.dart`.
  ///
  /// **Die Zahl kommt nicht vom Paket, der Host rechnet sie.** `maplibre_gl
  /// 0.26.2` meldet den Fall nicht: seine eigene Doku behauptet eine
  /// Sichtbarkeitsprüfung, die im Code beider Plattformen fehlt, und Sichtfeld
  /// und Kamerahöhe gibt es nicht heraus. Die Herleitung samt Gerätemessung und
  /// der einen offenen Annahme steht in `map_camera_horizon.dart`.
  ///
  /// **Ein Verbraucher prüft das Feld und rechnet nichts nach.** Wer die
  /// Neigung selbst holte, um dasselbe herzuleiten, baute die Kamerahoheit
  /// nach, und drei Verbraucher täten es dreimal verschieden. Genau dieser
  /// Zustand war der Anlass für D-17.
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions);
}
