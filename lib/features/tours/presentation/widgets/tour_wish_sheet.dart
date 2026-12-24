/// Das Planungsblatt (RG5): Startpunkt, Zeit, Themen, ein roter Knopf.
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class TourWishSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const TourWishSheet({
    required this.onClose,
    required this.onPickOnMap,
    required this.onAskLocation,
    super.key,
  });

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Startpunkt auf der Karte zeigen.
  final PickTourStart onPickOnMap;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// Der rote Knopf.
  static const Key planKey = Key('tour-plan');

  /// „Neu planen“ als zweiter Knopf.
  static const Key replanKey = Key('tour-replan');

  @override
  ConsumerState<TourWishSheet> createState() => _TourWishSheetState();
}

class _TourWishSheetState extends ConsumerState<TourWishSheet> {
  bool _showsTopics = false;

  TourPlanningNotifier get _planning => ref.read(tourPlanningProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final TourPlanning wish = ref.watch(tourPlanningProvider);
    final bool canStartHere = ref.watch(tourCanStartHereProvider);
    final bool hasStart = wish.start != null || canStartHere;
    final AsyncValue<List<Fact>> facts = ref.watch(allFactsProvider);
    return TourSheet(
      maxHeightShare: 0.78,
      header: TourSheetTitle(
        title: strings.text('walk.title'),
        closeLabel: strings.text('common.close'),
        onClose: widget.onClose,
      ),
      body: <Widget>[
        if (!hasTourLargeText(context)) ...<Widget>[
          Text(strings.text('walk.sub'), style: tourText(colors)),
          const SizedBox(height: 16),
        ],
        _question(strings.text('tour.timeLabel'), colors),
        _Minutes(minutes: wish.minutes, onChanged: _planning.setMinutes),
        const SizedBox(height: 16),
        _question(strings.text('tour.start.label'), colors),
        ..._start(strings, colors, wish, canStartHere: canStartHere),
        const SizedBox(height: 8),
        _topics(strings, colors, wish.topics),
      ],
      footer: _footer(strings, wish, facts, hasStart: hasStart),
    );
  }

