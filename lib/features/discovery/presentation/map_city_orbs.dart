/// Eine Kugel je Stadt, wenn die Karte weit herausgezoomt ist (P65).
///
/// Quelle: `makeCityClusterEl` (`screen-map.jsx:3090-3118`) und
/// `buildCityClusters` mit `updateCityClusterVisibility` (`:3641-3675`).
/// Unter Zoom 11 verschwinden die Ballons (`factOverlayMinZoom`), und an ihrer
/// Stelle steht je Stadt eine orangefarbene Kugel mit der Zahl ihrer
/// Geschichten und darunter Flagge und Name. Ein Tipp fliegt hin.
///
/// ## Was hier anders ist als in der Quelle, und warum
///
/// - **Die Städte kommen vom Server**, nicht aus der fest verdrahteten Liste
///   `PILOT_CITIES` (`:341-353`). Die Quelle zählt jeden Fakt zur nächsten
///   Stadt aus `CITIES` ohne Entfernungsgrenze (`mapNearestCity`, `:356`),
///   zeichnet aber nur Pilotstädte; Geschichten einer Stadt außerhalb der
///   Liste zählen dort bei einer fremden Stadt mit oder fallen weg. Hier
///   zählt `cityStoryCountsProvider` jeden Fakt bei der Stadt, zu der er
///   gehört, dieselbe Zahl wie im Städte-Blatt (P42).
/// - **Der Flug lässt die Kamera frei.** Die Quelle ruft nur `flyTo`
///   (`:3664-3667`) und setzt `camMode` nicht auf `free`; folgt die Kamera
///   gerade dem Nutzer, holt die nächste Ortung sie aus der fremden Stadt
///   zurück. Das Städte-Blatt derselben Quelle macht es richtig
///   (`mapFlyToCity`, `:4707-4714`), und genau diesen Flug nimmt die Kugel
///   hier auch, mit seinem Zoom 14,5 statt 15 und ohne die Neigung 60.
/// - **„Bewegung reduzieren“ hält die Kugel still.** Die Quelle lässt
///   `clusterBob` immer laufen.
/// - **Ein Vorlesetext** mit Stadt, Zahl und Ziel; die Quelle hat keinen.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab diesem Zoom sind die Kugeln weg, `z < 11` (`:3644`). Dieselbe Grenze,
/// unter der die Ballons verschwinden; zwei Zahlen könnten eine Lücke lassen,
/// in der weder Kugel noch Ballon zu sehen ist.
const double cityOrbMaxZoom = factOverlayMinZoom;

/// Ob bei [zoom] Kugeln stehen.
bool cityOrbsShownAt(double zoom) => zoom < cityOrbMaxZoom;

/// Durchmesser und Schriftgröße der Kugel, `:3095-3096`.
({double diameter, double fontSize}) cityOrbSizeFor(int count) => count >= 200
    ? (diameter: 64, fontSize: 22)
    : count >= 100
    ? (diameter: 58, fontSize: 20)
    : (diameter: 50, fontSize: 18);

/// Eine Kugel: wo, wie viele, wie die Stadt heißt.
@immutable
final class CityOrb {
  /// Erzeugt eine Kugel.
  const CityOrb({
    required this.slug,
    required this.name,
    required this.flag,
    required this.count,
    required this.position,
  });

  /// Der feste Schlüssel der Stadt.
  final String slug;

  /// Der Name in der Sprache der App.
  final String name;

  /// Die Flagge des Landes, `null` ohne Ländercode.
  final String? flag;

  /// Wie viele Geschichten die Stadt hat, mindestens 1.
  final int count;

  /// Der Mittelpunkt der Stadt.
  final MapPosition position;
}

/// Die Kugeln zu den Einträgen des Städte-Blatts: nur Städte mit Mittelpunkt
/// und mindestens einer Geschichte (`if (!count) return`, `:3660`). Ohne
/// bekannte Zahl keine Kugel, denn sie zeigt genau diese Zahl.
List<CityOrb> cityOrbsOf(
  Iterable<CityOverviewEntry> entries, {
  required String languageCode,
}) => <CityOrb>[
  for (final CityOverviewEntry entry in entries)
    if ((entry.storyCount ?? 0) > 0)
      if (entry.city.center case final CityPoint center)
        CityOrb(
          slug: entry.city.slug,
          name: entry.city.nameIn(languageCode),
          flag: countryFlagOf(entry.city.countryCode),
          count: entry.storyCount!,
          position: MapPosition(
            latitude: center.latitude,
            longitude: center.longitude,
          ),
        ),
];

