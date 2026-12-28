/// „Wo geht’s los?“ mit ihren Nebenwegen: suchen und auf der Karte zeigen.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/tours/application/tour_candidates.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_choices.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bis hierhin sagt eine Zeile Gehminuten, darüber Kilometer.
const double _onFootMeters = 3000;

/// Höchstens vier Startpunkte. Antippen wählt und führt weiter.
class TourStartQuestion extends ConsumerWidget {
  /// Erzeugt sie.
  const TourStartQuestion({
    required this.wish,
    required this.onAskLocation,
    super.key,
  });

  /// Die Antworten.
  final TourPlanning wish;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourStart? start = wish.start;
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    final TourStartChoices choices = ref.watch(
      tourStartChoicesProvider(wish.wantsHighlights),
    );
    Widget spot(TourSpotChoice choice, AppSymbol symbol, {String? why}) {
      final List<String> detail = <String>[
        ?why,
        if (choice.meters case final double meters) _distance(meters, strings),
      ];
      return StepChoice(
        leading: InkSymbol(symbol),
        title: choice.spot.nameIn(strings.language.code),
        detail: detail.isEmpty ? null : detail.join(', '),
        isChosen: start?.spotId == choice.spot.id,
        onTap: () => planning.choose(choice.spot.start),
      );
    }

    final bool isElsewhere = switch (start?.kind) {
      TourStartKind.search || TourStartKind.mapPoint => true,
      _ => false,
    };
    return Column(
      children: <Widget>[
        if (choices.highlights case final TourSpotChoice center)
          spot(
            center,
            BookSymbols.star,
            why: strings.text('walk.start.highlights'),
          ),
        _own(ref, strings, planning),
        for (final TourSpotChoice choice in choices.near)
          spot(choice, AppSymbols.pin),
        StepChoice(
          leading: const InkSymbol(BookSymbols.magnifier),
          title: strings.text('walk.elsewhere'),
          detail: isElsewhere
              ? tourStartName(start!, wish.startName, strings)
              : strings.text('walk.start.elsewhereSub'),
          isChosen: isElsewhere,
          onTap: planning.openSearch,
        ),
      ],
    );
  }

  static String _distance(double meters, AppStrings strings) =>
      meters <= _onFootMeters
      ? strings.plural(
          'walk.start.onFoot',
          tourWalkMinutes(meters).round().clamp(1, 1000),
        )
      : strings.text(
          'walk.start.away',
          params: <String, String>{
            'distance': distanceText(meters, strings.language),
          },
        );

  Widget _own(
    WidgetRef ref,
    AppStrings strings,
    TourPlanningNotifier planning,
  ) {
    final bool isChosen = wish.start?.kind == TourStartKind.own;
    final TourLocationAccess access = ref.watch(tourLocationAccessProvider);
    final TourFix? fix = ref.watch(tourFreshFixProvider(TourFix.freshFor));
    if (fix == null && access != TourLocationAccess.granted) {
      return StepChoice(
        leading: const InkSymbol(OutingSymbols.position),
        title: strings.text('walk.start.share'),
        detail: access == TourLocationAccess.off
            ? strings.text('walk.start.off')
            : null,
        onTap: onAskLocation,
      );
    }
    return StepChoice(
      leading: const InkSymbol(OutingSymbols.position),
      title: strings.text('walk.start.here'),
      detail: fix == null
          ? '${strings.text('walk.searching')} …'
          : fix.isPrecise
          ? null
          : strings.text('walk.start.imprecise'),
      isChosen: isChosen,
      onTap: fix != null && fix.isPrecise ? planning.chooseOwn : null,
    );
  }
}

/// Nimmt einen Startpunkt entgegen, mit Namen, wenn er einen hat.
typedef TourStartChosen = void Function(TourStart start, {String? name});

/// Bekannte Startpunkte und Adressen. Geschichten findet sie nie, das verriete
/// Titel. Der Planer der Rallye fragt damit nach dem Treffpunkt.
class TourStartSearch extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourStartSearch({
    required this.onChoose,
    required this.onPin,
    super.key,
  });

  /// Ein Treffer ist gewählt.
  final TourStartChosen onChoose;

  /// „Auf der Karte wählen“.
  final VoidCallback onPin;

  /// Das Suchfeld.
  static const Key fieldKey = Key('tour-start-search');

  /// So viele Treffer stehen höchstens da.
  static const int most = 6;

  static const int _longest = 120;

  @override
  ConsumerState<TourStartSearch> createState() => _TourStartSearchState();
}

