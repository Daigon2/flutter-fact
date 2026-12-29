import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';

/// Die Ankerkennungen des Kartenbildschirms.
///
/// ## Warum die Kennungen hier stehen und nicht in `core/anchors/`
///
/// E-27 (`REBUILD_STATUS.md`) trennt beides: `core/anchors/` besitzt den
/// Mechanismus, die Kennungen gehören der Oberfläche, die das Widget zeichnet.
/// Eine Datei `lib/core/anchors/anchor_ids.dart` mit `coins` und `compass`
/// darin käme durch Regel 11 des Prüfskripts, weil `_checkCoreConcepts` in
/// `tool/check_architecture.dart` nur den Pfad zerlegt und den Inhalt nie
/// ansieht, und würde trotzdem genau das verletzen, was E-27 verhindern soll.
///
/// ## Ein Anker gehört der Oberfläche, nicht den Daten darin
///
/// Das ist die Regel, an der [coins] hängt. Coins sind laut
/// `lib/features/README.md` fachlich Sache von `progression`. Der Anker steht
/// trotzdem hier, weil ihn der **Kartenbildschirm** zeichnet
/// (`02_Frontend/app/screen-map.jsx:708`). Anders herum bräuchte ein
/// Leuchtring einen feature-übergreifenden Vertrag darüber, wo eine fremde
/// Oberfläche gerade ihre Zahl hinlegt, und das ist ein Vertrag, den niemand
/// haben will.
///
/// ## Alle Anker sind gebaut
///
/// [coins], [modeFactFinder], [modeTour] und [compass] melden sich über
/// `AnchorTarget` im Top-Chrome des Kartenbildschirms an
/// (`presentation/widgets/map_top_chrome.dart`). [balloon] meldet sich
/// ebenso an (`discovery_balloon_anchor.dart`), nur eben nicht über ein
/// sichtbares Hüllwidget, sondern über ein unsichtbares `AnchorTarget` an der
/// Stelle, die dieselbe Auswahlregel wie die Quelle berechnet. Die Figur meldet
/// [userMarker] an (`UserMarkerOverlay.anchorId`, gesetzt in
/// `app_routes.dart`).
///
/// **Drei Anker sind nur zeitweise da**, und das ist kein Fehler: die Figur
/// nur mit Ortung, [balloon] und [balloonPlaceholder] immer abwechselnd. Wer
/// sie abfragt, fragt vorher `AnchorRegistry.isRegistered`, wie das
/// Tutorial. In [knownMissing] stehen sie nicht, weil sie gebaut sind.
abstract final class DiscoveryAnchors {
  /// Ein Fakt-Ballon auf der Karte.
  ///
  /// Sonderfall in der Quelle: Ballons tragen kein `data-tour-anchor`, die PWA
  /// sucht stattdessen den MapLibre-Marker, der der Rahmenmitte am nächsten
  /// liegt, und nimmt bei Fehlanzeige ein festes Ersatzrechteck
  /// (`screen-tour.jsx:193-222`, selbst nachgezählt, siehe
  /// `discovery_balloon_anchor.dart`). Für die App heißt das: [balloon] wird
  /// von keinem sichtbaren Hüllwidget angemeldet, sondern von
  /// `DiscoveryBalloonAnchor`, das dieselbe Auswahlregel nachbildet und ein
  /// unsichtbares `AnchorTarget` an die berechnete Stelle setzt.
  static const AnchorId balloon = AnchorId('balloon');

  /// Das Ersatzrechteck für [balloon], solange kein echter Ballon im Bild
  /// steht (P33).
  ///
  /// `DiscoveryBalloonAnchor` meldet seine Stelle unter [balloon] an, wenn
  /// ein echter Ballon dort steht, und unter dieser Kennung, wenn es nur das
  /// Ersatzrechteck ist. So weiß das Tutorial, ob es einen Muster-Ballon in
  /// den Kreis malen muss (`7ec853f`: „Im Ballon-Schritt liegt immer ein
  /// Ballon im Kreis“). Die PWA hat dafür keine Kennung; sie fragt den DOM.
  static const AnchorId balloonPlaceholder = AnchorId('balloon-placeholder');

  /// Der eigene Avatar-Marker.
  ///
  /// Ebenfalls ein Sonderfall der Quelle: identifiziert über die innere
  /// CSS-Klasse `.arrow-shell` statt über ein Attribut
  /// (`screen-tour.jsx:226-242`).
  static const AnchorId userMarker = AnchorId('user-marker');

  /// Die Coin-Anzeige, `screen-map.jsx:708`.
  static const AnchorId coins = AnchorId('coins');

  /// Der Knopf "Fact Finder" im Modus-Umschalter, `screen-map.jsx:3216-3217`.
  ///
  /// Das Tutorial fragt ihn **nicht** ab. Er wird trotzdem angemeldet, aus
  /// demselben Grund wie die vier Tab-Anker in `ShellTab`: der Umschalter
  /// zeichnet beide Knöpfe gleich, und eine Ausnahme für einen von zweien wäre
  /// eine Sonderregel ohne Nutzen.
  static const AnchorId modeFactFinder = AnchorId('mode-fact-finder');