/// Die Kugeln über der Karte. Muss im selben `Stack` wie die Kartenfläche
/// liegen, siehe `FactBalloonOverlay`.
class MapCityOrbs extends ConsumerStatefulWidget {
  /// Erzeugt die Kugeln.
  const MapCityOrbs({super.key});

  @override
  ConsumerState<MapCityOrbs> createState() => _MapCityOrbsState();
}

class _MapCityOrbsState extends ConsumerState<MapCityOrbs>
    with SingleTickerProviderStateMixin {
  StreamSubscription<MapCameraView>? _cameraSubscription;

  /// `clusterBob 2.4s ease-in-out infinite`: 1 → 1,04 → 1.
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  late final Animation<double> _bobScale = Tween<double>(
    begin: 1,
    end: 1.04,
  ).animate(CurvedAnimation(parent: _bob, curve: Curves.easeInOut));

  bool _shown = false;

  /// Die gezeichneten Kugeln mit ihrer Lage, in Gerätepixeln.
  List<(CityOrb, MapScreenPoint)> _placed = const <(CityOrb, MapScreenPoint)>[];

  bool _projectionInFlight = false;
  bool _projectionPending = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    // Nur der Strom, nicht `MapHost.camera`: ohne Karte meldet die Registry
    // jeden Zugriff darauf als Fehler, und die Kugeln entstehen mit der
    // Kartenfläche, also vor ihrer ersten Kamerameldung.
    _cameraSubscription = ref
        .read(mapHostProvider)
        .cameraChanges
        .listen(_onCamera);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncBob();
  }

  @override
  void dispose() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    _bob.dispose();
    super.dispose();
  }

  void _onCamera(MapCameraView view) {
    final bool shown = cityOrbsShownAt(view.zoom);
    // Der Strom endet in `dispose`, ein Aufruf kommt also nur montiert an.
    if (!shown) {
      if (_shown) {
        setState(() {
          _shown = false;
          _placed = const <(CityOrb, MapScreenPoint)>[];
        });
        _syncBob();
      }
      return;
    }
    if (!_shown) {
      // Neu aufbauen, damit `build` die Städteliste abonniert: kommt sie
      // erst nach dem Herauszoomen an, stünden sonst nie Kugeln da.
      setState(() => _shown = true);
    }
    _requestProjection();
  }

  /// Läuft nur, solange Kugeln zu sehen sind und Bewegung erlaubt ist.
  void _syncBob() {
    final bool run = !_reduceMotion && _placed.isNotEmpty;
    if (run && !_bob.isAnimating) {
      unawaited(_bob.repeat(reverse: true));
    } else if (!run && _bob.isAnimating) {
      _bob
        ..stop()
        ..value = 0;
    }
  }

  List<CityOrb> _orbs() => cityOrbsOf(
    ref.read(cityOverviewProvider).value ?? const <CityOverviewEntry>[],
    languageCode: ref.read(appLanguageProvider).code,
  );

  /// Eine Anfrage auf einmal, dieselbe Bauart wie `FactWayTargetPin`.
  void _requestProjection() {
    if (_projectionInFlight) {
      _projectionPending = true;
      return;
    }
    if (!_shown) {
      return;
    }
    final List<CityOrb> orbs = _orbs();
    if (orbs.isEmpty) {
      if (_placed.isNotEmpty) {
        setState(() => _placed = const <(CityOrb, MapScreenPoint)>[]);
        _syncBob();
      }
      return;
    }
    _projectionInFlight = true;
    reportDetached(
      ref
          .read(mapHostProvider)
          .projectToScreen(<MapPosition>[
            for (final CityOrb orb in orbs) orb.position,
          ])
          .then((List<MapScreenPoint?> located) {
            if (!mounted || !_shown) {
              return;
            }
            setState(() {
              _placed = <(CityOrb, MapScreenPoint)>[
                for (int i = 0; i < orbs.length && i < located.length; i++)
                  if (located[i] case final MapScreenPoint at
                      when at.isInFrontOfCamera)
                    (orbs[i], at),
              ];
            });
            _syncBob();
          })
          .whenComplete(() {
            _projectionInFlight = false;
            if (mounted && _projectionPending) {
              _projectionPending = false;
              _requestProjection();
            }
          }),
      origin: 'discovery.city_orbs.projection',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) {
      // Über Zoom 11 wird die Städteliste nicht einmal angefragt.
      return const SizedBox.shrink();
    }
    // Neue Zahlen oder eine andere Sprache: neu setzen.
    ref
      ..listen(cityOverviewProvider, (_, _) => _requestProjection())
      ..listen(appLanguageProvider, (_, _) => _requestProjection());
    if (_placed.isEmpty) {
      return const SizedBox.shrink();
    }
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final MapFlightRequestNotifier flights = ref.read(
      mapFlightRequestProvider.notifier,
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        for (final (CityOrb orb, MapScreenPoint at) in _placed)
          Positioned(
            left: at.xInScreenPixels / pixelRatio,
            top: at.yInScreenPixels / pixelRatio,
            // `anchor: 'center'` (`:3669`): die Mitte des ganzen Elements,
            // Kugel und Schild, sitzt auf der Stadt.
            child: FractionalTranslation(
              translation: const Offset(-0.5, -0.5),
              child: CityOrbView(
                key: ValueKey<String>('city-orb-${orb.slug}'),
                orb: orb,
                scale: _bobScale,
                onTap: () => flights.toPlace(orb.position),
              ),
            ),
          ),
      ],
    );
  }
}

