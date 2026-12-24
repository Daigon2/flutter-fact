/// Die eigene Runde mit den Bausteinen der anderen Features: Eingabe
/// (`puzzles`), Fakt und Sammeln (`facts`, `discovery`), Ortung und Karte.
///
/// Nur `lib/app/` darf sie alle sehen (Regel 10).
library;

import 'package:fact_app/app/rally/rally_station_fact.dart';
import 'package:fact_app/app/rally/rally_station_map.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/round_page.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Fußweg nach [point] in der Karten-App des Handys, wie im Prototyp
/// (`rally-play.jsx:220`). Er enthält nur das Ziel, nie den eigenen Standort.
Uri walkingRouteUri(RoundPoint point) =>
    Uri.https('www.google.com', '/maps/dir/', <String, String>{
      'api': '1',
      'travelmode': 'walking',
      'destination': '${point.latitude},${point.longitude}',
    });

/// Das Eingabefeld zu [field], dasselbe wie bei jedem Rätsel von FACT. Kennung
/// und Fassung braucht es nicht, abgeschickt wird über die Runde.
Widget rallyAnswerInput(AnswerField field, AppLanguage language) {
  final RoundStation station = field.station;
  final RoundQuestion? question = station.question;
  return PuzzleAnswerInput(
    puzzle: Puzzle(
      id: '${station.no}',
      versionId: '',
      languageCode: language.code,
      question: question?.text ?? '',
      type: question?.type,
      choices: <PuzzleChoice>[
        for (final RoundChoice choice
            in question?.choices ?? const <RoundChoice>[])
          PuzzleChoice(id: choice.id, label: choice.label),
      ],
    ),
    draft: field.draft,
    enabled: field.enabled,
    onChanged: field.onChanged,
    onSubmitted: field.onSubmitted,
  );
}

/// Die Seite der eigenen Runde.
class RallyRoundPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyRoundPage({
    required this.onClose,
    required this.onOpenFact,
    required this.waitingRoom,
    required this.onCreateAccount,
    required this.onPickTeam,
    this.onReport,
    this.onReportStation,
    this.onOpenPlan,
    super.key,
  });

  /// Schließt die Seite. Die Runde läuft weiter.
  final VoidCallback onClose;

  /// Öffnet die Akte zu `facts.id`.
  final ValueChanged<int> onOpenFact;

  /// Der Warteraum.
  final WidgetBuilder waitingRoom;

  /// Führt zum Anlegen eines Kontos.
  final VoidCallback onCreateAccount;

  /// Führt ein abgelöstes Teamhandy zur Auswahl des Teams.
  final ValueChanged<RoundId> onPickTeam;

  /// Meldet eine Person.
  final ValueChanged<RoundMember>? onReport;

  /// Meldet, was die Leitung an einer Station geschrieben hat.
  final ValueChanged<RoundStation>? onReportStation;

  /// Öffnet den Plan, der aus einer schnellen Runde entstand.
  final ValueChanged<PlanId>? onOpenPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DevicePosition? fix = ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    final LocationPhase access = ref.watch(locationAccessProvider);
    return RoundPage(
      location: PlayerLocation(
        position: fix == null ? null : mapPositionOf(fix),
        accuracyMeters: fix?.accuracyInMeters ?? 0,
        access: switch (access) {
          LocationPhase.checking ||
          LocationPhase.requesting ||
          LocationPhase.active => PlayerLocationAccess.on,
          LocationPhase.primeCard ||
          LocationPhase.approximate ||
          LocationPhase.later => PlayerLocationAccess.askable,
          LocationPhase.denied ||
          LocationPhase.serviceOff => PlayerLocationAccess.off,
        },
      ),
      onClose: onClose,
      onTurnLocationOn: () => _turnLocationOn(ref),
      onOpenMaps: (RoundPoint point) => reportDetached(
        showWayInMaps(context, ref, point),
        origin: 'app.rally.open_maps',
      ),
      map: (RoundPoint point) =>
          RallyStationMap(key: ValueKey<RoundPoint>(point), point: point),
      answerInput: (AnswerField field) =>
          rallyAnswerInput(field, ref.read(appLanguageProvider)),
      fact: (RoundStation station) => RallyStationFact(
        key: ValueKey<int>(station.no),
        station: station,
        onOpenFact: onOpenFact,
      ),
      waitingRoom: waitingRoom,
      onCreateAccount: onCreateAccount,
      onPickTeam: onPickTeam,
      onReport: onReport,
      onReportStation: onReportStation,
      onOpenPlan: onOpenPlan,
    );
  }

  static void _turnLocationOn(WidgetRef ref) => reportDetached(
    ref.read(locationAccessProvider.notifier).turnOn(),
    origin: 'app.rally.location',
  );
}

/// Zeigt den Weg nach [point] in der Karten-App. Klappt das nicht, sagt es ein
/// kurzer Satz.
Future<void> showWayInMaps(
  BuildContext context,
  WidgetRef ref,
  RoundPoint point,
) async {
  // Vor der Lücke geholt, danach ist der Kontext vielleicht weg.
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  final String failed = ref
      .read(appStringsProvider)
      .text('rally.way.mapsFailed');
  if (!await ref.read(linkOpenerProvider).open(walkingRouteUri(point))) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failed)));
  }
}
