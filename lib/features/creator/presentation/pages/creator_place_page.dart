import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So nah muss die Karte sein, damit ein Ort gilt. Weiter weg misst ein
/// Bildpunkt mehrere Meter, und gesammelt wird später im Umkreis von 50 m.
const double creatorPlaceMinZoom = 15;

/// So nah beginnt die Karte an einem bekannten Punkt.
const double creatorPlaceCloseZoom = 17;

/// Den Ort einer eigenen Geschichte auf der Karte wählen (P99).
///
/// Die Nadel steht fest in der Mitte, bewegt wird die Karte: mit dem Finger,
/// mit einem Tipp auf die Stelle oder mit den Tasten darunter. Die Tasten
/// sagen, wie weit sie führen; mit ihnen allein erreicht man jeden Ort, ohne
/// zu ziehen und ohne die Karte zu sehen.
///
/// Die Kartenfläche und ihr Nachweis kommen aus `app_routes.dart`, weil
/// `creator` weder `map/presentation` noch `discovery` kennen darf (Regeln 8
/// und 18).
class CreatorPlacePage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const CreatorPlacePage({
    required this.map,
    required this.attribution,
    required this.onClose,
    super.key,
  });

  /// Baut die Karte unter der Nadel.
  final Widget Function(MapSpotPicker picker) map;

  /// Der Kartennachweis, immer sichtbar.
  final Widget attribution;

  /// Zurück zum Creator.
  final VoidCallback onClose;

  /// „Diesen Ort nehmen“, weit weg „Näher heran“.
  static const Key confirmKey = Key('creator-place-confirm');

  /// „Mein Standort“.
  static const Key ownKey = Key('creator-place-own');

  /// Die Taste in eine Richtung.
  static Key moveKey(MapSpotDirection direction) =>
      Key('creator-place-${direction.name}');

  /// Näher.
  static const Key zoomInKey = Key('creator-place-zoom-in');

  /// Weiter weg.
  static const Key zoomOutKey = Key('creator-place-zoom-out');

  @override
  ConsumerState<CreatorPlacePage> createState() => _CreatorPlacePageState();
}

class _CreatorPlacePageState extends ConsumerState<CreatorPlacePage> {
  late final MapSpotPicker _picker;
  late final StreamSubscription<MapCameraView> _settled;

  /// Hält die Ortung wach. Erst wenn sie gebraucht wird: wer schon einen Ort
  /// gewählt hat, wird hier nicht nach dem Standort gefragt.
  ProviderSubscription<AsyncValue<CreatorFix>>? _fix;

  /// „Mein Standort“ ist getippt, die Ortung läuft noch.
  bool _wantsOwn = false;

  @override
  void initState() {
    super.initState();
    final StoryPlace? chosen = ref.read(creatorDraftProvider).place;
    if (chosen == null) {
      _listenToFix();
    }
    final CreatorFix? own = _own;
    _picker = MapSpotPicker(
      chosen != null
          ? _closeUp(chosen.latitude, chosen.longitude)
          : own != null
          ? _closeUp(own.latitude, own.longitude)
          : ref.read(creatorMapStartProvider),
    );
    // Wer die Karte weiterschiebt, will nicht mehr zum eigenen Standort.
    _settled = _picker.settled.listen((_) => setState(() => _wantsOwn = false));
  }

  @override
  void dispose() {
    unawaited(_settled.cancel());
    _picker.dispose();
    _fix?.close();
    super.dispose();
  }

  /// Höhe des Textfelds bei normaler Schrift: Stadt, Koordinaten, Entfernung
  /// und die beiden Sätze darunter.
  static const double _infoHeight = 168;

  CreatorFix? get _own => _fix?.read().value;

  static MapCameraView _closeUp(double latitude, double longitude) =>
      MapCameraView(
        center: MapPosition(latitude: latitude, longitude: longitude),
        zoom: creatorPlaceCloseZoom,
        bearing: 0,
        pitch: 0,
      );

  void _listenToFix() =>
      _fix = ref.listenManual(creatorPositionProvider, _onFix);

  void _onFix(AsyncValue<CreatorFix>? previous, AsyncValue<CreatorFix> next) {
    final CreatorFix? own = next.value;
    if (own != null && (_wantsOwn || _picker.isUntouched)) {
      // Die Ortung kam erst nach der Karte, und niemand hat sie bewegt.
      _wantsOwn = false;
      _show(_closeUp(own.latitude, own.longitude));
    }
    setState(() {});
  }

