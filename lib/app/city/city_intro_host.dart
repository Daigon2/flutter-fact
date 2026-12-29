import 'dart:async';

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/app/city/city_intro_conditions.dart';
import 'package:fact_app/app/discover/discover_sheet_situation.dart';
import 'package:fact_app/app/onboarding/onboarding_host.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/domain/city_intro_rule.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_invite.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lädt bei der Ankunft in einer Stadt einmal zum Stadt-Intro ein (P43),
/// `app.jsx:777-813`.
///
/// Liegt zwischen Shell und Tutorial: über der Karte, unter der Tour.
///
/// Ablauf: sobald `cityIntroInviteAllowed` zustimmt, läuft die Wartezeit. Fällt
/// eine Bedingung weg oder wechselt die Stadt, beginnt sie beim nächsten Mal
/// von vorn. Danach wartet die Einladung noch auf eine ruhige Karte. Gemerkt
/// wird beim Zeigen.
class CityIntroHost extends ConsumerStatefulWidget {
  /// Erzeugt die Ebene über [child].
  const CityIntroHost({
    required this.mapIsShown,
    required this.child,
    super.key,
  });

  /// Ob die Karte der angezeigte Bildschirm ist, ohne Akte darüber. Blätter
  /// und Dialoge erkennt diese Klasse selbst.
  final bool mapIsShown;

  /// Die App.
  final Widget child;

  @override
  ConsumerState<CityIntroHost> createState() => _CityIntroHostState();
}

class _CityIntroHostState extends ConsumerState<CityIntroHost> {
  bool _routeIsCurrent = true;

  /// Die Stadt, für die gerade gewartet wird.
  City? _waitingFor;
  Timer? _timer;
  StreamSubscription<void>? _camera;

  /// Ob sich die Karte seit dem letzten Blick bewegt hat.
  bool _moved = false;

  /// Die Stadt, deren Einladung steht, auch wenn sie gerade verdeckt ist.
  City? _invited;

  bool get _mapOnTop => widget.mapIsShown && _routeIsCurrent;

  @override
  void initState() {
    super.initState();
    ref.listenManual<CityIntroConditions>(
      cityIntroConditionsProvider,
      (_, _) => _update(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Meldet dieses Widget an: öffnet oder schließt sich ein Blatt über der
    // App, läuft diese Methode erneut.
    _routeIsCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _update();
  }

  @override
  void didUpdateWidget(CityIntroHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mapIsShown != widget.mapIsShown) {
      _update();
    }
  }

  @override
  void dispose() {
    _stopWaiting();
    super.dispose();
  }

  void _update() {
    final CityIntroConditions now = ref.read(cityIntroConditionsProvider);
    if (_invited != null) {
      if (!now.newcomer) {
        setState(() => _invited = null);
      }
      return;
    }
    final City? city = now.city;
    final bool allowed = cityIntroInviteAllowed(
      hasIntro: now.hasIntro,
      seen: now.seen,
      newcomer: now.newcomer,
      tutorialPending: now.tutorialPending,
      mapSettled: now.mapSettled,
      locationCardShown: now.locationCardShown,
      mapOnTop: _mapOnTop,
    );
    if (!allowed || city == null) {
      _stopWaiting();
      return;
    }
    if (_waitingFor?.id == city.id) {
      return;
    }
    _stopWaiting();
    _waitingFor = city;
    _camera = ref
        .read(mapHostProvider)
        .cameraChanges
        .listen((_) => _moved = true);
    // Der letzte Takt der Wartezeit ist schon der erste Blick auf die Kamera.
    _timer = Timer(cityIntroInviteDelay - cityIntroCameraRetry, () {
      _moved = false;
      _watchCamera(Duration.zero);
    });
  }

  /// Schaut im Takt nach der Kamera, [waited] lang schon über die Wartezeit
  /// hinaus.
  void _watchCamera(Duration waited) {
    _timer = Timer(cityIntroCameraRetry, () {
      if (_moved && waited < cityIntroCameraPatience) {
        _moved = false;
        _watchCamera(waited + cityIntroCameraRetry);
        return;
      }
      final City? city = _waitingFor;
      _stopWaiting();
      if (city == null) {
        return;
      }
      setState(() => _invited = city);
      reportDetached(
        ref.read(cityIntroSeenProvider.notifier).markSeen(city.slug),
        origin: 'app.city.intro_seen',
      );
    });
  }

  void _stopWaiting() {
    _timer?.cancel();
    _timer = null;
    unawaited(_camera?.cancel());
    _camera = null;
    _waitingFor = null;
  }

  void _dismiss() => setState(() => _invited = null);

  void _open(City city) {
    _dismiss();
    reportDetached(
      openCityIntro(context, ref, city),
      origin: 'app.city.intro_open',
    );
  }

  @override
  Widget build(BuildContext context) {
    final City? city = _invited;
    final CityIntro? intro = city == null ? null : cityIntroOf(city.slug);
    // Das Tutorial lässt sich aus dem Profil noch einmal starten. Dann liegt
    // es allein da.
    final bool tutorial = ref.watch(
      cityIntroConditionsProvider.select(
        (CityIntroConditions conditions) => conditions.tutorialPending,
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        if (city != null &&
            intro != null &&
            _mapOnTop &&
            !tutorial &&
            !ref.watch(discoverSheetBlocksCityInviteProvider))
          // Warum `Material` und dieser Textstil: siehe [OnboardingHost].
          Material(
            type: MaterialType.transparency,
            textStyle: OnboardingHost.overlayTextStyle,
            child: CityIntroInvite(
              intro: intro,
              storyCount: ref.watch(cityStoryCountsProvider).value?[city.slug],
              onOpen: () => _open(city),
              onDismiss: _dismiss,
            ),
          ),
      ],
    );
  }
}
