/// Alles, was der Rundgang über die Karte legt: das Einrichten und die Karte
/// unterwegs.
library;

import 'dart:async';

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/features/tours/presentation/tour_planner_sheet.dart';
import 'package:fact_app/features/tours/presentation/tour_setup_map.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_ask_dialog.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class TourOverlay extends ConsumerStatefulWidget {
  /// Erzeugt die Ebene.
  const TourOverlay({
    required this.isPlanning,
    required this.onClose,
    required this.onShowCities,
    required this.onAskLocation,
    required this.onPlanAgain,
    required this.attribution,
    this.mapTop = 0,
    this.map = const TourMapLink(),
    this.cardAnchor,
    super.key,
  });

  /// Ob auf der Karte „Rundgang“ gewählt ist.
  final bool isPlanning;

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Öffnet die Städte, wenn es hier keinen Rundgang gibt.
  final VoidCallback onShowCities;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// Wählt „Rundgang“ und öffnet das Blatt.
  final VoidCallback onPlanAgain;

  /// Der Kartennachweis. Beim Einrichten verdeckt das Blatt den der Karte.
  final Widget attribution;

  /// Bis wohin beim Einrichten oben etwas über der Karte liegt, ab der
  /// Statusleiste gezählt.
  final double mapTop;

  /// Was die übrige Karte unterwegs beiträgt.
  final TourMapLink map;

  /// Unter welcher Kennung sich meldet, was unterwegs unten steht.
  final AnchorId? cardAnchor;

  @override
  ConsumerState<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends ConsumerState<TourOverlay> {
  /// Was das Blatt zeigt. Geht es zu, bleibt es dabei: Losgehen setzt die
  /// Antworten zurück, und die erste Frage soll nicht noch einmal aufblitzen.
  TourPlannerView? _view;

  /// Wie hoch das Blatt mit dieser Seite wird. Geht es zu, bleibt auch das
  /// stehen: Wer es gleich wieder öffnet, bekommt keine neue Meldung.
  ({int page, double height})? _sheet;
  MapSpotPicker? _picker;
  bool _isAsking = false;

  /// In [dispose] ist `ref` nicht mehr da.
  late final TourPinNotifier _pin;
  TourPinView? _shownPin;

  @override
  void initState() {
    super.initState();
    _pin = ref.read(tourPinProvider.notifier);
  }

  @override
  void dispose() {
    _showPin(null);
    _picker?.dispose();
    super.dispose();
  }

  /// Nach dem Aufbau: mitten darin darf niemand einen Provider ändern.
  void _showPin(TourPinView? pin) {
    if (_shownPin != pin) {
      _shownPin = pin;
      scheduleMicrotask(() => _pin.show(pin));
    }
  }

  /// Hält eine Nadel bereit, solange das Blatt danach fragt.
  void _providePicker() {
    if (_view?.wish.step == TourStep.pin) {
      _picker ??= MapSpotPicker(
        MapCameraView(
          center: _pinStart(),
          zoom: tourPinZoom,
          bearing: 0,
          pitch: 0,
        ),
      );
    } else if (_picker case final MapSpotPicker old) {
      _picker = null;
      // Erst wenn niemand mehr zuhört.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  /// Wo die Nadel zuerst steht: am bisherigen Start, sonst beim eigenen
  /// Standort, sonst wo die Karte ist.
  MapPosition _pinStart() =>
      _view?.wish.start?.position ??
      tourHomeAmong(
        ref.read(tourCityStoriesProvider),
        ref.read(tourFixProvider),
      ) ??
      ref.read(mapHostProvider).camera?.center ??
      const MapPosition(latitude: 0, longitude: 0);

  /// Fragt, bevor geänderte Stopps verloren gehen (K12).
  Future<void> _askToReplan() async {
    if (_isAsking) {
      return;
    }
    _isAsking = true;
    final AppStrings strings = ref.read(appStringsProvider);
    final bool isAccepted =
        await showDialog<bool>(
          context: context,
          useRootNavigator: true,
          builder: (_) => TourAskDialog(
            question: strings.text('walk.replanAsk'),
            yes: strings.text('walk.replan'),
            no: strings.text('walk.keepStops'),
          ),
        ) ??
        false;
    _isAsking = false;
    if (!mounted) {
      return;
    }
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    if (isAccepted) {
      planning.acceptAsked();
    } else {
      planning.declineAsked();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isUnderway = ref.watch(tourUnderwayProvider);
    final bool isOpen = widget.isPlanning && !isUnderway;
    ref.listen<TourPlan?>(
      tourPlanningProvider.select((TourPlanning wish) => wish.asked),
      (_, TourPlan? asked) {
        if (asked != null && widget.isPlanning) {
          unawaited(_askToReplan());
        }
      },
    );
    final TourPlanning wish = ref.watch(tourPlanningProvider);
    final ActiveTour? tour = ref.watch(tourOnMapProvider);
    final TourWalk? walk = ref.watch(tourWalkOnMapProvider);
    if (isOpen) {
      _view = TourPlannerView(
        wish: wish,
        proposal: tour is TourProposed ? tour : null,
        walk: walk,
      );
    }
    _providePicker();
    final TourPlannerView? view = _view;
    final MapSpotPicker? picker = _picker;
    final ({int page, double height})? sheet = _sheet;
    final double top = MediaQuery.paddingOf(context).top + widget.mapTop;
    _showPin(
      isOpen && picker != null && sheet != null && sheet.page == view!.page
          ? (picker: picker, top: top, sheetHeight: sheet.height)
          : null,
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (isUnderway)
          TourUnderway(
            map: widget.map,
            cardAnchor: widget.cardAnchor,
            onPlanAgain: widget.onPlanAgain,
            onAskLocation: widget.onAskLocation,
          ),
        if (isOpen && view != null)
          TourSetupMap(
            wish: view.wish,
            plan: view.plan,
            walk: view.walk,
            top: top,
            sheetHeight: sheet != null && sheet.page == view.page
                ? sheet.height
                : null,
          ),
        _SlidingSheet(
          key: const ValueKey<String>('tour-sheet'),
          isOpen: isOpen,
          child: view == null
              ? null
              : TourPlannerSheet(
                  view: view,
                  picker: picker,
                  onClose: widget.onClose,
                  onShowCities: widget.onShowCities,
                  onAskLocation: widget.onAskLocation,
                  onHeight: (double height) {
                    if (mounted) {
                      setState(
                        () => _sheet = (page: view.page, height: height),
                      );
                    }
                  },
                  mapTop: widget.mapTop,
                  attribution: widget.attribution,
                ),
        ),
      ],
    );
  }
}

/// Fährt das Blatt herein und hinaus. Beim Hinausfahren hört es auf nichts
/// mehr.
class _SlidingSheet extends StatefulWidget {
  const _SlidingSheet({required this.isOpen, required this.child, super.key});

  final bool isOpen;
  final Widget? child;

  @override
  State<_SlidingSheet> createState() => _SlidingSheetState();
}

class _SlidingSheetState extends State<_SlidingSheet>
    with SingleTickerProviderStateMixin {
  /// 1 heißt offen.
  late final AnimationController _way = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  /// Dieselbe Kurve wie Kopf und Leiste der App, die zugleich fahren.
  late final Animation<double> _eased = _way.drive(
    CurveTween(curve: Curves.easeInOutCubic),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _go();
  }

  @override
  void didUpdateWidget(_SlidingSheet old) {
    super.didUpdateWidget(old);
    if (old.isOpen != widget.isOpen) {
      _go();
    }
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  void _go() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _way.value = widget.isOpen ? 1 : 0;
    } else {
      unawaited(widget.isOpen ? _way.forward() : _way.reverse());
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _eased,
    child: widget.child,
    builder: (BuildContext context, Widget? child) =>
        child == null || (!widget.isOpen && _way.isDismissed)
        ? const SizedBox.shrink()
        : IgnorePointer(
            ignoring: !widget.isOpen,
            child: ExcludeSemantics(
              excluding: !widget.isOpen,
              child: Transform.translate(
                offset: Offset(
                  0,
                  // Höher wird das Blatt nie, samt Nachweis und Schatten.
                  (1 - _eased.value) * MediaQuery.sizeOf(context).height * 0.8,
                ),
                child: child,
              ),
            ),
          ),
  );
}
