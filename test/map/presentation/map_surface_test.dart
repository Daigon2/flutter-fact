import 'dart:math';

import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/map/presentation/map_camera_host.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../support/recording_diagnostic_sink.dart';

/// Die Kartenfläche als Widget.
///
/// ## Was ein Widget-Test hier **nicht** kann, und das ist der größere Teil
///
/// **Es entsteht nie ein `MapLibreMapController`.** `MapLibreMap.build` gibt
/// eine Plattform-Ansicht zurück (`method_channel_maplibre_gl.dart:133-185`),
/// und ohne Plattformkanal läuft `onPlatformViewCreated` nie; damit erreicht
/// `maplibre_map.dart:390-418` seinen Controller nicht. Folge: `onMapCreated`
/// wird hier **nie** gerufen, der Host bekommt keine Karte, und keine einzige
/// Kamerabewegung ist auf diesem Weg prüfbar.
///
/// Diese Datei sichert deshalb nur zu, was ohne Karte sichtbar ist: die
/// Fläche, die Optionen, mit denen die Karte gemountet wird, und die An- und
/// Abmeldung des Hosts. Alles Weitere prüft `map_camera_host_test.dart` ohne
/// Widget, und die Verdrahtung zum SDK bleibt eine Gerätefrage.
///
/// ## Warum hier Rom steht und nicht München
///
/// **Absichtlich eine andere Stadt und vier andere Zahlen als
/// `MapPage.placeholderCamera`.** Dasselbe Literal hier noch einmal wären
/// zwei Quellen für dieselbe Zahl, und keine davon zugesichert: änderte
/// jemand die Startkamera der App auf Zoom 9, bliebe dieser Test grün,
/// weil er seine eigene Kopie mitbrächte.
///
/// Mit verschiedenen Werten ist sichtbar, dass die Fläche die Kamera **von
/// außen** nimmt und keine eigene erfindet; das zeigt sich nur an Werten,
/// die nirgends sonst im Code stehen.
/// Mehrstädtigkeit ist eine globale Invariante, München ist Startinhalt.
/// Festgenagelt wird `MapPage.placeholderCamera` dort, wo sie hingehört, in
/// `test/features/discovery/presentation/pages/map_page_test.dart`.
const MapCameraView startCamera = MapCameraView(
  center: MapPosition(latitude: 41.9028, longitude: 12.4964),
  zoom: 12.5,
  bearing: 45,
  pitch: 21,
);

MapCameraOneShot skyFall() => const MapCameraOneShot(
  change: MapCameraChange(zoom: 16.5, pitch: 58, bearing: 0),
  motion: MapCameraAnimated(Duration(milliseconds: 1200)),
  origin: MapCameraIntentOrigin.discovery,
);

/// Zählt mit, wie oft `MapSurface` die Größe der Kartenfläche meldet.
///
/// Ohne diesen Zähler wäre „meldet nur bei Änderung" nicht von außen zu
/// unterscheiden: der Endwert von `viewport` ist in beiden Fällen derselbe,
/// ob nun ein- oder zweimal geschrieben wurde. Der Zähler macht die
/// **Häufigkeit** selbst zur Zusicherung.
class CountingViewportHost extends MapCameraHost {
  int viewportReports = 0;

  /// Der zuletzt gemeldete Skalierungsfaktor, oder `null`.
  ///
  /// Gemerkt und nicht nur gezählt: der Host braucht ihn für den Horizont
  /// (`map_camera_horizon.dart`), und ohne diese Zusicherung könnte
  /// `MapSurface` eine 1 durchreichen, ohne dass etwas rot würde.
  double? lastDevicePixelRatio;

  @override
  void handleViewportChange(
    MapViewport viewport, {
    required double devicePixelRatio,
  }) {
    viewportReports++;
    lastDevicePixelRatio = devicePixelRatio;
    super.handleViewportChange(viewport, devicePixelRatio: devicePixelRatio);
  }
}

