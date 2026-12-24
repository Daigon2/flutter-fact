import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Stand beim Beitreten.
final class RoundJoin {
  /// Erzeugt einen Stand.
  const RoundJoin({
    this.code = '',
    this.codeProblem,
    this.preview,
    this.isOwnRound = false,
    this.looking = SendingPhase.idle,
    this.name = '',
    this.nameProblem,
    this.joining = SendingPhase.idle,
    this.failure,
  });

  /// Was im Codefeld steht.
  final String code;

  /// Falsches Zeichen oder zu viele. Zu kurz ist beim Tippen kein Fehler.
  final RoundCodeReading? codeProblem;

  /// Die gefundene Runde. Steht sie da, geht es um den Namen.
  final RoundPreview? preview;

  /// Tritt ein Teamhandy bei? Dann fragt niemand nach einem Namen.
  bool get needsName => !(preview?.planned?.naming == RoundNaming.teams);

  /// Der Code gehört zu der Runde, in der man schon ist.
  final bool isOwnRound;

  /// Wie weit die Suche ist.
  final SendingPhase looking;

  /// Was im Namensfeld steht.
  final String name;

  /// Was am Namen nicht geht.
  final RoundNameProblem? nameProblem;

  /// Wie weit der Beitritt ist.
  final SendingPhase joining;

  /// Warum es nicht ging.
  final RallyFailure? failure;

  RoundJoin _with({
    String? name,
    RoundNameProblem? nameProblem,
    RallyFailure? failure,
  }) => RoundJoin(
    code: code,
    codeProblem: codeProblem,
    preview: preview,
    isOwnRound: isOwnRound,
    looking: looking,
    name: name ?? this.name,
    nameProblem: nameProblem,
    joining: joining,
    failure: failure,
  );

  RoundJoin _phased(SendingPhase looking, SendingPhase joining) => RoundJoin(
    code: code,
    codeProblem: codeProblem,
    preview: preview,
    isOwnRound: isOwnRound,
    looking: looking,
    name: name,
    nameProblem: nameProblem,
    joining: joining,
    failure: failure,
  );
}

/// Der Beitritt. Er überlebt den Weg über die Anmeldung und beginnt von vorn,
/// sobald er geklappt hat oder das Konto wechselt.
final NotifierProvider<RoundJoinNotifier, RoundJoin> roundJoinProvider =
    NotifierProvider<RoundJoinNotifier, RoundJoin>(RoundJoinNotifier.new);

/// Führt [roundJoinProvider].
class RoundJoinNotifier extends Notifier<RoundJoin> {
  late RoundSending _looking;
  late RoundSending _joining;

  @override
  RoundJoin build() {
    void phase() => state = state._phased(_looking.phase, _joining.phase);
    _looking = RoundSending(phase);
    _joining = RoundSending(phase);
    ref
      ..onDispose(_looking.dispose)
      ..onDispose(_joining.dispose)
      ..listen<String?>(roundAccountProvider, (String? before, String? now) {
        if (before != null && before != now) {
          _startOver();
        }
      })
      // Die eigene Runde kann erst nach dem Tippen bekannt werden.
      ..listen<CurrentRound>(currentRoundProvider, (_, CurrentRound now) {
        final RoundCodeReading reading = RoundCode.read(state.code);
        if (reading is RoundCodeRead && _isIn(now.snapshot, reading.code)) {
          state = _own;
        }
      });
    return const RoundJoin();
  }

  /// Die Seite geht auf. Mit [code] sieht sie gleich nach, bei wem man
  /// mitspielen würde. Beitreten muss die Person selbst.
  void reopen({String? code}) {
    if (code != null && code != state.code) {
      type(code);
    } else {
      state = state._with();
    }
  }

