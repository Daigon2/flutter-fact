/// Die Seiten der Rallye mit dem, was ihnen die übrige App gibt: Karte, Orte,
/// Städte, Name und Meldung. Die Wege kommen aus `app_routes.dart`.
library;

import 'package:fact_app/app/rally/rally_round_page.dart';
import 'package:fact_app/app/rally/rally_trial_strip.dart';
import 'package:fact_app/app/rally/round_setup_connections.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_dialog.dart';
import 'package:fact_app/features/moderation/presentation/report_reason_sheet.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/meet_page.dart';
import 'package:fact_app/features/rally/presentation/pages/plan_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/quick_start_page.dart';
import 'package:fact_app/features/rally/presentation/pages/waiting_room_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Runde einrichten, `/rally/new`.
class RallyNewScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyNewScreen({
    required this.onClose,
    required this.onSignIn,
    required this.onShowRound,
    super.key,
  });

  /// Zurück.
  final VoidCallback onClose;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Zur eigenen Runde.
  final VoidCallback onShowRound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MapPosition start = ref.watch(creatorMapStartProvider).center;
    return RallyTrialStrip(
      child: QuickStartPage(
        map: (MapSpotPicker picker) => MapSpotSurface(picker: picker),
        attribution: const MapAttribution(),
        mapStart: RoundPoint(start.latitude, start.longitude),
        nameSuggestion: _ownName(ref),
        onClose: onClose,
        onSignIn: onSignIn,
        onAllowLocation: () => askForRoundLocation(ref),
        onShowRound: onShowRound,
      ),
    );
  }
}

/// Mit einem Code beitreten, `/rally/join`.
class RallyJoinScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyJoinScreen({
    required this.onClose,
    required this.onSignIn,
    required this.onShowRound,
    required this.onShowAppointment,
    super.key,
  });

  /// Zurück.
  final VoidCallback onClose;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Zur eigenen Runde.
  final VoidCallback onShowRound;

  /// Zu einer Verabredung.
  final ValueChanged<RoundId> onShowAppointment;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RallyTrialStrip(
    child: JoinRoundPage(
      cityName: (CityId id) => _cityName(ref, id),
      placeNear: (RoundPoint point) => placeNear(ref, point),
      nameSuggestion: _ownName(ref),
      hasHuntWaiting: ref.watch(
        huntRunProvider.select((Object? run) => run != null),
      ),
      onClose: onClose,
      onSignIn: onSignIn,
      onShowRound: onShowRound,
      onShowAppointment: onShowAppointment,
    ),
  );
}

/// Aus einem Plan eine Verabredung machen, `/rally/plan`.
class RallyPlanScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyPlanScreen({
    required this.onClose,
    required this.onCreated,
    this.plan,
    super.key,
  });

  /// Der Plan, wenn er schon feststeht.
  final PlanId? plan;

  /// Zurück.
  final VoidCallback onClose;

  /// Zur neuen Verabredung.
  final ValueChanged<RoundId> onCreated;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RallyTrialStrip(
    child: PlanRoundPage(
      plan: plan,
      nameSuggestion: _ownName(ref),
      onClose: onClose,
      onCreated: onCreated,
    ),
  );
}

/// Eine Verabredung, `/rally/meet/:id`.
class RallyMeetScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyMeetScreen({
    required this.round,
    required this.onClose,
    required this.onShowRound,
    super.key,
  });

  /// Welche.
  final RoundId round;

  /// Zurück. Verabredet bleibt man.
  final VoidCallback onClose;

  /// Zur laufenden Runde.
  final VoidCallback onShowRound;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RallyTrialStrip(
    code: ref.watch(
      openAppointmentProvider.select(
        (OpenAppointment open) => open.snapshot?.code,
      ),
    ),
    child: MeetPage(
      round: round,
      onClose: onClose,
      onShowRound: onShowRound,
      onReport: (RoundMember member) => reportDetached(
        reportRoundMember(
          context,
          ref,
          member,
          send: (RoundAction action) =>
              ref.read(openAppointmentProvider.notifier).run(action),
        ),
        origin: 'app.rally.report',
      ),
    ),
  );
}