  void _goToOwn() {
    if (_fix == null) {
      _listenToFix();
    } else if (_fix!.read().hasError && !_fix!.read().isLoading) {
      unawaited(ref.read(creatorPositionProvider.notifier).retry());
    }
    final CreatorFix? own = _own;
    if (own != null) {
      _show(_closeUp(own.latitude, own.longitude));
    } else {
      setState(() => _wantsOwn = true);
    }
  }

  void _show(MapCameraView view) => reportDetached(
    _picker.show(view, animated: !MediaQuery.disableAnimationsOf(context)),
    origin: 'creator.place.show',
  );

  void _confirm() {
    final MapCameraView view = _picker.view;
    if (view.zoom < creatorPlaceMinZoom) {
      _show(
        mapSpotZoomed(view, math.min(3, creatorPlaceCloseZoom - view.zoom)),
      );
      return;
    }
    final StoryPlace place = StoryPlace.picked(
      latitude: view.center.latitude,
      longitude: view.center.longitude,
    );
    unawaited(
      ref
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft draft) => draft.copyWith(place: place)),
    );
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool close = _picker.view.zoom >= creatorPlaceMinZoom;
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PageBackHeader(
                title: strings.text('creator.place.title'),
                backLabel: '‹ ${strings.text('common.back')}',
                onClose: widget.onClose,
              ),
              Expanded(child: _map(strings, colors)),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.56),
                child: _panel(strings, colors, close: close),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _map(AppStrings strings, FactColors colors) => Stack(
    children: <Widget>[
      Positioned.fill(
        child: Semantics(
          label: strings.text('creator.place.mapLabel'),
          child: ExcludeSemantics(child: widget.map(_picker)),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(painter: _PinPainter(colors.red)),
        ),
      ),
      Positioned(
        top: 8,
        right: 8,
        child: _button(
          colors,
          key: CreatorPlacePage.ownKey,
          icon: Icons.my_location,
          label: strings.text('map.myLocation'),
          onPressed: _goToOwn,
        ),
      ),
      Positioned(
        left: 8,
        right: 8,
        bottom: 6,
        // Bei doppelter Schrift füllte der Nachweis eine kleine Karte ganz und
        // läge über der Nadel. Er bleibt sichtbar, wächst aber nicht voll mit.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: widget.attribution,
        ),
      ),
    ],
  );

  Widget _panel(AppStrings strings, FactColors colors, {required bool close}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bg,
          border: Border(top: BorderSide(color: colors.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 8),
            _keys(strings, colors),
            // Feste Höhe: sonst wüchse und schrumpfte die Karte mit jedem Satz,
            // während man sie schiebt.
            Flexible(
              child: SizedBox(
                height: MediaQuery.textScalerOf(context).scale(_infoHeight),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _info(strings, colors, close: close),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: PrimaryButton(
                key: CreatorPlacePage.confirmKey,
                label: strings.text(
                  close ? 'creator.place.confirm' : 'creator.place.closer',
                ),
                onPressed: _confirm,
              ),
            ),
          ],
        ),
      );

  /// Sechs Tasten in einer Reihe: 288 Punkte, das passt noch auf 320.
  Widget _keys(AppStrings strings, FactColors colors) {
    final String step = formatCreatorDistance(
      mapSpotStepInMeters(_picker.view),
      ref.watch(appLanguageProvider),
    );
    Widget move(MapSpotDirection direction, IconData icon, String key) =>
        _button(
          colors,
          key: CreatorPlacePage.moveKey(direction),
          icon: icon,
          label: strings.text(key, params: <String, String>{'distance': step}),
          onPressed: () => _show(mapSpotStepped(_picker.view, direction)),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        move(MapSpotDirection.west, Icons.arrow_back, 'creator.place.west'),
        move(MapSpotDirection.north, Icons.arrow_upward, 'creator.place.north'),
        move(
          MapSpotDirection.south,
          Icons.arrow_downward,
          'creator.place.south',
        ),
        move(MapSpotDirection.east, Icons.arrow_forward, 'creator.place.east'),
        const SizedBox(width: 12),
        _button(
          colors,
          key: CreatorPlacePage.zoomOutKey,
          icon: Icons.remove,
          label: strings.text('creator.place.zoomOut'),
          onPressed: () => _show(mapSpotZoomed(_picker.view, -1)),
        ),
        _button(
          colors,
          key: CreatorPlacePage.zoomInKey,
          icon: Icons.add,
          label: strings.text('creator.place.zoomIn'),
          onPressed: () => _show(mapSpotZoomed(_picker.view, 1)),
        ),
      ],
    );
  }

  Widget _button(
    FactColors colors, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => IconButton(
    key: key,
    onPressed: onPressed,
    tooltip: label,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    icon: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surface2,
        border: Border.all(color: colors.border2),
      ),
      child: SizedBox.square(
        dimension: 40,
        child: Icon(icon, size: 20, color: colors.ink),
      ),
    ),
    padding: EdgeInsets.zero,
  );

  Widget _info(AppStrings strings, FactColors colors, {required bool close}) {
    final TextStyle small = FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.45,
      color: colors.ink2,
    );
    final MapPosition at = _picker.view.center;
    final CreatorFix? own = _own;
    final double? fromYou = own == null
        ? null
        : at.distanceInMetersTo(
            MapPosition(latitude: own.latitude, longitude: own.longitude),
          );
    final bool atYou = fromYou != null && fromYou < 1;
    final AsyncValue<CreatorFix>? fix = _fix?.read();
    final bool searching = _wantsOwn && (fix?.isLoading ?? false);
    final bool notFound = _wantsOwn && !searching && (fix?.hasError ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (searching || notFound)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                strings.text(
                  searching
                      ? 'creator.locationSearching'
                      : 'creator.place.ownMissing',
                ),
                style: small,
              ),
            ),
          ),
        if (!close)
          Text(strings.text('creator.place.tooFar'), style: small)
        else ...<Widget>[
          Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CreatorPlaceLines(
                  latitude: at.latitude,
                  longitude: at.longitude,
                ),
                if (fromYou != null)
                  Text(
                    atYou
                        ? strings.text('creator.locationYours')
                        : strings.text(
                            'creator.place.fromYou',
                            params: <String, String>{
                              'distance': formatCreatorDistance(
                                fromYou,
                                ref.watch(appLanguageProvider),
                              ),
                            },
                          ),
                    style: small,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          CreatorPlaceNotes(latitude: at.latitude, longitude: at.longitude),
        ],
        // Nur am Anfang, danach weiß man es.
        if (_picker.isUntouched || atYou) ...<Widget>[
          const SizedBox(height: 6),
          Text(strings.text('creator.place.hint'), style: small),
        ],
      ],
    );
  }
}

