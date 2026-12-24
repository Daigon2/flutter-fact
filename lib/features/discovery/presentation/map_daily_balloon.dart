/// Der goldene Tagesballon neben der eigenen Figur (P54).
///
/// Quelle: `dailyBalloonSync` und `dailyBalloonBuild` in
/// `daily-story.jsx:257-347`, Maße und Bewegung in `index.html:105-136`,
/// eingebaut in `screen-map.jsx:4994-4997`.
///
/// ## Wann er steht
///
/// Die Regel steht in `showsDailyBalloon` (`domain/map_daily.dart`). Dazu
/// kommt der Moment (E131 der PWA): der Ballon kommt nur, wenn die App nach
/// einer Pause zurück ist (drei Stunden oder ein neuer Tag), und geht, sobald
/// man 150 m losläuft. Die Geschichten bleiben im Reisebuch erreichbar. Eine
/// Jagd verdrängt ihn nur, wenn sie aus diesem Moment ist (E-632).
///
/// ## Wo er steht
///
/// Fest an einem Punkt rund 25 m nordöstlich der Figur. Er bleibt beim
/// Drehen der Karte und bei kleinen Schritten stehen und springt erst nach
/// 250 m an die neue Stelle (E118). Ohne Ortung steht er in der Kartenmitte.
///
/// ## Was er sagt (P56)
///
/// 1,2 s nach dem Erscheinen eine Sprechblase: beim allerersten Mal die
/// Erklärung (6,5 s), danach einmal am Tag „Heute: {Stadt}“ (3,5 s), nie
/// nach dem Beantworten. Welche, entscheidet `mapDailyBubbleFor`. Anders als
/// in der PWA (E-153) liest ein Screenreader die Blase vor, und mit
/// Screenreader bleibt sie stehen, solange der Ballon steht. Gemerkt wird
/// erst, wenn die Blase wirklich erscheint; die PWA merkte schon beim
/// Planen, und wer in den 1,2 s losging, sah die Erklärung nie.
///
/// ## Was hier nicht neu baut
///
/// Der Kartenbildschirm beobachtet nichts von der Geschichte. Ballon,
/// Kamera und Ortung baut nur dieses Widget neu.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_activity_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Ballon. Öffnet über [onOpen] die Geschichte des Tages.
class MapDailyBalloon extends ConsumerStatefulWidget {
  /// Erzeugt den Ballon.
  const MapDailyBalloon({required this.onOpen, super.key});

  /// Öffnet `/daily`.
  final VoidCallback onOpen;

  /// Kennung für Tests.
  static const Key balloonKey = Key('map-daily-balloon');

  /// `.daily-balloon { width: 56px; height: 74px }`.
  static const double width = 56;

  /// Siehe [width].
  static const double height = 74;

  /// `dailyBob` und `dailyRing`, je 2,8 s.
  static const Duration floatPeriod = Duration(milliseconds: 2800);

  /// `dailyPop`, 0,75 s.
  static const Duration popDuration = Duration(milliseconds: 750);

  @override
  ConsumerState<MapDailyBalloon> createState() => _MapDailyBalloonState();
}

