import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:flutter/material.dart';

/// Die kleine Karte auf dem Weg: der Ort in der Mitte, der Nachweis darunter.
///
/// Sie steht still. Die Nadel liegt fest über der Mitte und zeigte nach einem
/// Wischen auf den falschen Ort. Wer sich umsehen will, öffnet die Karten-App.
/// Wie die Karte beim Erstellen einer Geschichte hängt sie nicht an der
/// Hauptkarte.
class RallyStationMap extends StatefulWidget {
  /// Erzeugt die Karte zu [point].
  const RallyStationMap({required this.point, super.key});

  /// Die Höhe wie im Prototyp (`rally-play.jsx:1494`).
  static const double height = 250;

  /// So nah, dass man die Straße erkennt.
  static const double zoom = 16;

  /// Der Ort.
  final RoundPoint point;

  @override
  State<RallyStationMap> createState() => _RallyStationMapState();
}

class _RallyStationMapState extends State<RallyStationMap> {
  late final MapSpotPicker _picker = MapSpotPicker(
    MapCameraView(
      center: positionOf(widget.point),
      zoom: RallyStationMap.zoom,
      bearing: 0,
      pitch: 0,
    ),
  );

  @override
  Widget build(BuildContext context) {
    const double pin = 44;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ort und Entfernung stehen darüber als Text.
        ExcludeSemantics(
          child: IgnorePointer(
            child: SizedBox(
              height: RallyStationMap.height,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Positioned.fill(child: MapSpotSurface(picker: _picker)),
                  // Die Spitze der Nadel liegt im Raster bei 19,5 von 24.
                  Transform.translate(
                    offset: const Offset(
                      0,
                      -pin * (19.5 - symbolGrid / 2) / symbolGrid,
                    ),
                    child: const TonedSymbol(AppSymbols.pin, size: pin),
                  ),
                ],
              ),
            ),
          ),
        ),
        ColoredBox(
          color: context.factColors.surface,
          child: const Align(
            alignment: AlignmentDirectional.centerStart,
            child: MapAttribution(),
          ),
        ),
      ],
    );
  }
}
