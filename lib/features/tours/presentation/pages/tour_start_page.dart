/// Den Startpunkt auf der Karte zeigen (RG5).
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine eigene Karte mit der Startfahne in der Mitte.
class TourStartPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const TourStartPage({
    required this.map,
    required this.attribution,
    required this.onDone,
    super.key,
  });

  /// Die Kartenfläche, sie gehört `map/presentation`.
  final Widget Function(MapSpotPicker picker) map;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Fertig, mit dem Punkt oder `null` für abgebrochen.
  final ValueChanged<TourPickedStart?> onDone;

  @override
  ConsumerState<TourStartPage> createState() => _TourStartPageState();
}

class _TourStartPageState extends ConsumerState<TourStartPage> {
  static const double _zoom = 16.5;

  late final MapSpotPicker _picker = MapSpotPicker(_firstView());
  bool _isDone = false;

  MapCameraView _firstView() {
    final MapCameraView? main = ref.read(mapHostProvider).camera;
    final MapPosition? center =
        ref.read(tourPlanningProvider).start?.position ??
        ref.read(tourFixProvider)?.position ??
        main?.center;
    return MapCameraView(
      center: center ?? const MapPosition(latitude: 0, longitude: 0),
      zoom: center == null ? 2 : _zoom,
      bearing: 0,
      pitch: 0,
    );
  }

  @override
  void dispose() {
    _picker.dispose();
    super.dispose();
  }

  Future<void> _useHere() async {
    if (_isDone) {
      return;
    }
    _isDone = true;
    final MapPosition at = _picker.view.center;
    // Der Name ist nur Zierde. Kommt er nicht gleich, geht es ohne ihn weiter.
    final MapSpotName? name = await _picker
        .nameHere(ref.read(appLanguageProvider).code)
        .timeout(const Duration(seconds: 1), onTimeout: () => null);
    if (mounted) {
      widget.onDone((
        start: TourStart(
          latitude: at.latitude,
          longitude: at.longitude,
          kind: TourStartKind.mapPoint,
        ),
        name: name?.name,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Scaffold(
      body: Column(
        children: <Widget>[
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                widget.map(_picker),
                // Die Spitze der Fahne steht in der Mitte der Karte.
                const IgnorePointer(
                  child: Align(
                    alignment: Alignment.center,
                    child: FractionalTranslation(
                      translation: Offset(0, -0.5),
                      child: TourFlag(size: 44),
                    ),
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 6,
                  left: 8,
                  child: TourRoundButton(
                    icon: Icons.arrow_back_ios_new,
                    label: strings.text('common.back'),
                    onPressed: () => widget.onDone(null),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: mapCreditButtonInset + mapCreditButtonSize,
                  bottom: 6,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: widget.attribution,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: colors.surface,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: <Widget>[
                      Text(
                        strings.text('walk.start.moveMap'),
                        textAlign: TextAlign.center,
                        style: tourText(colors),
                      ),
                      PrimaryButton(
                        label: strings.text('walk.start.useHere'),
                        onPressed: () => unawaited(_useHere()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