class _MapDailyBalloonState extends ConsumerState<MapDailyBalloon>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: MapDailyBalloon.floatPeriod,
  );
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: MapDailyBalloon.popDuration,
    value: 1,
  );

  StreamSubscription<MapCameraView>? _cameraSubscription;
  late final MapDailyActivityStore _activity;
  late final DateTime Function() _clock;
  late final MapDailySpeechStore _speech;

  /// Die Blase, die gerade steht, und ihre beiden Zeitgeber.
  MapDailyBubble? _bubble;
  Timer? _bubbleDelay;
  Timer? _bubbleHide;

  bool _inMoment = false;

  /// Wann die App zuletzt nach einer Pause zurückkam.
  DateTime? _momentAt;

  /// Ob seit dem Start der App noch niemand losgelaufen ist.
  ///
  /// Die PWA kennt nur [_inMoment]. Wer die App binnen drei Stunden neu
  /// öffnete, hätte damit mit einem nächsten Fakt in der Nähe gar keinen Weg
  /// zur ungelesenen Geschichte auf der Karte (E-546).
  bool _atStart = true;
  MapPosition? _momentFrom;
  MapPosition? _anchorFrom;
  MapPosition? _placed;
  bool _placedWithoutFix = false;
  MapScreenPoint? _screen;
  bool _projectionInFlight = false;
  bool _projectionPending = false;

  /// Was nach dem letzten Bild galt, für Aufploppen und Bewegung.
  bool _wasShown = false;
  bool _motionScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Einmal gelesen: `dispose` merkt die Zeit noch, und dort ist `ref`
    // nicht mehr erlaubt.
    _activity = ref.read(mapDailyActivityStoreProvider);
    _clock = ref.read(mapDailyClockProvider);
    _speech = ref.read(mapDailySpeechStoreProvider);
    _checkReturn();
    final MapHost host = ref.read(mapHostProvider);
    _cameraSubscription = host.cameraChanges.listen(_onCamera);
    final MapCameraView? camera = host.camera;
    if (camera != null) {
      _onCamera(camera);
    }
    ref.listenManual<DevicePosition?>(
      userLocationProvider.select((UserLocationState state) => state.fix),
      (DevicePosition? previous, DevicePosition? next) => _onFix(next),
      fireImmediately: true,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final DateTime? before = _momentAt;
        _checkReturn();
        if (_momentAt != before && mounted) {
          setState(() {});
        }
        if (_inMoment) {
          // Wieder nach vorne geholt: einmal aufploppen
          // (`daily-story.jsx:281`).
          _wasShown = false;
          _scheduleMotion();
        }
      // Nur beim Weggehen. `hidden` kommt auch auf dem Rückweg vorbei, und
      // ein Zeitstempel dort machte jede Pause null Minuten lang.
      case AppLifecycleState.paused:
        _markActive();
      case AppLifecycleState.hidden ||
          AppLifecycleState.inactive ||
          AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _markActive();
    _bubbleDelay?.cancel();
    _bubbleHide?.cancel();
    unawaited(_cameraSubscription?.cancel());
    _float.dispose();
    _pop.dispose();
    super.dispose();
  }

  /// `dailyCheckReturn`: eine Pause beginnt einen neuen Moment.
  void _checkReturn() {
    final DateTime now = _clock();
    final DateTime? last = _activity.read();
    if (mapDailyIsReturn(lastActive: last, now: now)) {
      _inMoment = true;
      _momentAt = now;
      _momentFrom = null;
    }
    _markActive();
  }

  void _markActive() => reportDetached(
    _activity.write(_clock()),
    origin: 'discovery.daily_balloon.activity',
  );

  void _onFix(DevicePosition? fix) {
    if (fix == null) {
      return;
    }
    final MapPosition at = MapPosition(
      latitude: fix.latitude,
      longitude: fix.longitude,
    );
    if (_inMoment || _atStart) {
      final MapPosition? from = _momentFrom;
      if (from == null) {
        _momentFrom = at;
      } else if (from.distanceInMetersTo(at) > mapDailyWalkAwayMeters) {
        // Losgelaufen: bis zur nächsten Pause kein Ballon.
        setState(() {
          _inMoment = false;
          _atStart = false;
        });
      }
    }
    final MapPosition? anchor = _anchorFrom;
    if (anchor == null ||
        _placedWithoutFix ||
        anchor.distanceInMetersTo(at) > mapDailyAnchorMoveMeters) {
      _anchorFrom = at;
      _placed = _besides(at);
      _placedWithoutFix = false;
      _requestProjection();
    }
  }

  void _onCamera(MapCameraView view) {
    if (_placed == null || _placedWithoutFix) {
      _placed = view.center;
      _placedWithoutFix = true;
    }
    _requestProjection();
  }

  /// Rund 25 m nordöstlich von [at] (`daily-story.jsx:325`).
  static MapPosition _besides(MapPosition at) {
    const double metersPerDegree = 111320;
    return MapPosition(
      latitude: at.latitude + mapDailyAnchorOffsetMeters / metersPerDegree,
      longitude:
          at.longitude +
          mapDailyAnchorOffsetMeters /
              (metersPerDegree * math.cos(at.latitude * math.pi / 180)),
    );
  }

  /// Dieselbe Sperre wie bei der Figur (`user_marker_overlay.dart`): eine
  /// Anfrage zur Zeit, die nächste wird gemerkt.
  void _requestProjection() {
    final MapPosition? position = _placed;
    if (position == null) {
      return;
    }
    if (_projectionInFlight) {
      _projectionPending = true;
      return;
    }
    _projectionInFlight = true;
    reportDetached(
      ref
          .read(mapHostProvider)
          .projectToScreen(<MapPosition>[position])
          .then((List<MapScreenPoint?> located) {
            if (!mounted) {
              return;
            }
            final MapScreenPoint? at = located.isEmpty ? null : located.first;
            setState(() {
              _screen = at != null && at.isInFrontOfCamera ? at : null;
            });
          })
          .whenComplete(() {
            _projectionInFlight = false;
            if (mounted && _projectionPending) {
              _projectionPending = false;
              _requestProjection();
            }
          }),
      origin: 'discovery.daily_balloon.projection',
    );
  }

  /// Startet oder stoppt die Bewegung nach dem Bild, nie mitten im Aufbau.
  ///
  /// Ein dauernd laufender Taktgeber ließe jedes `pumpAndSettle` hängen und
  /// kostete Akku, deshalb läuft er nur, solange der Ballon sichtbar ist.
  void _scheduleMotion() {
    if (_motionScheduled) {
      return;
    }
    _motionScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _motionScheduled = false;
      if (mounted) {
        _syncMotion();
      }
    });
  }

  void _syncMotion() {
    final MapDailyInvite? invite = ref.read(mapDailyInviteProvider);
    final bool shown = _isShown(invite);
    final bool still =
        MediaQuery.disableAnimationsOf(context) || (invite?.allRead ?? true);
    final bool floats = shown && !still;
    if (floats && !_float.isAnimating) {
      unawaited(_float.repeat());
    } else if (!floats && _float.isAnimating) {
      _float
        ..stop()
        ..value = 0;
    }
    if (shown && !_wasShown && !still) {
      unawaited(_pop.forward(from: 0));
    } else if (still) {
      _pop
        ..stop()
        ..value = 1;
    }
    _wasShown = shown;
    _syncSpeech(invite, shown: shown);
  }

  /// Plant die Blase, sobald der Ballon steht, und räumt sie weg, wenn er
  /// geht.
  void _syncSpeech(MapDailyInvite? invite, {required bool shown}) {
    if (!shown || invite == null) {
      _bubbleDelay?.cancel();
      _bubbleDelay = null;
      _bubbleHide?.cancel();
      _bubbleHide = null;
      if (_bubble != null) {
        setState(() => _bubble = null);
      }
      return;
    }
    if (_bubble != null || _bubbleDelay != null) {
      return;
    }
    if (mapDailyBubbleFor(invite, said: _speech.read(), now: _clock()) !=
        null) {
      _bubbleDelay = Timer(mapDailyBubbleDelay, _speak);
    }
  }

  void _speak() {
    _bubbleDelay = null;
    if (!mounted) {
      return;
    }
    final MapDailyInvite? invite = ref.read(mapDailyInviteProvider);
    if (invite == null || !_isShown(invite)) {
      return;
    }
    final DateTime now = _clock();
    final MapDailyBubble? bubble = mapDailyBubbleFor(
      invite,
      said: _speech.read(),
      now: now,
    );
    if (bubble == null) {
      return;
    }
    // Die Erklärung zählt zugleich als Blase des Tages, wie in der PWA.
    reportDetached(
      _speech.write(
        MapDailySpeech(
          introSeen: true,
          saidOn: mapDailyBubbleDay(invite, now: now),
        ),
      ),
      origin: 'discovery.daily_balloon.speech',
    );
    setState(() => _bubble = bubble);
    // Mit Screenreader bleibt sie: wer sich vorlesen lässt, braucht dafür
    // mehr als 3,5 s (WCAG 2.2.1).
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _bubbleHide = Timer(bubble.shownFor, () {
        _bubbleHide = null;
        if (mounted) {
          setState(() => _bubble = null);
        }
      });
    }
  }

  bool _isShown(MapDailyInvite? invite) =>
      _screen != null &&
      showsDailyBalloon(
        invite,
        huntActive: _isPlaying(
          inRound: ref.read(groupRoundRunningProvider),
          huntSince: ref.read(huntStartedAtProvider),
        ),
        inMoment: _isMomentFor(invite),
      );

  bool _isPlaying({required bool inRound, required DateTime? huntSince}) =>
      inRound || mapDailyHuntHides(startedAt: huntSince, momentAt: _momentAt);

  /// Der Moment der PWA, oder der Start der App mit einer Geschichte, die noch
  /// niemand gelesen oder für heute ausgeblendet hat.
  bool _isMomentFor(MapDailyInvite? invite) =>
      _inMoment ||
      (_atStart && invite != null && !invite.answered && !invite.hiddenToday);

  @override
  Widget build(BuildContext context) {
    final MapDailyInvite? invite = ref.watch(mapDailyInviteProvider);
    final bool playing = _isPlaying(
      inRound: ref.watch(groupRoundRunningProvider),
      huntSince: ref.watch(huntStartedAtProvider),
    );
    MediaQuery.disableAnimationsOf(context);
    _scheduleMotion();
    final MapScreenPoint? at = _screen;
    if (invite == null ||
        at == null ||
        !showsDailyBalloon(
          invite,
          huntActive: playing,
          inMoment: _isMomentFor(invite),
        )) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final String label = strings.text(
      invite.allRead
          ? 'daily.balloon.ariaDone'
          : invite.answered
          ? 'daily.balloon.ariaMore'
          : 'daily.balloon.aria',
    );
    final String? tag = invite.allRead
        ? null
        : strings
              .text(invite.answered ? 'daily.balloon.more' : 'daily.today')
              .toUpperCase();
    final String? said = _bubbleText(strings, invite);
    return Positioned(
      // Unten mittig auf dem Punkt, `anchor: 'bottom'`.
      left: at.xInScreenPixels / ratio - MapDailyBalloon.width / 2,
      top: at.yInScreenPixels / ratio - MapDailyBalloon.height,
      width: MapDailyBalloon.width,
      height: MapDailyBalloon.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: GestureDetector(
                key: MapDailyBalloon.balloonKey,
                behavior: HitTestBehavior.opaque,
                onTap: widget.onOpen,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[_float, _pop]),
                    builder: (BuildContext context, Widget? child) =>
                        _BalloonFigure(
                          float: _float.value,
                          pop: _pop.value,
                          done: invite.allRead,
                          tag: tag,
                        ),
                  ),
                ),
              ),
            ),
          ),
          if (said != null)
            _speechBubble(
              said,
              foot: Offset(
                at.xInScreenPixels / ratio,
                at.yInScreenPixels / ratio,
              ),
            ),
        ],
      ),
    );
  }

  /// `.db-bubble`: 80 px über dem Fuß, mittig, höchstens 190 breit.
  ///
  /// Bei großer Schrift brach das die Wörter auseinander, und die Blase wuchs
  /// oben aus dem Bildschirm (E-614). Dann ist sie so breit, wie links vom
  /// Kompass Platz ist, und bleibt unter Stadt und Coins.
  Widget _speechBubble(String text, {required Offset foot}) {
    final bool still = MediaQuery.disableAnimationsOf(context);
    if (MediaQuery.textScalerOf(context).scale(10) <= 14) {
      return Positioned(
        left: (MapDailyBalloon.width - _SpeechBubble.maxWidth) / 2,
        width: _SpeechBubble.maxWidth,
        bottom: 80,
        child: _SpeechBubble(text: text, still: still),
      );
    }
    const double margin = 12;
    const double compass = 72;
    final double width = MediaQuery.sizeOf(context).width - margin - compass;
    return Positioned(
      left: margin - (foot.dx - MapDailyBalloon.width / 2),
      width: width,
      bottom: 80,
      height: math.max(64, foot.dy - 80 - mapCardHeaderHeight),
      child: _SpeechBubble(
        text: text,
        still: still,
        tailShift: (foot.dx - margin - width / 2).clamp(
          20 - width / 2,
          width / 2 - 20,
        ),
      ),
    );
  }

  /// Der Text der stehenden Blase. Nach dem Beantworten schweigt er, auch
  /// wenn die Blase noch steht.
  String? _bubbleText(AppStrings strings, MapDailyInvite invite) {
    if (invite.answered) {
      return null;
    }
    switch (_bubble) {
      case null:
        return null;
      case MapDailyBubble.intro:
        return strings.text('daily.balloon.intro');
      case MapDailyBubble.today:
        final String? city = invite.hidesCity
            ? strings.text('daily.mystery')
            : invite.cityName;
        return city == null
            ? null
            : strings.text(
                'daily.balloon.today',
                params: <String, String>{'city': city},
              );
    }
  }
}