class _TourStartSearchState extends ConsumerState<TourStartSearch> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _take(FoundPlace place) => widget.onChoose(
    TourStart(
      latitude: place.latitude,
      longitude: place.longitude,
      kind: TourStartKind.search,
    ),
    name: place.name,
  );

  void _takeSpot(TourStartSpot spot, String languageCode) =>
      widget.onChoose(spot.start, name: spot.nameIn(languageCode));

  void _type(String text) {
    final MapPosition? center = ref.read(mapHostProvider).camera?.center;
    ref
        .read(placeSuggestionsProvider.notifier)
        .type(
          text,
          languageCode: ref.read(appLanguageProvider).code,
          mapCenter: center == null
              ? null
              : (latitude: center.latitude, longitude: center.longitude),
        );
    setState(() {});
  }

  /// Die bekannten Orte, deren Name den Text enthält.
  List<TourStartSpot> _spots(String language) {
    return ref
        .watch(tourSpotsProvider)
        .where((TourStartSpot spot) => spot.isNamedLike(_text.text, language))
        .take(TourStartSearch.most)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool canSearch = ref.watch(placeSearchProvider) != null;
    final PlaceSearchState found = ref.watch(placeSuggestionsProvider);
    final bool isTyped = _text.text.trim().isNotEmpty;
    final List<TourStartSpot> spots = _spots(strings.language.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (canSearch) ...<Widget>[
          _field(strings, colors, spots, MediaQuery.textScalerOf(context)),
          const SizedBox(height: 10),
        ],
        if (!isTyped)
          StepChoice(
            leading: const InkSymbol(AppSymbols.foldedMap),
            title: strings.text('walk.start.onMap'),
            onTap: widget.onPin,
          ),
        for (final TourStartSpot spot in spots)
          StepChoice(
            leading: const InkSymbol(AppSymbols.pin),
            title: spot.nameIn(strings.language.code),
            onTap: () => _takeSpot(spot, strings.language.code),
          ),
        if (isTyped && found.status != PlaceSearchStatus.idle)
          ..._places(
            strings,
            colors,
            found,
            TourStartSearch.most - spots.length,
          ),
      ],
    );
  }

  List<Widget> _places(
    AppStrings strings,
    FactColors colors,
    PlaceSearchState found,
    int room,
  ) {
    final String? message = switch (found.status) {
      PlaceSearchStatus.nothing when room == TourStartSearch.most =>
        strings.text('tour.start.noResults'),
      PlaceSearchStatus.offline => strings.text('creator.where.offline'),
      PlaceSearchStatus.unavailable => strings.text(
        'creator.where.unavailable',
      ),
      PlaceSearchStatus.searching when found.places.isEmpty => strings.text(
        'creator.where.searching',
      ),
      _ => null,
    };
    return <Widget>[
      for (final FoundPlace place in found.places.take(room))
        StepChoice(
          leading: const InkSymbol(OutingSymbols.house),
          title: place.name,
          detail: place.detail.isEmpty ? null : place.detail,
          onTap: () => _take(place),
        ),
      if (message != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Text(message, style: tourText(colors)),
          ),
        ),
      if (found.status == PlaceSearchStatus.offline)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TourQuietButton(
            label: strings.text('creator.locationRetry'),
            onPressed: ref.read(placeSuggestionsProvider.notifier).retry,
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          strings.text(ref.watch(placeSearchCreditProvider)),
          style: tourText(colors, size: 12),
        ),
      ),
    ];
  }

  Widget _field(
    AppStrings strings,
    FactColors colors,
    List<TourStartSpot> spots,
    TextScaler textScaler,
  ) => TextField(
    key: TourStartSearch.fieldKey,
    controller: _text,
    autocorrect: false,
    textInputAction: TextInputAction.search,
    inputFormatters: <TextInputFormatter>[
      LengthLimitingTextInputFormatter(TourStartSearch._longest),
    ],
    onChanged: _type,
    onSubmitted: (_) {
      final PlaceSearchState found = ref.read(placeSuggestionsProvider);
      if (_text.text.trim().isEmpty) {
        return;
      }
      if (spots.firstOrNull case final TourStartSpot spot) {
        _takeSpot(spot, ref.read(appLanguageProvider).code);
      } else if (found.status == PlaceSearchStatus.found) {
        _take(found.places.first);
      }
    },
    style: FactTypography.bodyEmphasis.copyWith(
      fontSize: 16,
      color: colors.ink,
    ),
    decoration: InputDecoration(
      // Bei großer Schrift braucht er mehrere Zeilen.
      // Die Grundlinie richtet sich nach der getippten Schrift, und die ist
      // größer als die eingepasste. Ohne die Luft hängt er unten heraus.
      hint: Padding(
        padding: EdgeInsets.only(
          bottom: math.max(0, (textScaler.scale(16) - 16) * 0.7),
        ),
        child: WholeWordText(
          strings.text('tour.start.searchPh'),
          style: tourText(colors, size: 15),
        ),
      ),
      filled: true,
      fillColor: colors.surface2,
      suffixIcon: _text.text.isEmpty
          ? Icon(Icons.search, color: colors.ink2)
          : IconButton(
              tooltip: strings.text('creator.where.clear'),
              icon: Icon(Icons.close, color: colors.ink),
              onPressed: () {
                _text.clear();
                ref.read(placeSuggestionsProvider.notifier).clear();
                setState(() {});
              },
            ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: _border(colors.border2),
      focusedBorder: _border(colors.redText),
    ),
  );

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color),
  );
}

