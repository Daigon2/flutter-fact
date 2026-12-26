/// Der Weg zu den Runden über die vorgeschlagenen Funktionen `rally_*`
/// (`docs/rebuild/p126-vorschlag-rallye.md`).
library;

import 'dart:async';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/rally/data/round_mapper.dart';
import 'package:fact_app/features/rally/data/round_news.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'round_watcher.dart';

/// Sagt, wann eine Runde neu zu lesen ist. `true`: Die Leitung steht, und es
/// kann etwas Neues geben. `false`: Sie steht nicht.
typedef RoundSignals = Stream<bool> Function(RoundId id);

/// [RallyRounds] an der echten Datenbank.
final class SupabaseRallyRounds implements RallyRounds {
  /// Erzeugt den Adapter für die Person, die in [client] angemeldet ist.
  ///
  /// Gäste brauchen dafür eine anonyme Sitzung, die legt er nicht selbst an.
  /// Ohne [signals] hört er auf den privaten Kanal der Runde.
  SupabaseRallyRounds(
    this._client, {
    required this.languageCode,
    this._diagnostics = const SilentDiagnosticSink(),
    this._timeout = const Duration(seconds: 15),
    RoundSignals? signals,
  }) : _signals = signals ?? privateChannel(_client);

  /// Gemeldet, wenn eine Anfrage an etwas anderem als am Netz scheiterte. Nie
  /// mit Namen, Codes oder Antworten.
  static const String failedEvent = 'rally.request_failed';

  /// In welcher Sprache er Stationen liest.
  final String languageCode;

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;
  final Duration _timeout;
  final RoundSignals _signals;

  @override
  Future<RoundPreview> preview(RoundCode code) async =>
      RoundMapper.preview(
        await _call('rally_preview', <String, dynamic>{'p_code': code.value}),
      ) ??
      (throw const RoundNotFound());

  @override
  Future<RoundSnapshot> open(RoundRequest request, String operationId) async =>
      RoundMapper.snapshot(
        await _call('rally_open_quick', <String, dynamic>{
          'p_city': request.cityId.value,
          'p_stations': request.puzzleVersionIds,
          'p_lat': request.startPoint.latitude,
          'p_lng': request.startPoint.longitude,
          'p_minutes': request.duration.minutes,
          'p_teams': request.teamCount,
          'p_name': request.name,
          'p_language': languageCode,
          'p_operation': operationId,
        }),
      );

  @override
  Future<RoundSnapshot> join(
    RoundCode code,
    String name,
    String operationId, {
    bool leaveOther = false,
  }) async =>
      RoundMapper.joined(
        await _call('rally_join', <String, dynamic>{
          'p_code': code.value,
          'p_name': name,
          'p_leave_other': leaveOther,
          'p_language': languageCode,
          'p_operation': operationId,
        }),
      ) ??
      (throw const RoundNotFound());

  /// Verabredungen kann der Vorschlag noch nicht, das ist R19 (`nv1-rallye.md`
  /// 5.7). Bis dahin gibt es keine, und niemand fragt danach.
  @override
  Future<List<RoundSnapshot>> appointments() async => const <RoundSnapshot>[];

  @override
  Future<RoundSnapshot> openPlanned(
    PlannedRoundRequest request,
    String operationId,
  ) async => throw const RallySwitchedOff();

  /// Ohne Sitzung steckt niemand in einer Runde. Die App fragt das bei jedem
  /// Start und nach einem Fehler alle 15 Sekunden wieder.
  @override
  Future<RoundSnapshot?> current() async => _client.auth.currentSession == null
      ? null
      : RoundMapper.snapshotOrNull(
          await _call('rally_current', <String, dynamic>{
            'p_language': languageCode,
          }),
        );

  @override
  Future<RoundReply> act(
    RoundId id,
    RoundAction action,
    String operationId,
  ) async {
    final (String name, Map<String, Object?> args) = _wireOf(action);
    return RoundMapper.reply(
      await _call('rally_act', <String, dynamic>{
        'p_round': id.value,
        'p_action': name,
        'p_args': args,
        'p_language': languageCode,
        'p_operation': operationId,
      }),
    );
  }

  @override
  Stream<RoundUpdate> watch(RoundId id) => _RoundWatcher(
    signals: _signals(id),
    read: () async => RoundMapper.snapshotOrNull(
      await _call('rally_get_round', <String, dynamic>{
        'p_round': id.value,
        'p_language': languageCode,
      }),
    ),
  ).stream;

