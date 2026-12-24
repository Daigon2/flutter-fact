import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_search.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So nah muss die Karte sein, damit ein Ort gilt. Weiter weg misst ein
/// Bildpunkt mehrere Meter, und gesammelt wird später im Umkreis von 50 m.
const double creatorPlaceMinZoom = 15;

/// So nah beginnt die Karte an einem bekannten Punkt.
const double creatorPlaceCloseZoom = 17;

/// Der Blick auf eine bekannte Stelle.
MapCameraView creatorCloseUp(
  double latitude,
  double longitude, [
  double zoom = creatorPlaceCloseZoom,
]) => MapCameraView(
  center: MapPosition(latitude: latitude, longitude: longitude),
  zoom: zoom,
  bearing: 0,
  pitch: 0,
);

/// Wie nah die Karte an einen Suchtreffer fährt: an ein Haus ganz, an eine
/// Stadt so, dass man sie noch sieht.
double creatorZoomFor(FoundPlaceKind kind) => switch (kind) {
  FoundPlaceKind.spot => 17.5,
  FoundPlaceKind.street => 16.5,
  FoundPlaceKind.district => 14.5,
  FoundPlaceKind.city => 13,
  FoundPlaceKind.region => 9,
};

/// „Wo?“ (P99, P107): eine Adresse suchen, die Karte schieben oder auf die
/// Stelle tippen. Der Ballon steht fest in der Mitte.
///
/// Wer die Karte nicht sieht oder nicht ziehen kann, erreicht jeden Punkt über
/// die Suche und die Aktionen des Vorlesers („200 m nach Norden“). Sichtbare
/// Pfeiltasten gibt es nicht mehr (Janek, 22.12.2026).
///
/// Diese Schicht liegt über der Landkarte und lässt Tipps durch.
class CreatorWhere extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const CreatorWhere({
    required this.picker,
    required this.attribution,
    required this.onBack,
    required this.onDone,
    this.closesPage = true,
    super.key,
  });

  /// Die Karte darunter.
  final MapSpotPicker picker;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Zurück, wenn keine Suche offen ist.
  final VoidCallback onBack;

  /// Der Ort steht im Entwurf.
  final VoidCallback onDone;

  /// Ob Zurück die Seite schließt oder nur diesen Schritt.
  final bool closesPage;

  /// „Diesen Ort nehmen“, weit weg „Näher heran“, ohne bekannten Ort „Adresse
  /// suchen“.
  static const Key confirmKey = Key('creator-next');

  /// Name und Stadt der Stelle unter dem Ballon.
  static const Key placeKey = Key('creator-where-place');

  /// Die Karte für Vorleser.
  static const Key mapKey = Key('creator-where-map');

  /// Der Ballon hebt sich um so viele Punkte, solange die Karte wandert.
  static const double lift = 9;

  @override
  ConsumerState<CreatorWhere> createState() => _CreatorWhereState();
}

class _CreatorWhereState extends ConsumerState<CreatorWhere> {
  /// So lange steht die Karte still, bevor sie nach dem Namen gefragt wird. Eine
  /// Frage kostet am Gerät bis zu 0,3 s.
  static const Duration _rest = Duration(milliseconds: 220);

  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  final List<StreamSubscription<void>> _streams = <StreamSubscription<void>>[];

  /// Hält die Ortung wach. Erst wenn sie gebraucht wird: wer schon einen Ort
  /// gewählt hat, wird hier nicht nach dem Standort gefragt.
  ProviderSubscription<AsyncValue<CreatorFix>>? _fix;

  /// Die letzte Messung. Sie bleibt, solange eine neue läuft.
  CreatorFix? _own;

  /// „Mein Standort“ ist getippt, die Ortung läuft noch.
  bool _wantsOwn = false;
  bool _isMoving = false;

  /// Der gewählte Suchtreffer, solange der Ballon noch dort steht.
  FoundPlace? _hit;