/// Die Sprechblase über dem Ballon (`.db-bubble`, `index.html:124-128`).
///
/// Ein eigener Knoten für den Screenreader, der beim Erscheinen vorgelesen
/// wird (E-153). Blendet in 0,25 s ein, bei reduzierter Bewegung sofort.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({
    required this.text,
    required this.still,
    this.tailShift,
  });

  final String text;
  final bool still;

  /// Wie weit die Spitze neben der Mitte sitzt. Gesetzt heißt: der Platz ist
  /// begrenzt, und die Blase wird höchstens so groß wie er.
  final double? tailShift;

  /// `max-width: 190px`.
  static const double maxWidth = 190;

  static const Color _bg = Color(0xFF1A1208);
  static const Color _ink = Color(0xFFFDF5E8);
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 11,
    vertical: 8,
  );
  static final TextStyle _style = FactTypography.bodyText.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: _ink,
  );

  @override
  Widget build(BuildContext context) {
    final double? shift = tailShift;
    final Widget box = Container(
      padding: _padding,
      decoration: const BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.all(Radius.circular(12)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x4D000000),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      child: shift == null
          ? Text(text, textAlign: TextAlign.center, style: _style)
          : LayoutBuilder(
              builder: (BuildContext context, BoxConstraints room) => Text(
                text,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: _style.copyWith(
                  fontSize: fittingFontSize(
                    context,
                    text,
                    _style,
                    maxWidth: room.maxWidth,
                    maxHeight: room.maxHeight,
                  ),
                ),
              ),
            ),
    );
    const Widget tail = CustomPaint(
      size: Size(12, 6),
      painter: _TailPainter(_bg),
    );
    final Widget body = Semantics(
      container: true,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: shift == null
            ? <Widget>[box, tail]
            : <Widget>[
                Flexible(child: box),
                Transform.translate(offset: Offset(shift, 0), child: tail),
              ],
      ),
    );
    return Align(
      alignment: Alignment.bottomCenter,
      child: still
          ? body
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 250),
              builder: (BuildContext context, double shown, Widget? child) =>
                  Opacity(
                    opacity: shown,
                    // Vorgelesen ab dem ersten Bild, nicht erst nach dem
                    // Einblenden.
                    alwaysIncludeSemantics: true,
                    child: Transform.translate(
                      offset: Offset(0, 6 * (1 - shown)),
                      child: child,
                    ),
                  ),
              child: body,
            ),
    );
  }
}

