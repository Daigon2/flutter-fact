import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/route_ticket.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Den Startpunkt auf der Karte wählen: Die Fahne steht in der Mitte, die
/// Karte bewegt sich darunter. Wer sie nicht ziehen kann, schiebt sie mit den
/// Aktionen des Vorlesers.
class RoundStartPicker extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const RoundStartPicker({
    required this.map,
    required this.attribution,
    required this.initial,
    required this.onBack,
    required this.onDone,
    this.own,
    super.key,
  });

  /// „Hier starten“.
  static const Key confirmKey = Key('round-start-confirm');

  /// Die Karte für Vorleser.
  static const Key mapKey = Key('round-start-map');

  /// In die Nähe des eigenen Standorts.
  static const Key ownKey = Key('round-start-own');

  /// Baut die Karte. Sie kommt von außen, weil kein Feature
  /// `map/presentation` kennen darf (Regel 18).
  final Widget Function(MapSpotPicker picker) map;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Wo die Karte beginnt.
  final RoundPoint initial;

  /// In der Nähe des eigenen Standorts, wenn er taugt. Nie genau dort (E-471).
  final RoundPoint? own;

  /// Zurück, ohne zu wählen.
  final VoidCallback onBack;

  /// Gewählt.
  final ValueChanged<RoundPoint> onDone;

  @override
  ConsumerState<RoundStartPicker> createState() => _RoundStartPickerState();
}

class _RoundStartPickerState extends ConsumerState<RoundStartPicker> {
  late final MapSpotPicker _picker = MapSpotPicker(_viewOf(widget.initial));

  static MapCameraView _viewOf(RoundPoint point) => MapCameraView(
    center: MapPosition(latitude: point.latitude, longitude: point.longitude),
    zoom: 14.5,
    bearing: 0,
    pitch: 0,
  );

  @override
  void dispose() {
    _picker.dispose();
    super.dispose();
  }

  void _show(MapCameraView view) => reportDetached(
    _picker.show(view, animated: !MediaQuery.disableAnimationsOf(context)),
    origin: 'rally.start_picker.show',
  );

  void _confirm() {
    final MapPosition center = _picker.view.center;
    widget.onDone(RoundPoint(center.latitude, center.longitude));
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final RoundPoint? own = widget.own;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          widget.onBack();
        }
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Kopf und Knopf wachsen nur begrenzt mit: Auf einem kleinen
              // Handy mit größter Schrift bliebe sonst keine Karte übrig.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: PageBackHeader(
                  title: strings.text('round.setup.map.title'),
                  backLabel: strings.text('rally.quick.back'),
                  onClose: widget.onBack,
                ),
              ),
              Expanded(
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(child: widget.map(_picker)),
                    Positioned.fill(child: _forReaders(strings)),
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _FlagInTheMiddle()),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 6,
                      child: Align(
                        alignment: AlignmentDirectional.bottomStart,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: widget.attribution,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _panel(strings, colors, own),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(AppStrings strings, FactColors colors, RoundPoint? own) =>
      ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.42,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.bg,
            border: Border(top: BorderSide(color: colors.border)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              14 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: <Widget>[
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: <Widget>[
                        WholeWordText(
                          strings.text('round.setup.map.hint'),
                          style: roundText(colors),
                        ),
                        if (own != null)
                          RoundQuietButton(
                            key: RoundStartPicker.ownKey,
                            label: strings.text('round.setup.map.own'),
                            onPressed: () => _show(_viewOf(own)),
                          ),
                      ],
                    ),
                  ),
                ),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: RoundMainButton(
                    key: RoundStartPicker.confirmKey,
                    label: strings.text('round.setup.map.confirm'),
                    onPressed: _confirm,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _forReaders(AppStrings strings) => StreamBuilder<MapCameraView>(
    stream: _picker.settled,
    builder: (BuildContext context, _) {
      final String step = distanceText(
        mapSpotStepInMeters(_picker.view),
        ref.watch(appLanguageProvider),
      );
      return Semantics(
        key: RoundStartPicker.mapKey,
        container: true,
        label: strings.text('round.setup.map.label'),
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
                _show(mapSpotStepped(_picker.view, direction)),
        },
        child: const IgnorePointer(child: SizedBox.expand()),
      );
    },
  );
}

/// Die Fahne genau auf der Mitte der Karte.
class _FlagInTheMiddle extends CustomPainter {
  const _FlagInTheMiddle();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset middle = size.center(Offset.zero);
    canvas.drawOval(
      Rect.fromCenter(center: middle, width: 26, height: 12),
      Paint()..color = const Color.fromRGBO(0, 0, 0, 0.28),
    );
    paintStartFlag(canvas, middle, scale: 1.6);
  }

  @override
  bool shouldRepaint(_FlagInTheMiddle old) => false;
}