  Widget _question(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(text, style: tourHeading(colors)),
    ),
  );

  List<Widget> _start(
    AppStrings strings,
    FactColors colors,
    TourPlanning wish, {
    required bool canStartHere,
  }) {
    final TourStart? chosen = wish.start;
    final List<String> labels = <String>[
      strings.text('tour.start.here'),
      strings.text('tour.start.other'),
    ];
    final TourLocationAccess access = ref.watch(tourLocationAccessProvider);
    return <Widget>[
      TourButtonPair(
        labels: labels,
        children: <Widget>[
          TourChoice(
            label: labels.first,
            isChosen: chosen == null && canStartHere,
            onTap: () {
              _planning.chooseOwn();
              if (access != TourLocationAccess.granted) {
                widget.onAskLocation();
              }
            },
          ),
          TourChoice(
            label: chosen == null
                ? labels.last
                : '🏁 ${tourStartName(chosen, wish.startName, strings)}',
            isChosen: chosen != null,
            onTap: _planning.openStart,
          ),
        ],
      ),
      if (chosen == null && !canStartHere) ...<Widget>[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            <String>[
              if (access == TourLocationAccess.off)
                strings.text('walk.start.off')
              else if (access == TourLocationAccess.granted &&
                  ref.watch(tourFixProvider) != null)
                strings.text('walk.start.imprecise'),
              strings.text('walk.start.choose'),
            ].join(' '),
            style: tourText(colors),
          ),
        ),
        const SizedBox(height: 10),
        TourStartOptions(onPickOnMap: widget.onPickOnMap),
      ],
    ];
  }

  Widget _topics(AppStrings strings, FactColors colors, Set<FactTopic> chosen) {
    final String now = chosen.isEmpty
        ? strings.text('tour.plan.allThemes')
        : tourTopicNames(chosen, strings);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          container: true,
          button: true,
          expanded: _showsTopics,
          child: InkWell(
            onTap: () => setState(() => _showsTopics = !_showsTopics),
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: '${strings.text('tour.themeLabel')} ',
                        children: <InlineSpan>[
                          TextSpan(text: now, style: tourText(colors)),
                        ],
                      ),
                      style: tourHeading(colors),
                    ),
                  ),
                  Icon(
                    _showsTopics ? Icons.expand_less : Icons.expand_more,
                    color: colors.ink2,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showsTopics)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final FactTopic topic in FactTopic.values)
                TourChoice(
                  label: '${topic.emoji} ${strings.text(topic.labelKey)}',
                  isChosen: chosen.contains(topic),
                  onTap: () => _planning.toggleTopic(topic),
                ),
            ],
          ),
      ],
    );
  }

  List<Widget> _footer(
    AppStrings strings,
    TourPlanning wish,
    AsyncValue<List<Fact>> facts, {
    required bool hasStart,
  }) {
    if (!facts.hasValue) {
      return <Widget>[
        if (facts.hasError)
          TourNotice(
            text: strings.text('walk.loadFailed'),
            children: <Widget>[
              TourQuietButton(
                label: strings.text('creator.locationRetry'),
                onPressed: () => ref
                    .read(loadRecoveryProvider)
                    .retryNow(also: allFactsProvider),
              ),
            ],
          )
        else
          Semantics(
            liveRegion: true,
            child: Text(
              strings.text('walk.loading'),
              textAlign: TextAlign.center,
              style: tourText(context.factColors),
            ),
          ),
      ];
    }
    if (wish.asked != null) {
      final String keep = strings.text('walk.keepStops');
      final String replan = strings.text('walk.replan');
      return <Widget>[
        TourNotice(
          text: strings.text('walk.replanAsk'),
          children: <Widget>[
            TourButtonPair(
              labels: <String>[keep, replan],
              children: <Widget>[
                TourQuietButton(label: keep, onPressed: _planning.declineAsked),
                TourQuietButton(
                  label: replan,
                  onPressed: _planning.acceptAsked,
                ),
              ],
            ),
          ],
        ),
      ];
    }
    final TourProposalStand stand = ref.watch(tourProposalStandProvider);
    final bool showsRoute =
        stand == TourProposalStand.current || stand == TourProposalStand.edited;
    return <Widget>[
      if (wish.tooFew case final TooFewStories tooFew) ...<Widget>[
        _tooFew(strings, wish, tooFew),
        const SizedBox(height: 12),
      ],
      // Ohne Startpunkt sagt der Text darüber, was fehlt.
      if (showsRoute || hasStart) ...<Widget>[
        PrimaryButton(
          key: TourWishSheet.planKey,
          label: strings.text(
            showsRoute
                ? 'walk.showRoute'
                : stand == TourProposalStand.outdated
                ? 'walk.replan'
                : 'walk.plan',
          ),
          onPressed: showsRoute ? _planning.openRoute : _planning.plan,
        ),
        const SizedBox(height: 5),
      ],
      if (stand == TourProposalStand.edited && hasStart) ...<Widget>[
        const SizedBox(height: 7),
        TourQuietButton(
          key: TourWishSheet.replanKey,
          label: strings.text('walk.replan'),
          onPressed: _planning.plan,
        ),
      ],
    ];
  }

  Widget _tooFew(AppStrings strings, TourPlanning wish, TooFewStories tooFew) {
    if (tooFew.enoughFromMinutes case final int enough) {
      return TourNotice(
        text: strings.text(
          'walk.tooShort',
          params: <String, String>{'n': '${wish.minutes}', 'from': '$enough'},
        ),
        children: <Widget>[
          TourQuietButton(
            label: tourMinutes(enough, strings),
            onPressed: () => _planning
              ..setMinutes(enough)
              ..plan(),
          ),
        ],
      );
    }
    final TourStart? start = _planning.startNow;
    final List<TourSpotChoice> near = start == null
        ? const <TourSpotChoice>[]
        : ref.watch(tourSpotsNearProvider(start));
    return TourNotice(
      text: near.isEmpty
          ? strings.text('walk.tooFew')
          : '${strings.text('walk.tooFew')} '
                '${strings.text('walk.tooFewElsewhere')}',
      children: <Widget>[
        if (near.isNotEmpty)
          TourSpotTiles(
            spots: near,
            onTap: (TourSpotChoice spot) => _planning
              ..choose(spot.spot.start)
              ..plan(),
          ),
      ],
    );
  }
}

class _Minutes extends ConsumerWidget {
  const _Minutes({required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            TourRoundButton(
              icon: Icons.remove,
              label: strings.text('tour.plan.lessTime'),
              onPressed: minutes > tourShortestMinutes
                  ? () => onChanged(minutes - tourMinutesStep)
                  : null,
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                label: tourMinutes(minutes, strings),
                excludeSemantics: true,
                child: Text.rich(
                  TextSpan(
                    text: '$minutes',
                    children: <InlineSpan>[
                      TextSpan(
                        text: ' ${strings.text('map.tourMin')}',
                        style: tourText(colors, size: 15),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 28,
                    height: 1.1,
                    color: colors.ink,
                  ),
                ),
              ),
            ),
            TourRoundButton(
              icon: Icons.add,
              label: strings.text('tour.plan.moreTime'),
              onPressed: minutes < tourLongestMinutes
                  ? () => onChanged(minutes + tourMinutesStep)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (hasTourLargeText(context))
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int preset in tourMinutesPresets)
                _preset(preset, strings),
            ],
          )
        else
          Row(
            spacing: 8,
            children: <Widget>[
              for (final int preset in tourMinutesPresets)
                Expanded(child: _preset(preset, strings)),
            ],
          ),
      ],
    );
  }

  Widget _preset(int preset, AppStrings strings) => TourChoice(
    label: '$preset',
    spoken: tourMinutes(preset, strings),
    isChosen: minutes == preset,
    onTap: () => onChanged(preset),
  );
}
