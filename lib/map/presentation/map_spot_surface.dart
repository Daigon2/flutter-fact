/// Die Kartenfläche zum Wählen eines Orts (P99): der gebackene Stil der
/// Hauptkarte, ruhiger und mit Namen (P107), ohne Ballons, ohne Drehen und ohne
/// Neigen.
///
/// Warum nicht `MapSurface`: die meldet sich bei der `MapHostRegistry` an und
/// nähme der Hauptkarte darunter den Platz weg, siehe `map_spot_picker.dart`.
library;

import 'dart:async';
import 'dart:math';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_calm_style.dart';
import 'package:fact_app/map/presentation/map_camera_driver.dart';
import 'package:fact_app/map/presentation/map_label_style.dart';
import 'package:fact_app/map/presentation/map_spot_names.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Wie lange eine Fahrt zur nächsten Stelle dauert.
const Duration mapSpotMoveDuration = Duration(milliseconds: 350);

/// Die Karte unter der Nadel von [picker].
class MapSpotSurface extends StatefulWidget {
  /// Erzeugt die Fläche.
  const MapSpotSurface({required this.picker, super.key});

  /// Führt die Karte und erfährt, wo sie steht.
  final MapSpotPicker picker;

  @override
  State<MapSpotSurface> createState() => _MapSpotSurfaceState();
}

class _MapSpotSurfaceState extends State<MapSpotSurface> {
  String? _style;
  (Brightness, String)? _styleOf;
  MapSpotDriver? _driver;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Brightness brightness = Theme.of(context).brightness;
    final String language = Localizations.localeOf(context).languageCode;
    if ((brightness, language) != _styleOf) {
      _styleOf = (brightness, language);
      reportDetached(
        _loadStyle(brightness, language),
        origin: 'map.spot.load_style',
      );
    }
  }

  @override
  void dispose() {
    final MapSpotDriver? driver = _driver;
    if (driver != null) {
      widget.picker.detach(driver);
    }
    super.dispose();
  }

  Future<void> _loadStyle(Brightness brightness, String language) async {
    final String style = calmMapStyle(
      mapStyleWithNames(
        await rootBundle.loadString(factMapStyleAssetFor(brightness)),
        brightness: brightness,
        languageCode: language,
      ),
      brightness: brightness,
    );
    if (mounted && (brightness, language) == _styleOf) {
      setState(() => _style = style);
    }
  }

  /// Läuft im Widget-Test nie, weil ohne Plattformkanal kein Controller
  /// entsteht. Deshalb steht hier nur die Verdrahtung.
  void _onMapCreated(MapLibreMapController controller) {
    final MapSpotDriver driver = _MapLibreSpotDriver(
      MapLibreCameraDriver(controller),
      MapSpotNames.of(controller),
    );
    _driver = driver;
    widget.picker.attach(driver);
  }

  void _onCameraMove(CameraPosition position) =>
      widget.picker.handleMove(mapCameraViewOf(position));

  void _onCameraIdle() => widget.picker.handleIdle();

  /// Ein Tipp holt die Stelle unter die Nadel, für alle, denen genaues
  /// Schieben schwerfällt.
  void _onMapClick(Point<double> point, LatLng coordinates) {
    final MapCameraView view = widget.picker.view;
    reportDetached(
      widget.picker.show(
        MapCameraView(
          center: MapPosition(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          ),
          zoom: view.zoom,
          bearing: 0,
          pitch: 0,
        ),
        animated: !MediaQuery.disableAnimationsOf(context),
      ),
      origin: 'map.spot.tap',
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? style = _style;
    if (style == null) {
      return ColoredBox(color: context.factColors.mapBg);
    }
    final MapCameraView start = widget.picker.view;
    return MapLibreMap(
      styleString: style,
      initialCameraPosition: CameraPosition(
        target: LatLng(start.center.latitude, start.center.longitude),
        zoom: start.zoom,
      ),
      trackCameraPosition: true,
      // Stabile Methodenreferenzen: das Paket liest die Rückrufe genau einmal,
      // siehe `map_surface.dart`.
      onMapCreated: _onMapCreated,
      onCameraMove: _onCameraMove,
      onCameraIdle: _onCameraIdle,
      onMapClick: _onMapClick,
      // Norden bleibt oben, sonst stimmten die Richtungstasten nicht, und von
      // oben gesehen liegt die Nadel genau auf der Mitte.
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      // E-248: unter der Suchleiste, siehe `map_credit_button.dart`.
      attributionButtonPosition: AttributionButtonPosition.topRight,
      attributionButtonMargins: Point<double>(
        mapCreditButtonInset,
        MediaQuery.paddingOf(context).top +
            mapSpotCreditButtonTop(
              MediaQuery.textScalerOf(context).scale(mapSpotFieldTextSize),
            ),
      ),
      minMaxZoomPreference: const MinMaxZoomPreference(null, factMapMaxZoom),
    );
  }
}

class _MapLibreSpotDriver implements MapSpotDriver {
  _MapLibreSpotDriver(this._camera, this._names);

  final MapCameraDriver _camera;
  final MapSpotNames _names;

  @override
  Future<void> show(MapCameraView view, {required bool animated}) => animated
      ? _camera.animate(view, mapSpotMoveDuration)
      : _camera.jump(view);

  @override
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  }) => _names.nameAt(at, languageCode: languageCode, isCurrent: isCurrent);
}