  /// Der Knopf "Tour" im Modus-Umschalter.
  ///
  /// Die Quelle baut den Namen aus der Knopfkennung zusammen,
  /// `'mode-' + modeBtn.id` (`screen-map.jsx:3217`). Gemeint ist der obere
  /// Umschalter des Kartenbildschirms, **nicht** `ModeBar` aus
  /// `chrome.jsx:150-207`; die Unterscheidung steht in `map_mode.dart`.
  static const AnchorId modeTour = AnchorId('mode-tour');

  /// Der Kompass-Knopf, `screen-map.jsx:3154`.
  static const AnchorId compass = AnchorId('compass');

  /// Was unten auf der Karte steht: Pille, Karte oder Hinweis. An dieser und
  /// den nächsten Kennungen messen der Kreis der Tagesgeschichte (P134) und der
  /// Kartennachweis (E-754) ihren Platz, siehe `map_neighbours.dart`. Das
  /// Tutorial fragt sie nicht ab, sie fehlen also in [values], und sie sind nur
  /// da, solange etwas zu sehen ist.
  static const AnchorId bottomCard = AnchorId('bottom-card');

  /// Die Pille der Schnitzeljagd oder der Runde mit Freunden, siehe
  /// [bottomCard]. Angemeldet auch leer, dann ist sie null hoch.
  static const AnchorId gameCard = AnchorId('game-card');

  /// Karte oder Blatt eines laufenden Rundgangs, siehe [bottomCard].
  static const AnchorId tourCard = AnchorId('tour-card');

  /// Der Kreis der Tagesgeschichte, siehe [bottomCard].
  static const AnchorId dailyCircle = AnchorId('daily-circle');

  /// Der Name der Stadt oben, siehe [bottomCard].
  static const AnchorId city = AnchorId('city');

  /// Der sichtbare Kartennachweis, Text oder „i“, siehe [bottomCard].
  static const AnchorId mapCredit = AnchorId('map-credit');

  /// Die Standort-Anzeige oben, siehe [bottomCard].
  static const AnchorId locationStatus = AnchorId('location-status');

  /// Die Frage nach dem Standort unten, siehe [bottomCard].
  static const AnchorId locationQuestion = AnchorId('location-question');

  /// Die Fläche des Blatts „Entdecken“ (P173), siehe [bottomCard].
  static const AnchorId sheet = AnchorId('discover-sheet');

  /// Seine Pille in der Stufe „klein“, siehe [bottomCard].
  static const AnchorId sheetPill = AnchorId('discover-sheet-pill');

  /// Alle Kennungen, die auch das Tutorial kennt.
  ///
  /// Die Reihenfolge folgt der des Tutorials (`screen-tour.jsx:140-169`);
  /// [modeFactFinder] steht dort nicht und ist deshalb vor seinem Nachbarn
  /// [modeTour] eingeschoben, wo der Umschalter ihn zeichnet.
  static const List<AnchorId> values = <AnchorId>[
    balloon,
    balloonPlaceholder,
    userMarker,
    coins,
    modeFactFinder,
    modeTour,
    compass,
  ];

  /// Anker, die es heute bekanntermaßen noch nicht gibt.
  ///
  /// Diese Menge geht an den `AnchorScope` in `lib/app/app.dart` und wirkt
  /// ausschließlich in Debug-`assert`s. Sie trennt den harmlosen Fall
  /// ("Widget noch nicht gebaut") vom teuren ("Kennung vertippt"), die im
  /// Ergebnis beide gleich aussehen, nämlich als `null` aus
  /// `AnchorRegistry.rectOf`.
  ///
  /// Heute sind das nur die beiden Knöpfe des Modus-Umschalters, solange er
  /// aus ist (J6, `MapMode.switcherVisible`). Ist er an, fallen sie heraus,
  /// und ein fehlender Knopf schlägt wieder an. Das Tutorial fragt sie in v1
  /// nicht ab; Schritt 3 zeigt dann auf den Spielen-Tab (P33).
  ///
  /// [userMarker] und [balloon] stehen nicht hier: beide sind gebaut, aber nur
  /// zeitweise angemeldet; siehe den Kopf dieser Klasse.
  ///
  /// [coins] und [compass] stehen ebenfalls nicht hier. Löst einer von ihnen
  /// nicht auf, schlägt der `assert` in
  /// `AnchorRegistry.rectOf` an, und genau das ist gewollt.
  ///
  /// `final` und nicht `const`: eine konstante Menge darf keine Elemente
  /// enthalten, die `==` überschreiben (`const_set_element_not_primitive_
  /// equality`), und genau das tut [AnchorId]. `Set.unmodifiable` ersetzt die
  /// verlorene Unveränderlichkeit.
  static final Set<AnchorId> knownMissing = Set<AnchorId>.unmodifiable(
    <AnchorId>[
      if (!MapMode.switcherVisible) ...<AnchorId>[modeFactFinder, modeTour],
    ],
  );
}