/// Die Spitze unter der Blase, nach unten zum Ballon.
class _TailPainter extends CustomPainter {
  const _TailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TailPainter oldDelegate) => oldDelegate.color != color;
}

/// Das Bild des Ballons zu einem Zeitpunkt der Bewegung.
class _BalloonFigure extends StatelessWidget {
  const _BalloonFigure({
    required this.float,
    required this.pop,
    required this.done,
    required this.tag,
  });

  /// 0 bis 1 innerhalb von 2,8 s.
  final double float;

  /// 0 bis 1 innerhalb von 0,75 s, 1 heißt ruhig.
  final double pop;

  /// Alles gelesen: klein, mit Haken, ohne Ring und Schild.
  final bool done;

  /// „HEUTE“ oder „MEHR“.
  final String? tag;

  static const Color _ink = Color(0xFF4A2F00);
  static const Color _ringColor = Color(0xF2DEB248);
  static const Color _tagInk = Color(0xFFEBC874);
  static const Color _tagBg = Color(0xFF1A1208);

  /// `dailyPop`: `cubic-bezier(.2,1.3,.4,1)`.
  static const Curve _popCurve = Cubic(0.2, 1.3, 0.4, 1);

  @override
  Widget build(BuildContext context) {
    // `dailyBob`: 3 px auf und ab, 1,5 Grad hin und her.
    final double swing = (1 - math.cos(2 * math.pi * float)) / 2;
    final double bob = -3 * swing;
    final double tilt = (-1.5 + 3 * swing) * math.pi / 180;
    final double popped = _popCurve.transform(pop);
    final double headSize = done ? 32 : 44;

    final Widget head = Container(
      width: headSize,
      height: headSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          // `radial-gradient(circle at 32% 26%, …)`.
          center: Alignment(-0.36, -0.48),
          radius: 1,
          colors: <Color>[
            Color(0xFFFFF7D6),
            Color(0xFFF4D47E),
            Color(0xFFDDAE42),
            Color(0xFFB27C1C),
            Color(0xFF7E540C),
          ],
          stops: <double>[0, 0.16, 0.42, 0.72, 1],
        ),
        border: Border.all(color: const Color(0xFFF8E7A8), width: 2.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x8C6E4600),
            offset: Offset(0, 6),
            blurRadius: 16,
          ),
        ],
      ),
      child: Text(
        done ? '✓' : '!',
        textScaler: TextScaler.noScaling,
        style: FactTypography.displayTitle.copyWith(
          fontSize: done ? 16 : 24,
          fontWeight: FontWeight.w900,
          height: 1,
          color: _ink,
        ),
      ),
    );

    final Widget figure = SizedBox(
      width: 44,
      height: 70,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (!done) ...<Widget>[_ring(float), _ring((float + 1 / 2.8) % 1)],
          Positioned(
            left: done ? 6 : 0,
            top: done ? 12 : 0,
            child: Opacity(opacity: done ? 0.85 : 1, child: head),
          ),
          Positioned(
            left: 21,
            top: 44,
            child: Container(
              width: 2,
              height: 22,
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.circular(1)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xFFC99A2E), Color(0xFF7A520C)],
                ),
              ),
            ),
          ),
          if (tag case final String text)
            Positioned(
              left: 28,
              top: 33,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: _tagBg,
                  borderRadius: const BorderRadius.all(Radius.circular(6)),
                  border: Border.all(color: const Color(0x73EBC874)),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x59000000),
                      offset: Offset(0, 2),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: FactTypography.heading.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    letterSpacing: 0.7,
                    color: _tagInk,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Opacity(
      opacity: (pop / 0.6).clamp(0, 1),
      child: Transform.translate(
        offset: Offset(0, -46 * (1 - popped)),
        child: Transform.scale(
          scale: 0.2 + 0.8 * popped,
          alignment: Alignment.bottomCenter,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: 6,
                bottom: 0,
                child: Transform.translate(
                  offset: Offset(0, done ? 0 : bob),
                  child: Transform.rotate(
                    angle: done ? 0 : tilt,
                    child: figure,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `dailyRing`: der Ring wächst auf das 1,9-fache und verblasst.
  static Widget _ring(double phase) {
    final double grow = Curves.easeOut.transform(phase);
    return Positioned(
      left: 0,
      top: 0,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9 * (1 - phase),
          child: Transform.scale(
            scale: 1 + 0.9 * grow,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _ringColor, width: 2.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
