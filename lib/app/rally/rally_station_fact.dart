import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Fakt einer erledigten Station: Überschrift, sammeln, lesen.
///
/// Gesammelt wird über denselben Weg wie auf der Karte: jede Person für sich,
/// und der Server prüft den Ort. Wer nah genug steht, bekommt den Fakt nach
/// der Teamantwort von selbst (Plan 4.6), alle anderen einen Knopf, der sagt,
/// was fehlt.
class RallyStationFact extends ConsumerStatefulWidget {
  /// Erzeugt den Fakt zu [station].
  const RallyStationFact({
    required this.station,
    required this.onOpenFact,
    super.key,
  });

  /// Sammelt den Fakt.
  static const Key collectKey = Key('rally-fact-collect');

  /// Öffnet die Akte.
  static const Key readKey = Key('rally-fact-read');

  /// Die Station.
  final RoundStation station;

  /// Öffnet die Akte zu `facts.id`.
  final ValueChanged<int> onOpenFact;

  @override
  ConsumerState<RallyStationFact> createState() => _RallyStationFactState();
}

class _RallyStationFactState extends ConsumerState<RallyStationFact> {
  bool _triedByItself = false;

  @override
  Widget build(BuildContext context) {
    final int? id = widget.station.factId;
    if (id == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<Fact?> loaded = ref.watch(factByIdProvider(FactId(id)));
    final Fact? fact = loaded.value;
    final bool isCollected = ref.watch(
      collectedFactsProvider.select(
        (List<FactId> facts) => facts.contains(FactId(id)),
      ),
    );
    // Nur eine Antwort des Servers heißt „weg“, ein Fehler heißt „kein Netz“.
    final bool isGone = loaded.hasValue && !loaded.hasError && fact == null;
    final bool isGuest = ref.watch(progressionAccountProvider) == null;
    // Beobachtet, damit der Knopf aufgeht, sobald man nah genug ist.
    ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    final FactTapDecision decision = _decide();
    final bool needsLocation =
        !decision.collects &&
        !decision.gpsTooInaccurate &&
        !decision.tooFast &&
        decision.distanceInMeters == null;
    if (!_triedByItself &&
        !loaded.isLoading &&
        !isCollected &&
        !isGone &&
        !isGuest) {
      _triedByItself = true;
      if (decision.collects) {
        // Nach dem Bild: ein Notifier darf nicht beim Bauen geändert werden.
        WidgetsBinding.instance.addPostFrameCallback((_) => _collect(id));
      }
    }
    final String? title = fact
        ?.contentFor(
          strings.language.code,
          fallbackLanguageCode: AppLanguage.fallback.code,
        )
        .title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: <Widget>[
        PlayKicker(strings.text('rally.play.r.fact')),
        if (title != null)
          PlayText(title, isStrong: true)
        else if (loaded.hasError && fact == null)
          PlayText(strings.text('rally.fact.offline')),
        if (isGone)
          PlayText(strings.text('rally.fact.archived'))
        else if (isCollected)
          Row(
            spacing: 6,
            children: <Widget>[
              Icon(Icons.check, size: 20, color: context.factColors.ink2),
              Expanded(child: PlayText(strings.text('rally.fact.collected'))),
            ],
          )
        else if (isGuest)
          PlayText(strings.text('rally.fact.guest'))
        else ...<Widget>[
          PlayText(
            symbol: needsLocation ? AppSymbols.pin : null,
            strings.text(
              needsLocation
                  ? 'fact.gpsRequired'
                  : decision.collects
                  ? 'hunt.station.factHere'
                  : decision.gpsTooInaccurate
                  ? 'map.teaser.gpsTooInaccurate'
                  : decision.tooFast
                  ? 'map.tooFast'
                  : 'tour.hint.walkCloser',
            ),
          ),
          OutlinedButton(
            key: RallyStationFact.collectKey,
            onPressed: decision.collects ? () => _collect(id) : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(
              strings.text('tour.hint.collectCta'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
        if (!isGone && fact != null)
          PlayLink(
            strings.text('rally.play.r.more'),
            key: RallyStationFact.readKey,
            onPressed: () => widget.onOpenFact(id),
          ),
      ],
    );
  }

  FactTapDecision _decide() {
    final DevicePosition? fix = ref.read(userLocationProvider).fix;
    return decideFactTap(
      user: fix == null ? null : mapPositionOf(fix),
      accuracyInMeters: fix?.accuracyInMeters,
      speedInMetersPerSecond: fix?.speedInMetersPerSecond,
      fact: positionOf(widget.station.point),
    );
  }

  void _collect(int id) {
    if (!mounted ||
        ref.read(collectedFactsProvider).contains(FactId(id)) ||
        !_decide().collects) {
      return;
    }
    bookFactCollect(
      ref,
      factId: id,
      fix: ref.read(userLocationProvider).fix,
      messenger: ScaffoldMessenger.maybeOf(context),
    );
  }
}