/// Was rund um die Nadel zu erzählen ist. Eine Zahl steht hier nie.
class TourPinQuestion extends ConsumerWidget {
  /// Erzeugt sie.
  const TourPinQuestion({required this.picker, super.key});

  /// Wohin die Nadel zeigt.
  final MapSpotPicker picker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: <Widget>[
        WholeWordText(
          strings.text('walk.start.moveMap'),
          style: tourText(colors),
        ),
        StreamBuilder<MapCameraView>(
          stream: picker.settled,
          initialData: picker.view,
          builder: (_, AsyncSnapshot<MapCameraView> view) => Semantics(
            container: true,
            liveRegion: true,
            child: WholeWordText(
              strings.text(
                'walk.around.${tourStoriesAround(view.data!.center, ref.watch(tourCandidatesProvider)).name}',
              ),
              style: tourHeading(colors, size: 16),
            ),
          ),
        ),
      ],
    );
  }
}

/// Nimmt den Ort unter der Nadel, „Hier starten“.
class TourPinAction extends ConsumerStatefulWidget {
  /// Erzeugt ihn.
  const TourPinAction({
    required this.picker,
    required this.label,
    required this.onChoose,
    super.key,
  });

  /// Wohin die Nadel zeigt.
  final MapSpotPicker picker;

  /// Was auf dem Knopf steht.
  final String label;

  /// Der Ort ist gewählt.
  final TourStartChosen onChoose;

  @override
  ConsumerState<TourPinAction> createState() => _TourPinActionState();
}

class _TourPinActionState extends ConsumerState<TourPinAction> {
  bool _isDone = false;

  Future<void> _useHere() async {
    if (_isDone) {
      return;
    }
    _isDone = true;
    final MapPosition at = widget.picker.view.center;
    // Der Name ist nur Zierde. Kommt er nicht gleich, geht es ohne ihn weiter.
    final MapSpotName? name = await widget.picker
        .nameHere(ref.read(appLanguageProvider).code)
        .timeout(const Duration(seconds: 1), onTimeout: () => null);
    if (mounted) {
      widget.onChoose(
        TourStart(
          latitude: at.latitude,
          longitude: at.longitude,
          kind: TourStartKind.mapPoint,
        ),
        name: name?.name,
      );
    }
  }

  @override
  Widget build(BuildContext context) => PrimaryButton(
    label: widget.label,
    onPressed: () => unawaited(_useHere()),
  );
}