  static (String, Map<String, Object?>) _wireOf(RoundAction action) =>
      switch (action) {
        StartRound() => ('start', const <String, Object?>{}),
        SetTeamCount(:final int count) => (
          'set_teams',
          <String, Object?>{'count': count},
        ),
        RenewCode() => ('renew_code', const <String, Object?>{}),
        RemoveMember(:final MemberId member) => (
          'remove',
          <String, Object?>{'member': member.value},
        ),
        MoveMember(:final MemberId member, :final int team?) => (
          'move',
          <String, Object?>{'member': member.value, 'team': team},
        ),
        CancelRound() => ('cancel', const <String, Object?>{}),
        EndRound() => ('end', const <String, Object?>{}),
        ReportArrival(:final int station, :final ArrivalKind kind) => (
          'arrive',
          <String, Object?>{'station': station, 'kind': kind.name},
        ),
        TakeHint(:final int station) => (
          'hint',
          <String, Object?>{'station': station},
        ),
        AnswerStation(
          :final int station,
          :final int attempt,
          :final String languageCode,
          :final String answer,
        ) =>
          (
            'answer',
            <String, Object?>{
              'station': station,
              'attempt': attempt,
              'language': languageCode,
              'answer': answer,
            },
          ),
        SkipStation(:final int station) => (
          'skip',
          <String, Object?>{'station': station},
        ),
        LeaveRound() => ('leave', const <String, Object?>{}),
        DismissResult() => ('dismiss', const <String, Object?>{}),
        ClaimReward() => ('claim', const <String, Object?>{}),
        ReportMember(:final MemberId member, :final String reason) => (
          'report',
          <String, Object?>{'member': member.value, 'reason': reason},
        ),
        // Beides nur in einer Verabredung, siehe [appointments].
        MoveMember(team: null) ||
        ReportStation() ||
        PlannedAction() => throw const RallySwitchedOff(),
      };

  Future<Object?> _call(String function, Map<String, dynamic> params) async {
    try {
      return await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error, stackTrace) {
      final RallyFailure failure = _failureOf(error);
      if (failure is RoundRequestRejected ||
          failure is OperationConflict ||
          failure is RallyUnavailable) {
        _diagnostics.report(
          DiagnosticEvent(failedEvent, <String, String>{
            'function': function,
            'code': error.code ?? 'unknown',
          }, stackTrace),
        );
      }
      throw failure;
    } on Object {
      // Kein Netz oder keine Antwort. Ob der Server gebucht hat, ist offen.
      throw const RallyOffline();
    }
  }

  /// Der Grund steht in `message`: `55000` heißt je nach Meldung etwas anderes.
  static RallyFailure _failureOf(PostgrestException error) {
    final String detail = switch (error.details) {
      final String text => text,
      _ => '',
    };
    return switch (error.message) {
      'round not found' => const RoundNotFound(),
      'round full' => const RoundFull(),
      'round half over' => const RoundHalfOver(),
      'already in a round' => AlreadyInRound(RoundId(detail)),
      'removed from round' => const RemovedFromRound(),
      'registered account required' => const AccountRequired(),
      'lead required' => const LeadRequired(),
      'name not allowed' => const NameNotAllowed(),
      'team empty' => TeamEmpty(int.tryParse(detail) ?? 1),
      'station not eligible' => StationsNotEligible(<String>[
        for (final RegExpMatch id in RegExp('"([^"]+)"').allMatches(detail))
          id[1]!,
      ]),
      'not the current station' => const NotTheCurrentStation(),
      'answer does not fit' => const AnswerDoesNotFit(),
      'no hint' => const HintNotAvailable(),
      'move not possible' => const MoveNotPossible(),
      'round is over' => const RoundOver(),
      'round not started' => const NotStarted(),
      'round already running' => const AlreadyRunning(),
      'operation_id payload conflict' => const OperationConflict(),
      'rally disabled' => const RallySwitchedOff(),
      _ => switch (error.code) {
        '54000' when DateTime.tryParse(detail) != null => TooManyAttempts(
          DateTime.parse(detail).toUtc(),
        ),
        // Ohne Sitzung endet der Aufruf schon am Recht auf die Funktion, mit
        // einer abgelaufenen am Ausweis.
        '42501' ||
        '401' ||
        'PGRST301' ||
        'PGRST302' ||
        'PGRST303' => const AccountRequired(),
        '0A000' => const RallyUpdateRequired(),
        final String code when _isRefusal.hasMatch(code) =>
          RoundRequestRejected(error.message),
        // Fehlende Funktion, Datenbank weg, Verklemmung, 5xx: nichts gebucht,
        // die Wiederholung trägt dieselbe Kennung.
        _ => const RallyUnavailable(),
      },
    };
  }

  /// Der Inhalt passt nicht: Datenfehler (22) und verletzte Regeln (23).
  static final RegExp _isRefusal = RegExp(r'^(22|23)[0-9A-Z]{3}$');

  /// Der private Kanal `rally:<Runde>`. Er trägt nur „es gibt etwas Neues“, und
  /// hören darf ihn, wer in der Runde einen Platz hat.
  static RoundSignals privateChannel(SupabaseClient client) => (RoundId id) {
    late final StreamController<bool> signals;
    RealtimeChannel? channel;
    signals = StreamController<bool>(
      onListen: () {
        channel = client.channel(
          'rally:${id.value}',
          opts: const RealtimeChannelConfig(private: true),
        );
        channel!
            .onBroadcast(event: 'changed', callback: (_) => signals.add(true))
            .subscribe((RealtimeSubscribeStatus status, Object? _) {
              if (!signals.isClosed) {
                signals.add(status == RealtimeSubscribeStatus.subscribed);
              }
            });
      },
      onCancel: () async {
        unawaited(signals.close());
        await client.removeChannel(channel!);
      },
    );
    return signals.stream;
  };
}
