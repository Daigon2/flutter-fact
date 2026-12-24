/// Die feste Fahne, unter der man die Karte zum Startpunkt schiebt.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/tours/presentation/tour_camera.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Baut die Kartenfläche unter der Nadel, sie gehört `map/presentation`.
typedef TourPinMap = Widget Function(MapSpotPicker picker);

/// Was die Nadel von `TourOverlay` weiß.
typedef TourPinView = ({MapSpotPicker picker, double top, double sheetHeight});

/// Die Nadel, solange das Blatt danach fragt. `TourOverlay` setzt sie,
/// [TourPinLayer] zeigt sie.
final NotifierProvider<TourPinNotifier, TourPinView?> tourPinProvider =
    NotifierProvider<TourPinNotifier, TourPinView?>(TourPinNotifier.new);

/// Besitzer von [tourPinProvider].
class TourPinNotifier extends Notifier<TourPinView?> {
  @override
  TourPinView? build() => null;

  /// Zeigt [view], `null` nimmt die Nadel weg.
  void show(TourPinView? view) {
    if (ref.mounted) {
      state = view;
    }
  }
}

/// Die Karte der Nadel. Sie gehört unter den Umschalter, das Blatt darüber:
/// Läge sie im Blatt, deckte sie „Entdecken“ zu und finge dessen Tipps (F10).
class TourPinLayer extends ConsumerWidget {
  /// Erzeugt die Ebene.
  const TourPinLayer({required this.map, super.key});

  /// Die Kartenfläche.
  final TourPinMap map;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(tourPinProvider)) {
        null => const SizedBox.shrink(),
        final TourPinView view => TourPin(
          key: ObjectKey(view.picker),
          picker: view.picker,
          map: map,
          top: view.top,
          sheetHeight: view.sheetHeight,
        ),
      };
}

/// So nah zeigt die Nadel den Ort.
const double tourPinZoom = 16.5;

/// Legt die Karte der Nadel über die Hauptkarte.
///
/// Sie ist eine eigene Fläche und braucht einen Augenblick, bis sie gezeichnet
/// ist. So lange ist die Hauptkarte zu sehen, die an dieselbe Stelle fährt.
/// Danach fährt sie unsichtbar mit: Geht die Nadel weg, steht dahinter schon
/// derselbe Ausschnitt.
class TourPin extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourPin({
    required this.picker,
    required this.map,
    required this.top,
    required this.sheetHeight,
    this.label = 'walk.map.start',
    super.key,
  });

  /// Was der Vorleser zur Karte sagt, als Schlüssel der Texte.
  final String label;

  /// Wohin die Nadel zeigt.
  final MapSpotPicker picker;

  /// Die Kartenfläche.
  final TourPinMap map;

  /// Bis hierhin liegt oben etwas über der Karte.
  final double top;

  /// Wie hoch das Blatt darunter ist.
  final double sheetHeight;

  /// Die Karte für Vorlesehilfen.
  static const Key mapKey = Key('tour-pin-map');

  @override
  ConsumerState<TourPin> createState() => _TourPinState();
}

class _TourPinState extends ConsumerState<TourPin> {
  static const double _flagSize = 44;

  /// So weit reicht die Karte unter das Blatt, wegen dessen runder Ecken.
  static const double _overlap = 28;

  /// Meldet sich die Karte bis dahin nicht, ist sie trotzdem zu sehen. Am
  /// Emulator braucht sie knapp zwei Sekunden (P146).
  static const Duration _patience = Duration(seconds: 4);

  late final MapHost _host;
  late final StreamSubscription<MapCameraView> _settled;
  late final StreamSubscription<void> _drawn;
  late final Timer _waiting;

  /// Die Höhe gilt, wie sie beim Erscheinen war. Sonst rutschte der Ort unter
  /// der Fahne weg, sobald ein Satz im Blatt umbricht.
  late final double _sheet = widget.sheetHeight;
  bool _isShown = false;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
    _settled = widget.picker.settled.listen(
      (MapCameraView view) => _moveMainMap(view, isCalm: true),
    );
    // Nicht schon, wenn die Kamera steht: Da ist die Fläche noch leer.
    _drawn = widget.picker.drawn.listen((_) => _show());
    _waiting = Timer(_patience, _show);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _moveMainMap(
          widget.picker.view,
          isCalm: MediaQuery.disableAnimationsOf(context),
        );
      }
    });
  }

  @override
  void dispose() {
    _waiting.cancel();
    unawaited(_settled.cancel());
    unawaited(_drawn.cancel());
    super.dispose();
  }

  void _show() {
    if (mounted && !_isShown) {
      setState(() => _isShown = true);
    }
  }

  double _tipIn(double height) => (height - _sheet + _overlap) / 2;

  void _moveMainMap(MapCameraView view, {required bool isCalm}) {
    final MapViewport? viewport = _host.viewport;
    if (viewport != null) {
      _host.submitIntent(
        tourSpotIntent(
          at: view.center,
          zoom: view.zoom,
          y: _tipIn(viewport.heightInScreenPixels),
          stage: (
            viewport: viewport,
            top: widget.top,
            sheet: _sheet,
            isCalm: isCalm,
          ),
        ),
      );
    }
  }

  void _step(MapSpotDirection direction) => reportDetached(
    widget.picker.show(
      mapSpotStepped(widget.picker.view, direction),
      animated: !MediaQuery.disableAnimationsOf(context),
    ),
    origin: 'tours.pin.step',
  );

  /// Wer nicht schieben kann, verschiebt die Karte schrittweise, wie im
  /// Creator und bei der Rallye.
  Widget _forReaders() => StreamBuilder<MapCameraView>(
    stream: widget.picker.settled,
    builder: (BuildContext context, _) {
      final AppStrings strings = ref.watch(appStringsProvider);
      final String step = distanceText(
        mapSpotStepInMeters(widget.picker.view),
        strings.language,
      );
      return Semantics(
        key: TourPin.mapKey,
        container: true,
        label: strings.text(widget.label),
        customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
          for (final (MapSpotDirection direction, String key)
              in <(MapSpotDirection, String)>[
                (MapSpotDirection.north, 'creator.place.north'),
                (MapSpotDirection.east, 'creator.place.east'),
                (MapSpotDirection.south, 'creator.place.south'),
                (MapSpotDirection.west, 'creator.place.west'),
              ])
            CustomSemanticsAction(
              label: strings.text(
                key,
                params: <String, String>{'distance': step},
              ),
            ): () =>
                _step(direction),
        },
        child: const IgnorePointer(child: SizedBox.expand()),
      );
    },
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final double tip = _tipIn(constraints.maxHeight);
      return Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 2 * tip,
            child: AnimatedOpacity(
              opacity: _isShown ? 1 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              // Noch unsichtbar, gehören die Finger der Hauptkarte.
              child: IgnorePointer(
                ignoring: !_isShown,
                child: ExcludeSemantics(child: widget.map(widget.picker)),
              ),
            ),
          ),
          Positioned(
            top: widget.top,
            left: 0,
            right: 0,
            bottom: _sheet,
            child: _forReaders(),
          ),
          Positioned(
            top: tip - tourPinHeight(_flagSize),
            left: constraints.maxWidth / 2 - _flagSize / 2,
            child: const IgnorePointer(child: TourFlag(size: _flagSize)),
          ),
        ],
      );
    },
  );
}