void main() {
  late RecordingDiagnosticSink sink;
  late ProviderContainer container;

  setUp(() {
    // **Ohne das lädt der Stil ab dem zweiten Test nie.** `rootBundle` ist ein
    // `CachingAssetBundle` und merkt sich das `Future` je Schlüssel. Der erste
    // Test hier stößt den Ladevorgang bewusst an, ohne ihn abzuwarten; das
    // `Future` bleibt in der `FakeAsync`-Zone dieses Tests liegen und wird nie
    // erfüllt. Jeder folgende Test bekäme genau dieses tote `Future` zurück und
    // sähe eine Karte, die ewig lädt.
    rootBundle.clear();
    sink = RecordingDiagnosticSink();
    container = ProviderContainer(
      overrides: [diagnosticSinkProvider.overrideWithValue(sink)],
    );
    addTearDown(container.dispose);
  });

  Future<void> pumpSurface(WidgetTester tester, {Widget? child}) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: child ?? const MapSurface(initialCamera: startCamera),
          ),
        ),
      ),
    );
  }

  testWidgets('zeigt die Kartenfarbe, solange der Stil nicht geladen ist', (
    tester,
  ) async {
    // Ohne `pumpAndSettle`: der Stil kommt aus einem `Future`, und genau
    // dieser Moment ist der Platzhalter.
    await pumpSurface(tester);

    expect(find.byType(MapLibreMap), findsNothing);
    final ColoredBox box = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byType(MapSurface),
        matching: find.byType(ColoredBox),
      ),
    );
    final BuildContext context = tester.element(find.byType(MapSurface));
    expect(box.color, context.factColors.mapBg);
  });

  testWidgets('mountet danach die Karte mit dem gebackenen Stil', (
    tester,
  ) async {
    await pumpSurface(tester);
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    final String baked = await rootBundle.loadString(factMapStyleAsset);
    // Der ganze Stil, nicht ein Pfad: `styleString` nimmt laut eigener Doku
    // auch rohes JSON, und so ist belegt, dass wirklich der gebackene Stil
    // ankommt und nicht der Standardstil des Pakets.
    expect(map.styleString, baked);
    expect(map.styleString, isNot(MapLibreStyles.demo));
  });

  testWidgets('im Dark Mode die gebackene Nachtkarte (P36)', (tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.dark(),
          home: const Scaffold(body: MapSurface(initialCamera: startCamera)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    expect(
      map.styleString,
      await rootBundle.loadString(factMapNightStyleAsset),
    );
    expect(map.onStyleLoadedCallback, isNotNull);
  });

  testWidgets('E-248: der Knopf mit dem Nachweis liegt über der Tab-Leiste und '
      'ganz im Bild', (tester) async {
    Future<MapLibreMap> pumpWith(double bar) async {
      tester.view
        ..devicePixelRatio = 1
        ..padding = FakeViewPadding(bottom: bar);
      addTearDown(tester.view.reset);
      await pumpSurface(tester);
      await tester.pumpAndSettle();
      return tester.widget<MapLibreMap>(find.byType(MapLibreMap));
    }

    MapLibreMap map = await pumpWith(90);
    expect(
      map.attributionButtonPosition,
      AttributionButtonPosition.bottomRight,
    );
    expect(map.attributionButtonMargins, const Point<double>(12, 94));
    // Wächst die Leiste mit der Schrift, geht er mit.
    map = await pumpWith(120);
    expect(map.attributionButtonMargins, const Point<double>(12, 124));
  });

  testWidgets('wechselt den Stil mit dem Theme, ohne die Karte neu zu bauen', (
    tester,
  ) async {
    Future<void> pumpWith(ThemeData theme) => tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme,
          home: const Scaffold(body: MapSurface(initialCamera: startCamera)),
        ),
      ),
    );
    await pumpWith(FactTheme.light());
    await tester.pumpAndSettle();
    final State<StatefulWidget> before = tester.state(find.byType(MapLibreMap));

    await pumpWith(FactTheme.dark());
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    expect(
      map.styleString,
      await rootBundle.loadString(factMapNightStyleAsset),
    );
    expect(
      tester.state(find.byType(MapLibreMap)),
      same(before),
      reason: 'ein neuer Stil, keine neue Karte: Kamera und Host bleiben',
    );
  });

  test('der Stil hängt allein an der Helligkeit des Themes', () {
    expect(factMapStyleAssetFor(Brightness.light), factMapStyleAsset);
    expect(factMapStyleAssetFor(Brightness.dark), factMapNightStyleAsset);
  });

  testWidgets('verlangt Kamerarückmeldung und reicht stabile Rückrufe durch', (
    tester,
  ) async {
    await pumpSurface(tester);
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    // Ohne `trackCameraPosition` gibt es überhaupt keine Kamerarückmeldung:
    // auf Android kehrt `onCameraMove()` sofort zurück, auf iOS liefert
    // `getCamera()` `nil`. Der ganze Host hinge in der Luft.
    expect(map.trackCameraPosition, isTrue);
    expect(map.onCameraMove, isNotNull);
    expect(map.onCameraIdle, isNotNull);
    expect(map.onMapCreated, isNotNull);
  });

  testWidgets('reicht dieselben Rückrufe über einen Neuaufbau hinweg durch', (
    tester,
  ) async {
    // `maplibre_map.dart:406-410` liest die beiden Rückrufe **genau einmal**,
    // bei der Erzeugung des Controllers. Eine beim Bauen erzeugte Closure wäre
    // damit für immer die erste Fassung. Der Test misst die Gleichheit über
    // zwei Aufbauten hinweg, und eine Closure-Literal-Fassung fällt hier
    // sofort durch.
    await pumpSurface(tester);
    await tester.pumpAndSettle();
    final MapLibreMap first = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );

    await tester.pump();
    tester.element(find.byType(MapSurface)).markNeedsBuild();
    await tester.pump();
    final MapLibreMap second = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );

    // Gleichheit und nicht `identical`: Darts Sprachvertrag sagt für zwei
    // Tear-offs derselben Methode desselben Objekts `==` zu, `identical` aber
    // ausdrücklich nicht, und gemessen ist es hier auch nicht identisch. Für
    // die Frage, um die es geht, reicht `==` vollkommen: ein beim Bauen
    // erzeugtes Closure-Literal ist niemals gleich dem des vorigen Aufbaus.
    expect(first.onCameraMove, second.onCameraMove);
    expect(first.onCameraIdle, second.onCameraIdle);
  });

  testWidgets('ein langer Druck kommt beim Host an (P107)', (tester) async {
    await pumpSurface(tester);
    await tester.pumpAndSettle();
    final Future<MapPosition> pressed = container
        .read(mapHostProvider)
        .longPresses
        .first;
    tester.widget<MapLibreMap>(find.byType(MapLibreMap)).onMapLongClick!(
      const Point<double>(1, 2),
      const LatLng(48.1, 11.5),
    );
    expect(await pressed, const MapPosition(latitude: 48.1, longitude: 11.5));
  });

  testWidgets('startet mit der Kamera, die von außen kommt', (tester) async {
    // Mehrstädtigkeit: die Startkamera steht nicht im Karten-Host.
    await pumpSurface(tester);
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    final CameraPosition position = map.initialCameraPosition!;
    expect(position.target.latitude, 41.9028);
    // **Nicht auf den Zahlenwert genau.** `LatLng` normalisiert den Längengrad
    // im Konstruktor mit `(lng + 180) % 360 - 180`
    // (`maplibre_gl_platform_interface 0.26.2`, `lib/src/location.dart:17-20`),
    // und das ist in Gleitkomma nicht verlustfrei: aus 12.4964 wird
    // 12.496399999999994. Der Fehler liegt bei rund 1e-14 Grad, also unter
    // einem Nanometer.
    //
    // **Und er sammelt sich nicht an, obwohl es einen Rückweg gibt.** Der
    // Rückweg ist keineswegs abwesend:
    // `mapCameraViewOf` liest bei **jeder** Kamerabewegung
    // `position.target.latitude/longitude` aus dem SDK, und daraus entstehen
    // `MapPosition`, die bekannte Kamera, das aufgefüllte Ziel und der Anker
    // der Strecken-Totzone. Der Rückweg ist der Normalfall, nicht die
    // Ausnahme. Nichts driftet, weil die Normalisierung nach **einer**
    // Anwendung idempotent ist: gemessen ergeben zwölf Durchläufe von
    // `LatLng(41.9028, v).longitude` genau einen Wert, `f(f(x)) == f(x)`.
    // Der Unterschied ist nicht akademisch: mit einer falschen Begründung im
    // Kopf prüft niemand nach, wenn an `mapCameraViewOf` etwas dazukommt.
    expect(position.target.longitude, closeTo(12.4964, 1e-9));
    expect(position.zoom, 12.5);
    expect(position.bearing, 45);
    // `tilt` beim SDK, `pitch` in der Domäne. Die Umbenennung ist die eine
    // Stelle, an der eine Verwechslung lautlos wäre.
    expect(position.tilt, 21);
  });

  testWidgets('mountet die Karte mit den Optionen der Quelle', (tester) async {
    await pumpSurface(tester);
    await tester.pumpAndSettle();

    final MapLibreMap map = tester.widget<MapLibreMap>(
      find.byType(MapLibreMap),
    );
    // Der native Kompass bleibt aus: die App zeichnet ihren eigenen im
    // Top-Chrome (`screen-map.jsx:3145-3190`), der native läge darunter und
    // wäre ein zweiter Knopf für dieselbe Sache.
    expect(map.compassEnabled, isFalse);
    // `screen-map.jsx:1680`: `maxZoom: 20`. Auf die Felder geprüft und nicht
    // auf ein gleich geschriebenes `const`-Objekt: Dart kanonisiert
    // konstante Ausdrücke, ein Vergleich zweier Literale prüfte am Ende die
    // Gleichheit des Pakets statt den gesetzten Wert.
    expect(map.minMaxZoomPreference.maxZoom, 20);
    expect(map.minMaxZoomPreference.minZoom, isNull);
  });

  testWidgets('misst die Kartenfläche und meldet sie dem Host', (tester) async {
    // Der `LayoutBuilder` misst, **bevor** die Karte überhaupt gemountet ist:
    // `MapLibreMap.onMapCreated` läuft im Widget-Test nie, also wäre ohne
    // diesen Weg `MapHost.viewport` hier für immer `null`.
    final CountingViewportHost host = CountingViewportHost();

    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    await tester.pumpAndSettle();

    final Size size = tester.getSize(find.byType(MapSurface));
    expect(host.viewport, isNotNull);
    // **In Stilpixeln, nicht in Gerätepixeln.** `tester.getSize` liefert
    // logische Pixel, genau das, was ein `LayoutBuilder` hergibt, und genau
    // das, was `MapViewport` nach seinem Kopfkommentar tragen muss.
    expect(host.viewport!.widthInScreenPixels, size.width);
    expect(host.viewport!.heightInScreenPixels, size.height);
  });

  testWidgets('ein ziehender Finger auf der Karte ist die Hand, eine Bewegung '
      'ohne ihn nicht (P121)', (tester) async {
    final MapCameraHost host = MapCameraHost();
    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    await tester.pumpAndSettle();
    host.handleCameraMove(startCamera);
    expect(host.debugUserIsGesturing, isFalse);

    final TestGesture finger = await tester.startGesture(
      tester.getCenter(find.byType(MapSurface)),
    );
    await finger.moveBy(const Offset(0, 60));
    host.handleCameraMove(startCamera);
    expect(host.debugUserIsGesturing, isTrue);

    await finger.up();
    host
      ..handleCameraIdle()
      ..handleCameraMove(startCamera);
    expect(host.debugUserIsGesturing, isFalse);
  });

  testWidgets('meldet den Skalierungsfaktor der Fläche mit', (tester) async {
    // **Der Host braucht ihn, und ohne diese Probe käme eine 1 durch.** Die
    // Projektion antwortet in Geräte-Pixeln, `MapViewport` misst in
    // Stilpixeln, und der Horizont der geneigten Karte braucht beide in einer
    // Formel (D-17, `map_camera_horizon.dart`).
    //
    // **Gesetzt über `tester.view` und nicht über eine eigene
    // `MediaQuery`**: die eigene läge unter der echten und wäre wirkungslos
    // (`REBUILD_STATUS.md`, „Wie Tests hier blind werden“, Muster 11).
    //
    // **Zwei Faktoren statt einem**, damit eine fest eingetragene Zahl nicht
    // durchkommt. 2,625 ist der des Messgeräts.
    addTearDown(tester.view.resetDevicePixelRatio);
    final CountingViewportHost host = CountingViewportHost();

    tester.view.devicePixelRatio = 2.625;
    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    await tester.pumpAndSettle();

    expect(host.lastDevicePixelRatio, 2.625);

    tester.view.devicePixelRatio = 1.5;
    await tester.pumpAndSettle();

    expect(host.lastDevicePixelRatio, 1.5);
  });

  testWidgets('meldet auch dann, wenn sich nur der Skalierungsfaktor ändert', (
    tester,
  ) async {
    // **Der Fall, den der Vergleich in `_reportViewport` sonst verschluckt.**
    // Physische Größe und Faktor ändern sich hier so, dass die **logische**
    // Größe gleich bleibt: 2400 × 1800 bei 3,0 und 1200 × 900 bei 1,5 sind
    // beide 800 × 600 Stilpixel. Der [MapViewport] ist also identisch, und
    // ein Vergleich, der nur ihn prüft, meldet nicht erneut. Der Host bliebe
    // dann auf dem alten Faktor stehen, und der Horizont läge um dessen
    // Verhältnis daneben. Auf dem Gerät ist das der Wechsel auf einen zweiten
    // Bildschirm.
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final CountingViewportHost host = CountingViewportHost();

    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(2400, 1800);
    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    await tester.pumpAndSettle();
    final MapViewport? before = host.viewport;
    expect(host.viewportReports, 1);

    tester.view
      ..devicePixelRatio = 1.5
      ..physicalSize = const Size(1200, 900);
    await tester.pumpAndSettle();

    expect(host.viewport, before, reason: 'dieselbe Fläche in Stilpixeln');
    expect(host.viewportReports, 2);
    expect(host.lastDevicePixelRatio, 1.5);
  });

  testWidgets('meldet die Fläche nur bei einer echten Größenänderung', (
    tester,
  ) async {
    // **Die Mutationsprobe, die diesen Test rechtfertigt:** ohne den
    // Vergleich in `_reportViewport` schriebe jeder harmlose Neuaufbau, etwa
    // durch `setState` beim Laden des Stils, den Host erneut, ohne dass sich
    // sichtbar etwas ändert. Ein Zähler am Host macht genau das beobachtbar.
    final CountingViewportHost host = CountingViewportHost();

    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    await tester.pumpAndSettle();
    expect(host.viewportReports, 1);

    // Ein Neuaufbau ohne jede Größenänderung, wie ihn auch ein `setState`
    // an anderer Stelle im Baum auslösen könnte.
    tester.element(find.byType(MapSurface)).markNeedsBuild();
    await tester.pump();

    expect(
      host.viewportReports,
      1,
      reason: 'die Größe hat sich nicht geändert',
    );
  });

  testWidgets('entsorgt beim Ausbauen den Host samt Kamerastrom', (
    tester,
  ) async {
    // **Ohne den Haken `debugCreateHost` wäre das nicht prüfbar.** Ein
    // fehlendes `_host.dispose()` hat kein sichtbares Verhalten: der
    // `StreamController` des Hosts bliebe einfach für immer offen, je
    // gemounteter Karte einer. Mit einem Host, den der Test selbst mitbringt,
    // wird daraus eine Zusicherung.
    final MapCameraHost host = MapCameraHost();
    bool closed = false;
    host.cameraChanges.listen(null, onDone: () => closed = true);

    await pumpSurface(
      tester,
      child: MapSurface(
        initialCamera: startCamera,
        debugCreateHost: () => host,
      ),
    );
    expect(closed, isFalse, reason: 'solange die Fläche hängt, lebt der Host');

    await pumpSurface(tester, child: const SizedBox.shrink());
    await tester.pump();

    expect(closed, isTrue);
  });

  testWidgets('sagt dem Host, ob Bewegung reduziert ist, auch beim Umschalten '
      '(E-276)', (tester) async {
    final MapCameraHost host = MapCameraHost();
    Future<void> pumpWith({required bool still}) => pumpSurface(
      tester,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: MapSurface(
          initialCamera: startCamera,
          debugCreateHost: () => host,
        ),
      ),
    );
    await pumpWith(still: true);
    expect(host.reducesMotion, isTrue);
    await pumpWith(still: false);
    expect(host.reducesMotion, isFalse);
    await pumpWith(still: true);
    expect(host.reducesMotion, isTrue);
  });

  testWidgets('klinkt seinen Host beim Mounten ein', (tester) async {
    await pumpSurface(tester);

    // Nachgewiesen am Verhalten und nicht an einem Zeiger: die Registry meldet
    // ohne Host `map.host.missing`. Kommt stattdessen die Meldung des Hosts
    // über die fehlende Karte, hat wirklich er die Absicht bekommen.
    container.read(mapHostProvider).submitIntent(skyFall());

    expect(sink.names, <String>[MapCameraHost.droppedEvent]);
  });

  testWidgets('klinkt ihn beim Entsorgen wieder aus', (tester) async {
    await pumpSurface(tester);
    await pumpSurface(tester, child: const SizedBox.shrink());

    container.read(mapHostProvider).submitIntent(skyFall());

    expect(sink.names, <String>[MapHostRegistry.missingHostEvent]);
  });

  test('übersetzt `tilt` des SDK zurück in `pitch` der Domäne', () {
    // **Der Rückweg, und er ist der, der zur Laufzeit dauernd läuft.**
    // `_onCameraMove` ruft ihn bei jeder Kamerabewegung, im Widget-Test aber
    // **nie**: ohne Plattformkanal entsteht kein Controller. Eine
    // Verwechslung von `bearing` und `pitch` wäre hier lautlos und fiele erst
    // am Gerät auf. Deshalb ist er eine reine Funktion mit
    // `@visibleForTesting` und keine private Zeile im `State`.
    final MapCameraView view = mapCameraViewOf(
      const CameraPosition(
        target: LatLng(41.9028, 12.4964),
        zoom: 12.5,
        bearing: 45,
        tilt: 21,
      ),
    );

    expect(view.pitch, 21);
    expect(view.bearing, 45);
    expect(view.zoom, 12.5);
    expect(view.center.latitude, 41.9028);
    expect(view.center.longitude, closeTo(12.4964, 1e-9));
  });

  testWidgets('eine zweite Fläche verdrängt die erste nicht rückwirkend', (
    tester,
  ) async {
    // Die Lehre aus Schritt 11 an ihrem echten Ort: beim Wechsel hängen
    // kurzzeitig beide im Baum. Das `dispose` der alten darf die frische
    // Anmeldung nicht wegräumen.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                Expanded(child: MapSurface(initialCamera: startCamera)),
                Expanded(child: MapSurface(initialCamera: startCamera)),
              ],
            ),
          ),
        ),
      ),
    );
    await pumpSurface(tester);

    container.read(mapHostProvider).submitIntent(skyFall());

    // Die verbliebene Fläche hat den Host, nicht die Registry-Meldung.
    expect(sink.names, <String>[MapCameraHost.droppedEvent]);
  });
}
