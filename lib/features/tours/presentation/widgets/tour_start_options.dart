/// Bekannte Orte, Suche und Karte: die drei Wege zu einem anderen Startpunkt.
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein gewählter Punkt auf der Karte mit seinem Namen, falls sie einen kennt.
typedef TourPickedStart = ({TourStart start, String? name});

/// Öffnet die Karte zum Zeigen. `null` heißt: abgebrochen.
typedef PickTourStart = Future<TourPickedStart?> Function();

/// Siehe Bibliothek.
class TourStartOptions extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourStartOptions({required this.onPickOnMap, super.key});

  /// „Auf der Karte antippen“.
  final PickTourStart onPickOnMap;

  /// Das Suchfeld.
  static const Key searchKey = Key('tour-start-search');

  /// So viele Orte stehen da, bevor jemand mehr will.
  static const int firstSpots = 4;

  @override
  ConsumerState<TourStartOptions> createState() => _TourStartOptionsState();
}

class _TourStartOptionsState extends ConsumerState<TourStartOptions> {
  final TextEditingController _text = TextEditingController();
  bool _showsAll = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  TourPlanningNotifier get _planning => ref.read(tourPlanningProvider.notifier);

  void _take(FoundPlace place) => _planning.choose(
    TourStart(
      latitude: place.latitude,
      longitude: place.longitude,
      kind: TourStartKind.search,
    ),
    name: place.name,
  );

  Future<void> _pick() async {
    final TourPickedStart? picked = await widget.onPickOnMap();
    if (picked != null && mounted) {
      _planning.choose(picked.start, name: picked.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<TourSpotChoice> spots = ref.watch(tourSpotChoicesProvider);
    final int shown = _showsAll ? spots.length : TourStartOptions.firstSpots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: <Widget>[
        if (ref.watch(placeSearchProvider) != null) ...<Widget>[
          _field(strings, colors),
          _Results(typed: _text.text, onTake: _take),
        ],
        TourQuietButton(
          label: strings.text('tour.start.pickOnMap'),
          onPressed: () => unawaited(_pick()),
        ),
        if (spots.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              header: true,
              child: Text(
                strings.text('tour.start.popular'),
                style: tourHeading(colors),
              ),
            ),
          ),
          TourSpotTiles(
            spots: spots.take(shown).toList(),
            onTap: (TourSpotChoice spot) => _planning.choose(spot.spot.start),
          ),
          if (spots.length > shown)
            TourQuietButton(
              label: strings.text(
                'tour.start.moreSpots',
                params: <String, String>{'n': '${spots.length - shown}'},
              ),
              onPressed: () => setState(() => _showsAll = true),
            ),
        ],
      ],
    );
  }

  Widget _field(AppStrings strings, FactColors colors) => TextField(
    key: TourStartOptions.searchKey,
    controller: _text,
    autocorrect: false,
    textInputAction: TextInputAction.search,
    onChanged: (String text) {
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
    },
    onSubmitted: (_) {
      final PlaceSearchState state = ref.read(placeSuggestionsProvider);
      if (state.status == PlaceSearchStatus.found) {
        _take(state.places.first);
      }
    },
    style: FactTypography.bodyEmphasis.copyWith(
      fontSize: 16,
      color: colors.ink,
    ),
    decoration: InputDecoration(
      labelText: strings.text('tour.start.searchPh'),
      labelStyle: tourText(colors, size: 15),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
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

class _Results extends ConsumerWidget {
  const _Results({required this.typed, required this.onTake});

  final String typed;
  final ValueChanged<FoundPlace> onTake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlaceSearchState state = ref.watch(placeSuggestionsProvider);
    if (typed.trim().isEmpty || state.status == PlaceSearchStatus.idle) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String? message = switch (state.status) {
      PlaceSearchStatus.nothing => strings.text('tour.start.noResults'),
      PlaceSearchStatus.offline => strings.text('creator.where.offline'),
      PlaceSearchStatus.unavailable => strings.text(
        'creator.where.unavailable',
      ),
      PlaceSearchStatus.searching when state.places.isEmpty => strings.text(
        'creator.where.searching',
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final FoundPlace place in state.places)
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: () => onTake(place),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(place.name, style: tourHeading(colors)),
                      if (place.detail case final String detail
                          when detail.isNotEmpty)
                        Text(detail, style: tourText(colors, size: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: tourText(colors)),
            ),
          ),
        if (state.status == PlaceSearchStatus.offline)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TourQuietButton(
              label: strings.text('creator.locationRetry'),
              onPressed: () =>
                  ref.read(placeSuggestionsProvider.notifier).retry(),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            strings.text(ref.watch(placeSearchCreditProvider)),
            style: tourText(colors, size: 12),
          ),
        ),
      ],
    );
  }
}

/// Startpunkte als Kacheln, je zwei in einer Reihe.
class TourSpotTiles extends ConsumerWidget {
  /// Erzeugt sie.
  const TourSpotTiles({required this.spots, required this.onTap, super.key});

  /// Welche.
  final List<TourSpotChoice> spots;

  /// Ein Ort wurde gewählt.
  final ValueChanged<TourSpotChoice> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Nur einmal beim Aufbau: Entfernungen, die beim Lesen springen, stören.
    final MapPosition? here = ref.read(tourFixProvider)?.position;
    final int perRow = hasTourLargeText(context) ? 1 : 2;
    Widget tile(TourSpotChoice spot) => _SpotTile(
      emoji: spot.spot.emoji,
      name: spot.spot.nameIn(strings.language.code),
      stories: strings.plural('tour.start.storiesN', spot.stories),
      distance: here == null
          ? null
          : distanceText(
              here.distanceInMetersTo(spot.spot.start.position),
              strings.language,
            ),
      onTap: () => onTap(spot),
    );
    return Column(
      spacing: 8,
      children: <Widget>[
        for (int i = 0; i < spots.length; i += perRow)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: <Widget>[
                for (int n = i; n < i + perRow; n++)
                  Expanded(
                    child: n < spots.length
                        ? tile(spots[n])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SpotTile extends StatelessWidget {
  const _SpotTile({
    required this.emoji,
    required this.name,
    required this.stories,
    required this.distance,
    required this.onTap,
  });

  final String emoji;
  final String name;
  final String stories;
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: Text(emoji, style: const TextStyle(fontSize: 20)),
                ),
                const SizedBox(height: 2),
                Text(name, style: tourHeading(colors, size: 14)),
                const SizedBox(height: 2),
                Text(
                  distance == null ? stories : '$stories · $distance',
                  style: tourText(colors, size: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