/// Die eigene Runde vom Warteraum bis zum Ergebnis, `/rally/round`.
class RallyRoundScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyRoundScreen({
    required this.onClose,
    required this.onOpenFact,
    required this.onCreateAccount,
    required this.onPickTeam,
    required this.onOpenPlan,
    super.key,
  });

  /// Zurück. Die Runde geht weiter.
  final VoidCallback onClose;

  /// Öffnet die Akte zu `facts.id`.
  final ValueChanged<int> onOpenFact;

  /// Zum Anlegen eines Kontos.
  final VoidCallback onCreateAccount;

  /// Zurück zur Verabredung, wenn ein anderes Handy das Team übernommen hat.
  final ValueChanged<RoundId> onPickTeam;

  /// Zum Plan, der aus der Runde entstand.
  final ValueChanged<PlanId> onOpenPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void report(RoundMember member) => reportDetached(
      reportRoundMember(context, ref, member),
      origin: 'app.rally.report',
    );
    return RallyTrialStrip(
      child: RallyRoundPage(
        onClose: onClose,
        onOpenFact: onOpenFact,
        onCreateAccount: onCreateAccount,
        onPickTeam: onPickTeam,
        onOpenPlan: onOpenPlan,
        onReport: report,
        onReportStation: (RoundStation station) => reportDetached(
          reportRoundStation(context, ref, station),
          origin: 'app.rally.report_station',
        ),
        waitingRoom: (_) => WaitingRoomPage(
          placeNear: (RoundPoint point) => placeNear(ref, point),
          onClose: onClose,
          onReport: report,
          onShowStart: (RoundPoint point) => reportDetached(
            showWayInMaps(context, ref, point),
            origin: 'app.rally.show_start',
          ),
        ),
      ),
    );
  }
}

/// Meldet [member] über die Runde. Das geht auch ohne Konto, der Server weiß,
/// wer mitspielt (`nv1-rallye-faelle.md`, 1.8 „Beleidigung“). [send] geht einen
/// anderen Weg als über die laufende Runde.
Future<void> reportRoundMember(
  BuildContext context,
  WidgetRef ref,
  RoundMember member, {
  Future<bool> Function(RoundAction action)? send,
}) => _report(
  context,
  ref,
  name: roundNameOf(member, ref.read(appStringsProvider)),
  actionOf: (String reason) => ReportMember(member.id, reason),
  send: send,
);

/// Meldet, was die Leitung an [station] geschrieben hat, auch ohne Konto. Der
/// Server legt den Wortlaut dazu.
Future<void> reportRoundStation(
  BuildContext context,
  WidgetRef ref,
  RoundStation station,
) => _report(
  context,
  ref,
  name: ref
      .read(appStringsProvider)
      .text(
        'rally.own.reportName',
        params: <String, String>{'place': station.place},
      ),
  actionOf: (String reason) => ReportStation(station.no, reason),
);

Future<void> _report(
  BuildContext context,
  WidgetRef ref, {
  required String name,
  required RoundAction Function(String reason) actionOf,
  Future<bool> Function(RoundAction action)? send,
}) async {
  final strings = ref.read(appStringsProvider);
  final RoundActionsNotifier actions = ref.read(roundActionsProvider.notifier);
  final ReportReason? reason = await askReportReason(context, name: name);
  if (reason == null) {
    return;
  }
  String answer = 'round.report.done';
  final RoundAction report = actionOf(reason.wireName);
  try {
    if (send == null) {
      await actions.perform(report);
    } else if (!await send(report)) {
      answer = 'round.report.failed';
    }
  } on RallyFailure {
    answer = 'round.report.failed';
  }
  if (context.mounted) {
    await tellModeration(context, strings, strings.text(answer));
  }
}

String? _ownName(WidgetRef ref) {
  final String? account = ref.watch(authSessionProvider).userId;
  return account == null ? null : ref.watch(ownUsernameProvider(account)).value;
}

String? _cityName(WidgetRef ref, CityId id) {
  final String language = ref.watch(appLanguageProvider).code;
  for (final City city in ref.watch(citiesProvider).value ?? const <City>[]) {
    if (city.id == id) {
      return city.nameIn(language);
    }
  }
  return null;
}

/// So weit weg darf ein Ort liegen, damit er einen Startpunkt beschreibt.
const double _nearMeters = 200;

/// Der Ort des nächsten Fakts bei [point], `null` ohne einen in der Nähe.
String? placeNear(WidgetRef ref, RoundPoint point) {
  final String language = ref.watch(appLanguageProvider).code;
  final MapPosition here = positionOf(point);
  String? nearest;
  double best = _nearMeters;
  for (final Fact fact in ref.watch(allFactsProvider).value ?? const <Fact>[]) {
    final at = fact.coordinates;
    final String? place = fact
        .contentFor(language)
        .place
        ?.split(',')
        .first
        .trim();
    if (at == null || place == null || place.isEmpty) {
      continue;
    }
    final double away = here.distanceInMetersTo(
      MapPosition(latitude: at.latitude, longitude: at.longitude),
    );
    if (away < best) {
      best = away;
      nearest = place;
    }
  }
  return nearest;
}
