import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Suchfeld über der Karte und seine Vorschläge (P107).
///
/// Ohne Anbieter ([placeSearchProvider] ist `null`) steht dort nur die Frage;
/// ein Feld, das nie etwas findet, gibt es nicht.
class CreatorSearch extends ConsumerWidget {
  /// Erzeugt das Feld.
  const CreatorSearch({
    required this.controller,
    required this.focus,
    required this.isOpen,
    required this.mapCenter,
    required this.own,
    required this.onBack,
    required this.onOwn,
    required this.onClear,
    required this.onTake,
    super.key,
  });

  /// Das Feld.
  static const Key fieldKey = Key('creator-search');

  /// „Mein Standort“.
  static const Key ownKey = Key('creator-own');

  /// „Eingabe löschen“.
  static const Key clearKey = Key('creator-search-clear');

  /// Was getippt ist.
  final TextEditingController controller;

  /// Ob die Tastatur dem Feld gehört.
  final FocusNode focus;

  /// Ob die Liste offen ist.
  final bool isOpen;

  /// Die Mitte der sichtbaren Karte, `null` wenn sie zu viel zeigt.
  final MapPosition? Function() mapCenter;

  /// Der eigene Standort, falls die App ihn hat. Er bleibt am Gerät und dient
  /// nur der Entfernung in der Liste.
  final MapPosition? own;

  /// Zurück: erst die Suche schließen, dann die Seite.
  final VoidCallback onBack;

  /// Zum eigenen Standort.
  final VoidCallback onOwn;

  /// Feld leeren.
  final VoidCallback onClear;

