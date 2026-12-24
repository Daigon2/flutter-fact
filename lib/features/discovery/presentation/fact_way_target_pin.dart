/// Der Zielpin von „Weg zeigen“, P27d (`screen-map.jsx:2657-2675`).
///
/// ## Warum ein eigener Pin und nicht der Ballon des Ziels
///
/// Die Quelle sagt es selbst (`sm:2654-2656`): bei weiten Wegen fasst die
/// Karte die Ballons zu Gruppen zusammen, und der Ballon des Ziels
/// verschwindet darin. Am Ende der Linie stünde dann nichts. Der eigene Pin
/// gehört keiner Gruppe an; der normale Ballon wird so lange ausgeblendet,
/// damit er nicht doppelt dasteht (nativ in `map_page.dart`, lebend in
/// `fact_balloon_overlay.dart`).
///
/// ## Warum ein Flutter-Widget und kein Symbol in der Karte
///
/// Aus demselben Grund, aus dem die nahen Ballons Widgets sind: der Weg über
/// die Projektion steht schon, und ein natives Symbol bräuchte je Kategorie
/// ein eigenes gezeichnetes Bild. Die Quelle setzt den Pin ebenfalls als
/// DOM-Marker über die Karte, nicht in sie, und ohne Zeigerereignisse
/// (`pointer-events:none`, `sm:2664`); hier ist es ein [IgnorePointer].
///
/// **Der Preis ist derselbe wie bei den lebenden Ballons:** der Pin folgt der
/// Kamera mit einer Projektion je Meldung, also einen Umlauf über den
/// Plattformkanal hinterher.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Pin am Ende des Wegs. Muss im selben `Stack` wie die Kartenfläche
/// liegen, siehe `FactBalloonOverlay`.
class FactWayTargetPin extends ConsumerStatefulWidget {
  /// Erzeugt den Pin.
  const FactWayTargetPin({super.key});

  /// Der Schlüssel des gezeichneten Pins, für Tests.
  static const Key pinKey = ValueKey<String>('fact-way-target-pin');

  /// Durchmesser des Kopfs, `width:34px;height:34px` (`sm:2665`).
  static const double headDiameter = 34;

  /// Höhe des Stiels, `height:34px` (`sm:2668`).
  static const double stemHeight = 34;

  /// Breite des Stiels, `width:2px` (`sm:2668`).
  static const double stemWidth = 2;

  /// Das Orange der Ringe und des Stiels, `#E8380D`.
  static const Color ringColor = Color(0xFFE8380D);

  @override
  ConsumerState<FactWayTargetPin> createState() => _FactWayTargetPinState();
}

class _FactWayTargetPinState extends ConsumerState<FactWayTargetPin> {
  StreamSubscription<MapCameraView>? _cameraSubscription;

  /// Wo das Ziel zuletzt auf dem Bildschirm lag, und für welches Ziel.
  ///
  /// Das Ziel gehört dazu: kommt eine Antwort für ein altes Ziel an, nachdem
  /// der Weg gewechselt hat, stünde der Pin sonst kurz an der alten Stelle.
  MapScreenPoint? _at;
  MapPosition? _atFor;

  bool _projectionInFlight = false;
  bool _projectionPending = false;

  @override
  void initState() {
    super.initState();
    // Vor der Kartenfläche im Baum, wie bei den lebenden Ballons.
    _cameraSubscription = ref
        .read(mapHostProvider)
        .cameraChanges
        .listen((_) => _requestProjection());
  }

  @override
  void dispose() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    super.dispose();
  }

  /// Fragt die Bildschirmlage des Ziels an, eine Anfrage auf einmal. Dieselbe
  /// Bauart und dieselbe Begründung wie `FactBalloonOverlay._requestProjection`.
  void _requestProjection() {
    if (_projectionInFlight) {
      _projectionPending = true;
      return;
    }
    final FactWay? way = ref.read(factWayProvider);
    if (way == null) {
      if (_at != null) {
        setState(() {
          _at = null;
          _atFor = null;
        });
      }
      return;
    }
    _projectionInFlight = true;
    final MapHost host = ref.read(mapHostProvider);
    final MapPosition target = way.target;
    reportDetached(
      host
          .projectToScreen(<MapPosition>[target])
          .then((List<MapScreenPoint?> located) {
            if (!mounted) {
              return;
            }
            setState(() {
              _at = located.isEmpty ? null : located.first;
              _atFor = target;
            });
          })
          .whenComplete(() {
            _projectionInFlight = false;
            if (!mounted) {
              return;
            }
            if (_projectionPending) {
              _projectionPending = false;
              _requestProjection();
            }
          }),
      origin: 'discovery.way_target.projection',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ein neuer Weg braucht sofort eine Lage, nicht erst bei der nächsten
    // Kamerabewegung: wer steht, bewegt die Kamera nicht.
    ref.listen<FactWay?>(factWayProvider, (FactWay? previous, FactWay? next) {
      _requestProjection();
    });
    final FactWay? way = ref.watch(factWayProvider);
    final MapScreenPoint? at = _at;
    // Ein gespiegelter Punkt zählt wie keiner, siehe
    // `MapScreenPoint.isInFrontOfCamera`.
    if (way == null ||
        at == null ||
        _atFor != way.target ||
        !at.isInFrontOfCamera) {
      return const SizedBox.shrink();
    }
    // Gerätepixel in logische, siehe `FactBalloonOverlay._balloonAt`.
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    const double height =
        FactWayTargetPin.headDiameter + FactWayTargetPin.stemHeight;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          key: FactWayTargetPin.pinKey,
          // `anchor: 'bottom'` (`sm:2669`): die Spitze des Stiels sitzt auf
          // dem Ziel.
          left:
              at.xInScreenPixels / pixelRatio -
              FactWayTargetPin.headDiameter / 2,
          top: at.yInScreenPixels / pixelRatio - height,
          width: FactWayTargetPin.headDiameter,
          height: height,
          child: IgnorePointer(child: _pin(way)),
        ),
      ],
    );
  }

  /// Kopf und Stiel, `sm:2665-2668`.
  ///
  /// `box-shadow: 0 0 0 3px #fff, 0 0 0 6px #E8380D, 0 3px 12px
  /// rgba(0,0,0,.45)`. In CSS liegt der zuerst genannte Schatten oben, in
  /// Flutter der zuletzt genannte; die Liste steht deshalb umgekehrt.
  Widget _pin(FactWay way) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: FactWayTargetPin.headDiameter,
        height: FactWayTargetPin.headDiameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: way.style.color,
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x73000000),
              offset: Offset(0, 3),
              blurRadius: 12,
            ),
            BoxShadow(color: FactWayTargetPin.ringColor, spreadRadius: 6),
            BoxShadow(color: Color(0xFFFFFFFF), spreadRadius: 3),
          ],
        ),
        child: SymbolIcon(
          way.style.symbol,
          size: FactWayTargetPin.headDiameter * symbolInBalloon,
          colors: way.style.symbolColors,
        ),
      ),
      Container(
        width: FactWayTargetPin.stemWidth,
        height: FactWayTargetPin.stemHeight,
        decoration: const BoxDecoration(
          // `linear-gradient(180deg, #E8380DCC, #E8380D22)`.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xCCE8380D), Color(0x22E8380D)],
          ),
        ),
      ),
    ],
  );
}
