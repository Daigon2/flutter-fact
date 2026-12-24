/// Der Creator auf der Hauptkarte (P107): „Hier weiß ich was“ nach einem langen
/// Druck und die eigenen eingereichten Geschichten als blasse Ballons.
///
/// Der Knopf liegt als Widget über der Karte. Die Geschichten liegen in ihr, als
/// eigene Überlagerung unter den Fakten: so bekommt ein Fakt oder eine Gruppe
/// darüber den Tipp. Unter die Fakten selbst mischen sie sich nirgends: kein
/// Sammeln, kein Abstand, keine Münzen.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_story_images.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Hier weiß ich was“: ein langer Druck stellt den eigenen Ballon an die
/// Stelle, ein Tipp darauf öffnet den Creator dort.
///
/// Erst fragen, dann öffnen: ein langer Druck passiert auch aus Versehen, und
/// ein Vollbild, das niemand wollte, ist ärgerlicher als ein Tipp mehr.
class CreatorMapPrompt extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const CreatorMapPrompt({
    required this.isEnabled,
    required this.onOpen,
    this.closesOn,
    super.key,
  });

  /// Ob ein langer Druck gerade etwas bedeutet. Nicht während einer Jagd, auf
  /// einem Weg oder im Rundgang.
  final bool isEnabled;

  /// Öffnet den Creator mit der Stelle.
  final ValueChanged<CreatorSpotEntry> onOpen;

  /// Meldet sich, wenn jemand etwas anderes will: einen Ballon in der Nähe
  /// antippt oder an einem Fakt ankommt.
  final Listenable? closesOn;

  /// „Hier weiß ich was“.
  static const Key openKey = Key('creator-map-open');

  /// Das Kreuz daneben.
  static const Key closeKey = Key('creator-map-close');

  /// Die Fläche mit beiden.
  static const Key cardKey = Key('creator-map-card');

  @override
  ConsumerState<CreatorMapPrompt> createState() => _CreatorMapPromptState();
}

class _CreatorMapPromptState extends ConsumerState<CreatorMapPrompt> {
  static const double _head = 48;

  /// So viel bleibt oben für Stadt, Münzen und Level frei, bei großer Schrift
  /// mehr.
  static const double _chrome = 104;
  static const double _tallChrome = 240;

  late final List<StreamSubscription<Object?>> _heard;
  ({MapPosition at, bool isExact})? _spot;

  @override
  void initState() {
    super.initState();
    final MapHost host = ref.read(mapHostProvider);
    _heard = <StreamSubscription<Object?>>[
      host.longPresses.listen(_onPress),
      // Wer etwas auf der Karte antippt, will jetzt das.
      host.pointTaps.listen((MapOverlayPointTap _) => _dismiss()),
      host.groupTaps.listen((MapOverlayGroupTap _) => _dismiss()),
    ];
    widget.closesOn?.addListener(_dismiss);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ein anderer Reiter: der Zweig der Karte lebt weiter, nur sein
    // `TickerMode` ist aus. Der Knopf soll danach nicht mehr dastehen.
    if (!TickerMode.valuesOf(context).enabled) {
      _spot = null;
    }
  }

  @override
  void didUpdateWidget(CreatorMapPrompt old) {
    super.didUpdateWidget(old);
    if (!widget.isEnabled) {
      _spot = null;
    }
    if (old.closesOn != widget.closesOn) {
      old.closesOn?.removeListener(_dismiss);
      widget.closesOn?.addListener(_dismiss);
    }
  }

  @override
  void dispose() {
    widget.closesOn?.removeListener(_dismiss);
    for (final StreamSubscription<Object?> heard in _heard) {
      unawaited(heard.cancel());
    }
    super.dispose();
  }

  void _onPress(MapPosition at) {
    if (!widget.isEnabled) {
      return;
    }
    unawaited(HapticFeedback.mediumImpact());
    final double zoom = ref.read(mapHostProvider).camera?.zoom ?? 0;
    setState(() => _spot = (at: at, isExact: zoom >= creatorPlaceMinZoom));
  }

  void _dismiss() {
    if (mounted && _spot != null) {
      setState(() => _spot = null);
    }
  }