  /// Ein Vorschlag ist gewählt.
  final ValueChanged<FoundPlace> onTake;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool canSearch = ref.watch(placeSearchProvider) != null;
    return DecoratedBox(
      decoration: creatorCard(colors),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const SizedBox(width: 4),
                CreatorRoundButton(
                  key: CreatorTopBar.backKey,
                  isFlat: true,
                  icon: Icons.arrow_back_ios_new,
                  label: strings.text('common.back'),
                  onPressed: onBack,
                ),
                Expanded(
                  child: canSearch
                      ? _field(context, ref, strings, colors)
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: KeepWordsWhole(
                            child: Text(
                              strings.text('creator.where.question'),
                              style: creatorQuestion(
                                colors,
                              ).copyWith(color: colors.ink),
                            ),
                          ),
                        ),
                ),
                if (isOpen && controller.text.isNotEmpty)
                  CreatorRoundButton(
                    key: clearKey,
                    isFlat: true,
                    icon: Icons.close,
                    label: strings.text('creator.where.clear'),
                    onPressed: onClear,
                  )
                else if (!isOpen)
                  CreatorRoundButton(
                    key: ownKey,
                    isFlat: true,
                    icon: Icons.my_location,
                    color: colors.redText,
                    label: strings.text('map.myLocation'),
                    onPressed: onOwn,
                  ),
                const SizedBox(width: 4),
              ],
            ),
            if (isOpen && canSearch)
              Flexible(child: _list(context, ref, strings, colors)),
          ],
        ),
      ),
    );
  }

  Widget _field(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    FactColors colors,
  ) => Semantics(
    label: strings.text('creator.where.search'),
    child: TextField(
      key: fieldKey,
      controller: controller,
      focusNode: focus,
      autocorrect: false,
      textInputAction: TextInputAction.search,
      onChanged: (String text) {
        final MapPosition? center = mapCenter();
        ref
            .read(placeSuggestionsProvider.notifier)
            .type(
              text,
              languageCode: ref.read(appLanguageProvider).code,
              mapCenter: center == null
                  ? null
                  : (latitude: center.latitude, longitude: center.longitude),
            );
      },
      onSubmitted: (_) {
        final PlaceSearchState state = ref.read(placeSuggestionsProvider);
        if (state.status == PlaceSearchStatus.found) {
          onTake(state.places.first);
        }
      },
      style: FactTypography.bodyEmphasis.copyWith(
        fontSize: 16,
        color: colors.ink,
      ),
      decoration: InputDecoration(
        // Bei großer Schrift wäre der lange Satz abgeschnitten.
        hintText: strings.text(
          hasCreatorLargeText(context)
              ? 'creator.where.searchShort'
              : 'creator.where.search',
        ),
        hintStyle: FactTypography.bodyText.copyWith(
          fontSize: 16,
          color: colors.ink2,
        ),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ),
  );

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    FactColors colors,
  ) {
    final PlaceSearchState state = ref.watch(placeSuggestionsProvider);
    final String? message = switch (state.status) {
      PlaceSearchStatus.nothing => 'creator.where.nothing',
      PlaceSearchStatus.offline => 'creator.where.offline',
      PlaceSearchStatus.unavailable => 'creator.where.unavailable',
      PlaceSearchStatus.idle ||
      PlaceSearchStatus.searching ||
      PlaceSearchStatus.found => null,
    };
    final bool isWaiting =
        state.status == PlaceSearchStatus.searching && state.places.isEmpty;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 12),
      children: <Widget>[
        Semantics(
          container: true,
          liveRegion: true,
          label: state.status == PlaceSearchStatus.found
              ? strings.plural('creator.where.found', state.places.length)
              : null,
          child: Divider(height: 1, color: colors.border),
        ),
        if (_unknownNumber(state.places) case final String number)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 2),
            child: KeepWordsWhole(
              child: Text(
                strings.text(
                  'creator.where.noNumber',
                  params: <String, String>{'number': number},
                ),
                style: creatorText(colors),
              ),
            ),
          ),
        for (final FoundPlace place in state.places)
          _Suggestion(
            place: place,
            typed: controller.text,
            distance: _distance(ref.watch(appLanguageProvider), place),
            onTap: () => onTake(place),
          ),
        if (message != null || isWaiting)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Semantics(
              liveRegion: true,
              child: KeepWordsWhole(
                child: Text(
                  strings.text(message ?? 'creator.where.searching'),
                  style: creatorText(colors, 15).copyWith(color: colors.ink),
                ),
              ),
            ),
          ),
        if (state.status == PlaceSearchStatus.offline)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton(
                onPressed: () =>
                    ref.read(placeSuggestionsProvider.notifier).retry(),
                style: TextButton.styleFrom(
                  foregroundColor: colors.redText,
                  minimumSize: const Size(48, 48),
                  textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
                ),
                child: KeepWordsWhole(
                  child: Text(strings.text('creator.locationRetry')),
                ),
              ),
            ),
          ),
        // Der Anbieter und OpenStreetMap wollen genannt sein, und wer tippt,
        // soll wissen, wohin es geht.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: KeepWordsWhole(
            child: Text(
              strings.text(ref.watch(placeSearchCreditProvider)),
              style: creatorText(colors, 12),
            ),
          ),
        ),
      ],
    );
  }

  /// Die getippte Hausnummer, wenn kein Vorschlag sie hat, aber einer in der
  /// Straße liegt.
  String? _unknownNumber(List<FoundPlace> places) {
    final TypedAddress? typed = TypedAddress.of(controller.text);
    if (typed == null) {
      return null;
    }
    final Iterable<FoundPlace> there = places.where(typed.isOnStreet);
    return there.isNotEmpty && there.every(typed.missesNumber)
        ? typed.number
        : null;
  }

  String? _distance(AppLanguage language, FoundPlace place) => own == null
      ? null
      : formatCreatorDistance(
          own!.distanceInMetersTo(
            MapPosition(latitude: place.latitude, longitude: place.longitude),
          ),
          language,
        );
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.place,
    required this.typed,
    required this.distance,
    required this.onTap,
  });

  final FoundPlace place;
  final String typed;
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String start = typed.trim();
    final bool matches =
        start.isNotEmpty &&
        place.name.toLowerCase().startsWith(start.toLowerCase());
    final int cut = matches ? start.length.clamp(0, place.name.length) : 0;
    final TextStyle name = FactTypography.heading.copyWith(
      fontSize: 16,
      height: 1.25,
      color: colors.ink,
    );
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(text: place.name.substring(0, cut)),
                          TextSpan(
                            text: place.name.substring(cut),
                            style: matches
                                ? TextStyle(color: colors.ink2)
                                : null,
                          ),
                        ],
                      ),
                      style: name,
                    ),
                    if (place.detail.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 1),
                      KeepWordsWhole(
                        child: Text(
                          place.detail,
                          style: creatorText(colors, 13),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (distance case final String far
                  when !hasCreatorLargeText(context)) ...<Widget>[
                const SizedBox(width: 12),
                KeepWordsWhole(
                  child: Text(far, style: creatorText(colors, 13)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