  /// Die getippte Hausnummer, wenn [_hit] sie nicht hat.
  String? _unknownNumber;

  /// Was die Karte zur Stelle sagt, und ob die Antwort noch aussteht.
  String? _name;
  Timer? _ask;

  MapSpotPicker get _picker => widget.picker;

  @override
  void initState() {
    super.initState();
    final StoryPlace? chosen = ref.read(creatorDraftProvider).place;
    if (chosen == null) {
      _listenToFix();
    } else if (_isOver(chosen.latitude, chosen.longitude)) {
      _name = chosen.name;
    }
    _focus.addListener(_onFocus);
    _streams
      ..add(_picker.settled.listen(_onSettled))
      ..add(_picker.moving.listen(_onMoving));
    if (_name == null) {
      _askSoon();
    }
  }

  @override
  void dispose() {
    for (final StreamSubscription<void> stream in _streams) {
      unawaited(stream.cancel());
    }
    _ask?.cancel();
    _fix?.close();
    _focus.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Ob der Ballon über dieser Stelle steht. Die Karte rundet ihre Mitte.
  bool _isOver(double latitude, double longitude) =>
      _picker.view.center.distanceInMetersTo(
        MapPosition(latitude: latitude, longitude: longitude),
      ) <
      2;

  MapPosition? get _ownPosition => switch (_own) {
    final CreatorFix own => MapPosition(
      latitude: own.latitude,
      longitude: own.longitude,
    ),
    null => null,
  };

  bool get _isAtOwn =>
      (_ownPosition?.distanceInMetersTo(_picker.view.center) ?? 1) < 1;

  static MapCameraView _closeUpOf(CreatorFix own) =>
      creatorCloseUp(own.latitude, own.longitude);

  void _listenToFix() =>
      _fix = ref.listenManual(creatorPositionProvider, _onFix);

  void _onFix(AsyncValue<CreatorFix>? previous, AsyncValue<CreatorFix> next) {
    if (next case AsyncData<CreatorFix>(
      value: final CreatorFix own,
      isLoading: false,
    )) {
      _own = own;
      // Ungefragt nur, wenn niemand die Karte bewegt hat.
      if (_wantsOwn || _picker.isUntouched) {
        _wantsOwn = false;
        _show(_closeUpOf(own));
      }
    }
    setState(() {});
  }

  void _onFocus() => setState(() {});

  void _onMoving(bool moving) {
    setState(() => _isMoving = moving);
    if (moving) {
      _ask?.cancel();
    } else {
      unawaited(HapticFeedback.selectionClick());
      _askSoon();
    }
  }

  void _onSettled(MapCameraView view) {
    final FoundPlace? hit = _hit;
    final bool isAtHit = hit != null && _isOver(hit.latitude, hit.longitude);
    setState(() {
      // Wer die Karte weiterschiebt, will nicht mehr zum eigenen Standort. An
      // der letzten Messung steht sie, weil dort auf die neue gewartet wird.
      _wantsOwn = _wantsOwn && _isAtOwn;
      _hit = isAtHit ? hit : null;
      _name = isAtHit ? hit.name : null;
    });
    _remember();
    _askSoon();
  }

  void _askSoon() {
    _ask?.cancel();
    _ask = Timer(_rest, () => unawaited(_askMap()));
  }

  /// Fragt die geladene Karte, wie die Stelle heißt. Ein Suchtreffer weiß es
  /// schon, und von weit weg ist die nächste Straße Zufall.
  Future<void> _askMap() async {
    if (_isMoving || _hit != null || !_isClose) {
      return;
    }
    final MapCameraView asked = _picker.view;
    final MapSpotName? spot = await _picker.nameHere(
      ref.read(appLanguageProvider).code,
    );
    if (!mounted || spot == null || _picker.view != asked) {
      return;
    }
    setState(() => _name = creatorSpotName(spot, ref.read(appStringsProvider)));
    _remember();
  }

  bool get _isClose => _picker.view.zoom >= creatorPlaceMinZoom;

  StoryPlace get _spot => StoryPlace.picked(
    latitude: _picker.view.center.latitude,
    longitude: _picker.view.center.longitude,
    name: _name,
  );

  /// Legt die Stelle sofort in den Entwurf, damit eine Zurück-Geste sie nicht
  /// verliert. Den eigenen Standort nicht: der kommt erst mit dem Knopf hinein.
  /// Blendet dieser Schritt gerade aus, gilt sein Ort nicht mehr.
  void _remember() {
    if (ref.read(creatorDraftProvider).step != StoryStep.place) {
      return;
    }
    if (_isClose && !_picker.isUntouched && !_isAtOwn) {
      _edit((StoryDraft draft) => draft.copyWith(place: _spot));
    }
  }

  void _edit(StoryDraft Function(StoryDraft draft) change) =>
      unawaited(ref.read(creatorDraftProvider.notifier).edit(change));

  /// Jeder Tipp misst neu: wer weitergegangen ist, steht nicht mehr dort, wo
  /// die erste Messung war. Bis dahin zeigt die Karte die letzte.
  void _goToOwn() {
    if (_fix == null) {
      _listenToFix();
    } else {
      unawaited(ref.read(creatorPositionProvider.notifier).measure());
    }
    setState(() => _wantsOwn = true);
    if (_own case final CreatorFix own) {
      _show(_closeUpOf(own));
    }
  }

  void _show(MapCameraView view) {
    if (!mounted) {
      return;
    }
    // Über Land zu fahren dauerte und lüde alle Kacheln dazwischen.
    final bool isNear =
        _picker.view.center.distanceInMetersTo(view.center) < 20000;
    reportDetached(
      _picker.show(
        view,
        animated: isNear && !MediaQuery.disableAnimationsOf(context),
      ),
      origin: 'creator.where.show',
    );
  }

  void _take(FoundPlace place) {
    final TypedAddress? typed = TypedAddress.of(_search.text);
    _unknownNumber = typed != null && typed.missesNumber(place)
        ? typed.number
        : null;
    _closeSearch();
    _hit = place;
    _show(
      creatorCloseUp(
        place.latitude,
        place.longitude,
        creatorZoomFor(place.kind),
      ),
    );
  }

  void _closeSearch() {
    _focus.unfocus();
    _clearSearch();
  }

  bool get _isSearching => _focus.hasFocus || _search.text.isNotEmpty;

  /// Wer die Karte anfasst, will sie und nicht mehr die Suche. Bliebe die
  /// offen, fehlte der Knopf, der die gewählte Stelle nimmt (E-332). Eine
  /// Fahrt, die niemand angestoßen hat, kommt hier nicht vorbei.
  void _onMapTouched() {
    if (_isSearching) {
      _closeSearch();
    }
  }

  void _clearSearch() {
    _search.clear();
    ref.read(placeSuggestionsProvider.notifier).clear();
    setState(() {});
  }

  /// Die Karte zeigt noch den Anfang, und der ist kein Ort: heranzoomen führte
  /// irgendwohin.
  bool get _needsAddress =>
      !_isClose &&
      _picker.isUntouched &&
      ref.watch(placeSearchProvider) != null;

  void _zoomIn() {
    final MapCameraView view = _picker.view;
    _show(mapSpotZoomed(view, math.min(3, creatorPlaceCloseZoom - view.zoom)));
  }

  void _confirm() {
    _edit((StoryDraft draft) => draft.copyWith(place: _spot));
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Die Suche lebt mit dem Schritt, nicht nur mit der offenen Liste.
    ref.watch(placeSuggestionsProvider);
    final bool isSearching = _isSearching;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bool isTight = isCreatorTight(context);
    return PopScope(
      canPop: !isSearching && widget.closesPage,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) {
          return;
        }
        if (isSearching) {
          _closeSearch();
        } else {
          widget.onBack();
        }
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final Offset middle = box.biggest.center(Offset.zero);
          final double side = 12 + sideRoom(box.maxWidth - 24);
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                // Hört mit und lässt die Berührung zur Karte durch.
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => _onMapTouched(),
                  child: _mapForReaders(strings),
                ),
              ),
              _balloon(middle),
              Positioned(
                left: side,
                right: side,
                bottom: isSearching
                    ? math.max(keyboard, safe.bottom) + 4
                    : math.max(safe.bottom, 12) + 4,
                child: ConstrainedBox(
                  // Die Karte unten reicht nie bis an den Ballon.
                  constraints: BoxConstraints(
                    maxHeight: math.max(
                      0,
                      middle.dy - safe.bottom - (isTight ? 32 : 48),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        // Bei doppelter Schrift füllte der Nachweis die halbe
                        // Karte. Er bleibt vollständig, wächst aber nicht voll
                        // mit.
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: widget.attribution,
                        ),
                      ),
                      if (!isSearching) ...<Widget>[
                        const SizedBox(height: 6),
                        Flexible(child: _card(strings)),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                top: safe.top + 8,
                left: side,
                right: side,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(
                      120,
                      box.maxHeight - safe.top - 8 - keyboard - 60,
                    ),
                  ),
                  child: CreatorSearch(
                    controller: _search,
                    focus: _focus,
                    isOpen: isSearching,
                    mapCenter: () =>
                        _picker.view.zoom < 6 ? null : _picker.view.center,
                    own: _ownPosition,
                    onBack: isSearching ? _closeSearch : widget.onBack,
                    onOwn: _goToOwn,
                    onClear: _clearSearch,
                    onTake: _take,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _mapForReaders(AppStrings strings) {
    final String step = formatCreatorDistance(
      mapSpotStepInMeters(_picker.view),
      ref.watch(appLanguageProvider),
    );
    CustomSemanticsAction move(String key) => CustomSemanticsAction(
      label: strings.text(key, params: <String, String>{'distance': step}),
    );
    void show(MapCameraView view) {
      _onMapTouched();
      _show(view);
    }

    return Semantics(
      key: CreatorWhere.mapKey,
      container: true,
      label: strings.text('creator.where.map'),
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        for (final (MapSpotDirection direction, String key)
            in <(MapSpotDirection, String)>[
              (MapSpotDirection.north, 'creator.place.north'),
              (MapSpotDirection.east, 'creator.place.east'),
              (MapSpotDirection.south, 'creator.place.south'),
              (MapSpotDirection.west, 'creator.place.west'),
            ])
          move(key): () => show(mapSpotStepped(_picker.view, direction)),
        CustomSemanticsAction(
          label: strings.text('creator.place.zoomIn'),
        ): () =>
            show(mapSpotZoomed(_picker.view, 1)),
        CustomSemanticsAction(
          label: strings.text('creator.place.zoomOut'),
        ): () =>
            show(mapSpotZoomed(_picker.view, -1)),
      },
      child: const SizedBox.expand(),
    );
  }

  Widget _balloon(Offset middle) {
    const double headSize = 64;
    const CreatorBalloon still = CreatorBalloon(headSize: headSize);
    return Positioned(
      left: middle.dx - still.size.width / 2,
      top: middle.dy - still.groundY,
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: CreatorGroundRing(
            Offset(still.size.width / 2, still.groundY),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _isMoving ? CreatorWhere.lift : 0),
            duration: creatorMotion(context, 160),
            curve: creatorCurve,
            builder: (_, double rise, _) =>
                CreatorBalloon(headSize: headSize, rise: rise),
          ),
        ),
      ),
    );
  }

  Widget _card(AppStrings strings) {
    final FactColors colors = context.factColors;
    final bool isTight = isCreatorTight(context);
    final MapPosition at = _picker.view.center;
    final String? city = ref
        .watch(creatorCityAtProvider)(at.latitude, at.longitude)
        ?.name;
    final AsyncValue<CreatorFix>? fix = _fix?.read();
    final bool isLocating = _wantsOwn && (fix?.isLoading ?? false);
    final bool isLost = _wantsOwn && !isLocating && (fix?.hasError ?? false);
    final bool needsAddress = _needsAddress;
    // Ohne Namen trägt die Überschrift selbst die Frage.
    final bool hasName = _isClose || _name != null;
    final CreatorPlaceTitle title = _isClose
        ? creatorPlaceTitle(
            strings,
            latitude: at.latitude,
            longitude: at.longitude,
            name: _name,
            city: city,
          )
        : (
            heading: _name ?? strings.text('creator.where.question'),
            detail: strings.text('creator.place.tooFar'),
          );
    // Ohne Städteliste ist „keine Stadt“ keine Auskunft, sondern Unwissen.
    final bool isOutside =
        _isClose && city == null && ref.watch(creatorCitiesKnownProvider);
    final Widget closer = CreatorQuietButton(
      label: strings.text('creator.place.closer'),
      onPressed: _zoomIn,
    );
    return DecoratedBox(
      decoration: creatorCard(colors),
      child: Padding(
        padding: isTight
            ? const EdgeInsets.fromLTRB(16, 12, 16, 14)
            // Der zweite Weg darunter bringt seinen Rand mit.
            : EdgeInsets.fromLTRB(20, 16, 20, needsAddress ? 8 : 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AnimatedOpacity(
                      // Beim Schieben gilt der alte Name nicht mehr ganz.
                      opacity: _isMoving ? 0.4 : 1,
                      duration: creatorMotion(context, 120),
                      child: Semantics(
                        key: CreatorWhere.placeKey,
                        liveRegion: !_isMoving,
                        container: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (hasName) ...<Widget>[
                              CreatorKicker(
                                strings.text('creator.where.question'),
                              ),
                              const SizedBox(height: 2),
                            ],
                            CreatorHeadline(
                              title.heading,
                              size: 24,
                              keepsWords: true,
                            ),
                            const SizedBox(height: 4),
                            KeepWordsWhole(
                              child: Text(
                                _isClose && _isAtOwn
                                    ? '${title.detail} · '
                                          '${strings.text('creator.locationYours')}'
                                    : title.detail,
                                style: creatorText(colors),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isLocating || isLost)
                      _note(
                        strings.text(
                          isLocating
                              ? 'creator.locationSearching'
                              : 'creator.place.ownMissing',
                        ),
                        colors,
                      )
                    else if (_hit != null && _unknownNumber != null)
                      _note(
                        strings.text(
                          'creator.where.noNumber',
                          params: <String, String>{'number': _unknownNumber!},
                        ),
                        colors,
                      )
                    else if (isOutside)
                      _note(strings.text('creator.place.outside'), colors)
                    else if (_isClose && !isTight)
                      _note(strings.text('creator.where.adjust'), colors),
                    // Ist es eng, scrollt der zweite Weg mit dem Text.
                    if (needsAddress && isTight) closer,
                  ],
                ),
              ),
            ),
            SizedBox(height: isTight ? 8 : 14),
            // In einer Zeile, sonst nähme er bei doppelter Schrift dem Namen
            // des Orts den Platz.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: creatorHeadingMaxScale,
              child: PrimaryButton(
                key: CreatorWhere.confirmKey,
                label: strings.text(
                  _isClose
                      ? 'creator.place.confirm'
                      : needsAddress
                      ? 'creator.where.address'
                      : 'creator.place.closer',
                ),
                onPressed: _isClose
                    ? _confirm
                    : needsAddress
                    ? _focus.requestFocus
                    : _zoomIn,
              ),
            ),
            if (needsAddress && !isTight) ...<Widget>[
              const SizedBox(height: 6),
              closer,
            ],
          ],
        ),
      ),
    );
  }

  Widget _note(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: KeepWordsWhole(child: Text(text, style: creatorText(colors))),
  );
}