  void _open(MapPosition at, {required bool isExact}) {
    _dismiss();
    widget.onOpen(
      CreatorSpotEntry(
        StoryPlace.picked(latitude: at.latitude, longitude: at.longitude),
        isExact: isExact,
      ),
    );
  }

  void _openCentre() {
    final MapCameraView? camera = ref.read(mapHostProvider).camera;
    if (camera != null) {
      _open(camera.center, isExact: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEnabled) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final ({MapPosition at, bool isExact})? spot = _spot;
    if (spot == null) {
      // Mit eingeschaltetem Vorleser erreicht kein langer Druck die Karte. Der
      // Knopf steht nur im Vorlesebaum; ein Finger trifft weiter die Karte.
      return Center(
        child: Semantics(
          container: true,
          button: true,
          label: strings.text('creator.map.center'),
          onTap: _openCentre,
          child: const SizedBox.square(dimension: 48),
        ),
      );
    }
    return _OnMap(
      position: spot.at,
      builder: (BuildContext context, Offset? at) =>
          _prompt(context, strings, spot, at),
    );
  }

  Widget _prompt(
    BuildContext context,
    AppStrings strings,
    ({MapPosition at, bool isExact}) spot,
    Offset? at,
  ) {
    if (at == null) {
      return const SizedBox.shrink();
    }
    if (!(Offset.zero & MediaQuery.sizeOf(context)).contains(at)) {
      // Aus dem Bild geschoben heißt nicht gemeint.
      WidgetsBinding.instance.addPostFrameCallback((_) => _dismiss());
      return const SizedBox.shrink();
    }
    void open() => _open(spot.at, isExact: spot.isExact);
    const CreatorBalloon balloon = CreatorBalloon(headSize: _head);
    final FactColors colors = context.factColors;
    return Stack(
      children: <Widget>[
        Positioned(
          left: at.dx - balloon.size.width / 2,
          top: at.dy - balloon.groundY,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: CreatorGroundRing(
                Offset(balloon.size.width / 2, balloon.groundY),
              ),
              child: balloon,
            ),
          ),
        ),
        Positioned(
          left: at.dx - _head / 2,
          top: at.dy - balloon.groundY + balloon.headY - _head / 2,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: open,
            child: const SizedBox.square(dimension: _head),
          ),
        ),
        Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _BesideBalloon(
              at: at,
              above: balloon.groundY - balloon.headY + _head / 2 + 8,
              top:
                  MediaQuery.paddingOf(context).top +
                  (hasCreatorLargeText(context) ? _tallChrome : _chrome),
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
            child: Material(
              key: CreatorMapPrompt.cardKey,
              color: colors.surface,
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.all(Radius.circular(24)),
                side: BorderSide(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Semantics(
                      container: true,
                      button: true,
                      child: InkWell(
                        key: CreatorMapPrompt.openKey,
                        onTap: open,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 10, 4, 10),
                            child: Align(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: KeepWordsWhole(
                                child: Text(
                                  strings.text('creator.hint.title'),
                                  textScaler: MediaQuery.textScalerOf(context)
                                      .clamp(
                                        maxScaleFactor: creatorHeadingMaxScale,
                                      ),
                                  style: FactTypography.emphasis.copyWith(
                                    fontSize: 16,
                                    color: colors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  CreatorRoundButton(
                    key: CreatorMapPrompt.closeKey,
                    icon: Icons.close,
                    label: strings.text('common.close'),
                    onPressed: _dismiss,
                    isFlat: true,
                    color: colors.ink2,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Über dem Ballon, und wo dort kein Platz ist, darunter. Nie halb im Rand.
class _BesideBalloon extends SingleChildLayoutDelegate {
  const _BesideBalloon({
    required this.at,
    required this.above,
    required this.top,
    required this.bottom,
  });

  final Offset at;
  final double above;
  final double top;
  final double bottom;

  static const double _side = 12;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - 2 * _side),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final double over = at.dy - above - child.height;
    return Offset(
      (at.dx - child.width / 2).clamp(
        _side,
        math.max(_side, size.width - _side - child.width),
      ),
      (over < top ? at.dy + 16 : over).clamp(
        0,
        math.max(0, size.height - bottom - child.height),
      ),
    );
  }

  @override
  bool shouldRelayout(_BesideBalloon old) =>
      old.at != at ||
      old.above != above ||
      old.top != top ||
      old.bottom != bottom;
}

/// Die eigenen Geschichten, die bei der Redaktion liegen. Nur die eigene Person
/// sieht sie; nach der Freigabe steht dort der Fakt.
///
/// Dieses Widget zeichnet nichts, es legt sie in die Karte. Wie die Ballons der
/// Fakten sind sie dort für einen Vorleser nicht erreichbar; er findet sie unter
/// „Meine Geschichten“.
class CreatorMapStories extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const CreatorMapStories({
    required this.isShown,
    required this.onOpen,
    this.below,
    super.key,
  });

  /// Nicht während einer Jagd: dort zählt nur die nächste Station.
  final bool isShown;

  /// Öffnet eine zum Lesen.
  final ValueChanged<String> onOpen;

  /// Die Überlagerung, unter der sie liegen. Steht fest, solange es dieses
  /// Widget gibt.
  final String? below;

  /// Von mittlerer Höhe: nur der Ballon.
  static const String farOverlayId = 'submissions.far';

  /// Aus der Nähe: mit „Wird geprüft“.
  static const String nearOverlayId = 'submissions.near';

  /// Darunter zeigt die Karte Städte statt Ballons.
  static const double minZoom = 11;

  /// Ab hier ist neben den Ballons Platz für Schrift.
  static const double tagZoom = 14;

  @override
  ConsumerState<CreatorMapStories> createState() => _CreatorMapStoriesState();
}

class _CreatorMapStoriesState extends ConsumerState<CreatorMapStories>
    with WidgetsBindingObserver {
  late final MapHost _host;
  late final StreamSubscription<MapOverlayPointTap> _taps;

  /// Die Bilder, die die Karte schon hat.
  final Set<String> _drawn = <String>{};

  /// Zählt jede Änderung: ein Bild, das erst danach fertig wird, gilt nicht
  /// mehr.
  int _turn = 0;
  bool _isOnMap = false;

  /// Was zuletzt auf die Karte sollte: welche Liste, in welchem Aussehen.
  Object? _asked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _host = ref.read(mapHostProvider);
    _taps = _host.pointTaps.listen(_onTap);
    ref
      ..listenManual(storiesOnMapProvider, (_, _) => _show())
      ..listenManual(appStringsProvider, (_, _) => _show());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Farben, Schriftgröße und Raster stecken in den Bildern.
    _show();
  }

  @override
  void didUpdateWidget(CreatorMapStories old) {
    super.didUpdateWidget(old);
    if (old.isShown != widget.isShown) {
      _show();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_taps.cancel());
    _clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Vielleicht hat die Redaktion inzwischen entschieden.
      ref.read(storiesOnMapRefreshProvider).onResume();
    }
  }

  void _onTap(MapOverlayPointTap tap) {
    if (tap.overlayId == CreatorMapStories.farOverlayId ||
        tap.overlayId == CreatorMapStories.nearOverlayId) {
      widget.onOpen(tap.pointId);
    }
  }

  void _clear() {
    _turn++;
    _asked = null;
    if (_isOnMap) {
      _isOnMap = false;
      _host
        ..removeOverlay(CreatorMapStories.farOverlayId)
        ..removeOverlay(CreatorMapStories.nearOverlayId);
    }
  }

  void _show() {
    final List<MySubmission> stories = widget.isShown
        ? ref.read(storiesOnMapProvider)
        : const <MySubmission>[];
    if (stories.isEmpty) {
      _clear();
      return;
    }
    final AppStrings strings = ref.read(appStringsProvider);
    final CreatorStoryImages images = CreatorStoryImages(
      isDark: Theme.of(context).brightness == Brightness.dark,
      languageCode: strings.language.code,
      tag: strings.text('creator.sent.tag'),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    final Object asked = (stories, images.idOf(null, hasTag: true));
    if (asked == _asked) {
      // Ein Farbwechsel meldet sich mit jedem Bild seines Übergangs.
      return;
    }
    _asked = asked;
    reportDetached(
      _put(stories, images, ++_turn),
      origin: 'creator.map.stories',
    );
  }

  Future<void> _put(
    List<MySubmission> stories,
    CreatorStoryImages images,
    int turn,
  ) async {
    final Set<String?> categories = <String?>{
      for (final MySubmission story in stories) story.categoryId,
    };
    final List<MapOverlayImage> fresh = <MapOverlayImage>[
      for (final String? category in categories)
        for (final bool hasTag in const <bool>[false, true])
          if (!_drawn.contains(images.idOf(category, hasTag: hasTag)))
            await images.draw(category, hasTag: hasTag),
    ];
    if (!mounted || turn != _turn) {
      return;
    }
    if (fresh.isNotEmpty) {
      _host.registerOverlayImages(fresh);
      _drawn.addAll(<String>[
        for (final MapOverlayImage image in fresh) image.styleId,
      ]);
    }
    MapOverlay overlay({required bool hasTag}) => MapOverlay(
      id: hasTag
          ? CreatorMapStories.nearOverlayId
          : CreatorMapStories.farOverlayId,
      points: <MapOverlayPoint>[
        for (final MySubmission story in stories)
          MapOverlayPoint(
            id: story.id,
            position: MapPosition(
              latitude: story.place!.latitude,
              longitude: story.place!.longitude,
            ),
            styleId: images.idOf(story.categoryId, hasTag: hasTag),
            state: story.state.name,
          ),
      ],
      minZoom: hasTag ? CreatorMapStories.tagZoom : CreatorMapStories.minZoom,
      maxZoom: hasTag ? null : CreatorMapStories.tagZoom,
      below: widget.below,
      hasFixedSize: true,
    );
    _isOnMap = true;
    _host
      ..setOverlay(overlay(hasTag: false))
      ..setOverlay(overlay(hasTag: true));
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Hält die Bildschirmlage von [position] aktuell, solange die Karte sich
/// bewegt.
class _OnMap extends ConsumerStatefulWidget {
  const _OnMap({required this.position, required this.builder});

  final MapPosition position;

  /// Bekommt die Lage, `null` solange sie unbekannt ist oder hinter dem
  /// Horizont liegt.
  final Widget Function(BuildContext context, Offset? at) builder;

  @override
  ConsumerState<_OnMap> createState() => _OnMapState();
}

class _OnMapState extends ConsumerState<_OnMap> {
  late final StreamSubscription<MapCameraView> _camera;
  Offset? _at;

  /// Höchstens eine Anfrage auf einmal; was dazwischen kommt, holt die nächste
  /// nach. Beim Schieben meldet die Karte jedes Bild.
  bool _isAsking = false;
  bool _isStale = false;

  @override
  void initState() {
    super.initState();
    _camera = ref.read(mapHostProvider).cameraChanges.listen((_) => _locate());
    _locate();
  }

  @override
  void didUpdateWidget(_OnMap old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      _at = null;
      _locate();
    }
  }

  @override
  void dispose() {
    unawaited(_camera.cancel());
    super.dispose();
  }

  void _locate() {
    if (_isAsking) {
      _isStale = true;
      return;
    }
    _isAsking = true;
    reportDetached(_ask(), origin: 'creator.map.projection');
  }

  Future<void> _ask() async {
    final MapPosition asked = widget.position;
    try {
      final List<MapScreenPoint?> found = await ref
          .read(mapHostProvider)
          .projectToScreen(<MapPosition>[asked]);
      if (!mounted || asked != widget.position) {
        return;
      }
      final double ratio = MediaQuery.devicePixelRatioOf(context);
      setState(() {
        _at = switch (found.firstOrNull) {
          final MapScreenPoint point when point.isInFrontOfCamera => Offset(
            point.xInScreenPixels / ratio,
            point.yInScreenPixels / ratio,
          ),
          _ => null,
        };
      });
    } finally {
      _isAsking = false;
      if (mounted && _isStale) {
        _isStale = false;
        _locate();
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _at);
}
