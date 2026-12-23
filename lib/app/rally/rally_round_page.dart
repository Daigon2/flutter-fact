/// Die eigene Runde mit den Bausteinen der anderen Features: Eingabe
/// (`puzzles`), Fakt und Sammeln (`facts`, `discovery`), Ortung und Karte.
///
/// Nur `lib/app/` darf sie alle sehen (Regel 10).
library;

import 'package:fact_app/app/rally/rally_station_fact.dart';
import 'package:fact_app/app/rally/rally_station_map.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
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

/// Die Seite der eigenen Runde.
class RallyRoundPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyRoundPage({
    required this.onClose,
    required this.onOpenFact,
    required this.waitingRoom,
    required this.onCreateAccount,
    this.onReport,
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

  /// Meldet eine Person.
  final ValueChanged<RoundMember>? onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DevicePosition? fix = ref.watch(
      userLocationProvider.select((UserLocationState state) => state.fix),
    );
    final LocationPhase access = ref.watch(locationAccessProvider);
    ref.listen<RoundReward?>(
      currentRoundProvider.select((CurrentRound now) => now.snapshot?.reward),
      (RoundReward? before, RoundReward? now) {
        final String? account = ref.read(progressionAccountProvider);
        if (before is RewardWaiting && now is RewardPaid && account != null) {
          // Die Antwort nennt kein Guthaben, also neu lesen.
          ref.invalidate(progressProvider(account));
        }
      },
    );
    return RoundPage(
      location: PlayerLocation(
        position: fix == null ? null : mapPositionOf(fix),
        accuracyMeters: fix?.accuracyInMeters ?? 0,
        access: switch (access) {
          LocationPhase.checking ||
          LocationPhase.requesting ||
          LocationPhase.active => PlayerLocationAccess.on,
          LocationPhase.primeCard ||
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
      answerInput: (AnswerField field) => PuzzleAnswerInput(
        puzzle: _puzzleOf(field.station, ref),
        draft: field.draft,
        enabled: field.enabled,
        onChanged: field.onChanged,
        onSubmitted: field.onSubmitted,
      ),
      fact: (RoundStation station) => RallyStationFact(
        key: ValueKey<int>(station.no),
        station: station,
        onOpenFact: onOpenFact,
      ),
      waitingRoom: waitingRoom,
      onCreateAccount: onCreateAccount,
      onReport: onReport,
    );
  }

  /// Die Frage in der Form, die das Eingabefeld kennt. Kennung und Fassung
  /// braucht es nicht, abgeschickt wird über die Runde.
  static Puzzle _puzzleOf(RoundStation station, WidgetRef ref) {
    final RoundQuestion? question = station.question;
    return Puzzle(
      id: '${station.no}',
      versionId: '',
      languageCode: ref.read(appLanguageProvider).code,
      question: question?.text ?? '',
      type: question?.type,
      choices: <PuzzleChoice>[
        for (final RoundChoice choice
            in question?.choices ?? const <RoundChoice>[])
          PuzzleChoice(id: choice.id, label: choice.label),
      ],
    );
  }

  static void _turnLocationOn(WidgetRef ref) {
    final LocationAccessNotifier access = ref.read(
      locationAccessProvider.notifier,
    );
    switch (ref.read(locationAccessProvider)) {
      case LocationPhase.primeCard:
        reportDetached(access.allow(), origin: 'app.rally.location');
      case LocationPhase.later:
        // „Später“ galt der Karte. Hier fragt die Person selbst danach.
        access.showCard();
        reportDetached(access.allow(), origin: 'app.rally.location');
      case LocationPhase.denied || LocationPhase.serviceOff:
        reportDetached(access.openSettings(), origin: 'app.rally.location');
      case LocationPhase.checking ||
          LocationPhase.requesting ||
          LocationPhase.active:
    }
  }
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