/// Eine Kugel mit Namensschild, `makeCityClusterEl` (`:3090-3118`).
class CityOrbView extends ConsumerWidget {
  /// Erzeugt die Ansicht.
  const CityOrbView({
    required this.orb,
    required this.scale,
    required this.onTap,
    super.key,
  });

  /// Was gezeigt wird.
  final CityOrb orb;

  /// Das Atmen der Kugel, nur der Kugel und nicht des Schilds.
  final Animation<double> scale;

  /// Der Tipp, fliegt in die Stadt.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ({double diameter, double fontSize}) size = cityOrbSizeFor(orb.count);
    final String stories = ref
        .watch(appStringsProvider)
        .plural('map.cities.count', orb.count);
    final String label = ref
        .watch(appStringsProvider)
        .text(
          'map.cityOrb.aria',
          params: <String, String>{'city': orb.name, 'stories': stories},
        );
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: label,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ScaleTransition(
              scale: scale,
              child: Container(
                width: size.diameter,
                height: size.diameter,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    // `circle at 35% 30%`; ohne Größenangabe reicht ein Kreis
                    // bis zur fernsten Ecke, hier rund 0,9 des Durchmessers.
                    center: Alignment(-0.3, -0.4),
                    radius: 0.9,
                    colors: FactMapColors.cityOrbGradient,
                    stops: FactMapColors.cityOrbStops,
                  ),
                  border: Border.fromBorderSide(
                    BorderSide(color: FactMapColors.cityOrbBorder, width: 4),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: FactMapColors.cityOrbShadow,
                      offset: Offset(0, 3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Text(
                  '${orb.count}',
                  style: TextStyle(
                    fontFamily: FactFont.display,
                    fontWeight: FontWeight.w900,
                    fontSize: size.fontSize,
                    height: 1,
                    color: FactMapColors.cityOrbCount,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            DecoratedBox(
              decoration: BoxDecoration(
                color: FactMapColors.cityOrbLabelBackground,
                borderRadius: BorderRadius.circular(999),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: FactMapColors.cityOrbLabelShadow,
                    offset: Offset(0, 2),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                child: Text(
                  // `${flag || ''} ${name}`; ohne Flagge kein führendes
                  // Leerzeichen.
                  <String?>[orb.flag, orb.name].nonNulls.join(' '),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontFamily: FactFont.display,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    color: FactMapColors.cityOrbLabelText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