  /// Das Codefeld hat sich geändert. Ein vollständiger Code sucht von selbst.
  void type(String text) {
    final RoundCodeReading reading = RoundCode.read(text);
    state = RoundJoin(
      code: text,
      codeProblem: switch (reading) {
        RoundCodeWrongCharacter() || RoundCodeTooLong() => reading,
        RoundCodeRead() || RoundCodeTooShort() => null,
      },
      name: state.name,
      looking: _looking.phase,
      joining: _joining.phase,
    );
    if (reading is RoundCodeRead) {
      reportDetached(lookUp(), origin: 'rally.join.look_up');
    }
  }

  /// „Anderen Code eingeben“.
  void otherCode() => type('');

  /// Sieht nach, welche Runde zum Code gehört.
  Future<void> lookUp() async {
    final RoundCodeReading reading = RoundCode.read(state.code);
    if (reading is! RoundCodeRead) {
      return;
    }
    final String asked = state.code;
    state = state._with();
    if (_isIn(ref.read(currentRoundProvider).snapshot, reading.code)) {
      state = _own;
      return;
    }
    final RallyRounds rounds = ref.read(rallyRoundsProvider);
    RoundPreview? found;
    RallyFailure? failure;
    try {
      found = await _looking.run((
        'preview',
        reading.code,
      ), (_) => rounds.preview(reading.code));
    } on RallyFailure catch (refused) {
      failure = refused;
    }
    // Inzwischen steht etwas anderes im Feld, oder jemand anderes ist dran.
    if (!ref.mounted ||
        state.code != asked ||
        state.isOwnRound ||
        (found == null && failure == null) ||
        !identical(rounds, ref.read(rallyRoundsProvider))) {
      return;
    }
    state = RoundJoin(
      code: asked,
      preview: found,
      looking: _looking.phase,
      joining: _joining.phase,
      name: state.name,
      failure: failure,
    );
  }

  /// Der Name hat sich geändert.
  void rename(String name) => state = state._with(name: name);

  /// Tritt bei. Mit [leaveOther] verlässt die Person dabei ihre andere Runde,
  /// aber nur, wenn der Beitritt klappt.
  /// `true`, wenn sie danach dabei ist.
  Future<bool> join({bool leaveOther = false}) async {
    final RoundCodeReading reading = RoundCode.read(state.code);
    final RoundNameProblem? problem = state.needsName
        ? RoundName.problemOf(state.name)
        : null;
    if (reading is! RoundCodeRead || problem != null) {
      state = state._with(nameProblem: problem);
      return false;
    }
    state = state._with();
    final RallyRounds rounds = ref.read(rallyRoundsProvider);
    final String name = state.needsName ? RoundName.clean(state.name) : '';
    final RoundActionsNotifier actions = ref.read(
      roundActionsProvider.notifier,
    );
    try {
      final RoundSnapshot? joined = await _joining.run(
        ('join', reading.code, name, leaveOther),
        (String operationId) async {
          if (leaveOther) {
            // Was für das alte Team noch wartet, geht vorher hinaus. Danach
            // nähme der Server es nicht mehr an.
            await actions.sendWaiting();
          }
          return rounds.join(
            reading.code,
            name,
            operationId,
            leaveOther: leaveOther,
          );
        },
      );
      if (joined == null ||
          !ref.mounted ||
          !identical(rounds, ref.read(rallyRoundsProvider))) {
        return false;
      }
      _startOver();
      if (joined.isAppointment) {
        ref.read(openAppointmentProvider.notifier).enter(joined);
      } else {
        ref.read(currentRoundProvider.notifier).enter(joined);
      }
      return true;
    } on RallyFailure catch (failure) {
      if (ref.mounted) {
        state = state._with(failure: failure);
        if (failure is AlreadyInRound) {
          reportDetached(
            ref.read(currentRoundProvider.notifier).refresh(),
            origin: 'rally.join.already_in_round',
          );
        }
      }
      return false;
    }
  }

  void _startOver() =>
      state = RoundJoin(looking: _looking.phase, joining: _joining.phase);

  RoundJoin get _own =>
      RoundJoin(code: state.code, name: state.name, isOwnRound: true);

  static bool _isIn(RoundSnapshot? round, RoundCode code) =>
      (round?.isActive ?? false) && round?.code == code;
}