/// Die Nadel. Ihre Spitze steht auf der Mitte der Karte, nicht ihre Mitte.
///
/// Gezeichnet statt als Icon mit Schatten: ein weicher Schatten über der Karte
/// blieb am Emulator an der alten Stelle stehen, wenn die Fläche sich änderte
/// (P99).
class _PinPainter extends CustomPainter {
  const _PinPainter(this.color);

  final Color color;

  static const double _radius = 14;
  static const double _height = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset tip = size.center(Offset.zero);
    final Offset head = tip.translate(0, _radius - _height);
    final Path drop = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(
        head.dx - _radius,
        head.dy + _radius * 1.1,
        head.dx - _radius,
        head.dy,
      )
      ..arcToPoint(
        head.translate(_radius, 0),
        radius: const Radius.circular(_radius),
      )
      ..quadraticBezierTo(
        head.dx + _radius,
        head.dy + _radius * 1.1,
        tip.dx,
        tip.dy,
      )
      ..close();
    const Color white = Color(0xFFFFFFFF);
    canvas
      ..drawPath(
        drop,
        Paint()
          ..color = white
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4,
      )
      ..drawPath(drop, Paint()..color = color)
      ..drawCircle(head, _radius * 0.38, Paint()..color = white);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => oldDelegate.color != color;
}

/// Eine Entfernung: „320 m“, „1,4 km“, ab hundert Kilometern ohne Komma.
String formatCreatorDistance(double meters, AppLanguage language) {
  if (meters < 999.5) {
    return '${meters.round()} m';
  }
  final double kilometers = (meters / 100).round() / 10;
  final bool whole = kilometers >= 100 || kilometers == kilometers.round();
  final String number = kilometers.toStringAsFixed(whole ? 0 : 1);
  return '${language == AppLanguage.de ? number.replaceAll('.', ',') : number}'
      ' km';
}
