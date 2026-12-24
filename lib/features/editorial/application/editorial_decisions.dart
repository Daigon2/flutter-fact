import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo eine Entscheidung steht.
enum DecisionState {
  /// Noch hier, lässt sich zurücknehmen.
  held,

  /// Unterwegs.
  sending,

  /// Angekommen.
  done,

  /// Nicht angekommen oder abgelehnt.
  failed,
}

/// Eine Entscheidung über eine Geschichte.
final class StoryDecision {
  /// Erzeugt sie.
  const StoryDecision({
    required this.operation,
    required this.story,
    required this.approval,
    required this.note,
    required this.pause,
    this.state = DecisionState.held,
    this.failure,
  });

  /// Kennung für den Server. Ein zweiter Versuch nimmt dieselbe.
  final String operation;

  /// Worüber.
  final OpenStory story;

  /// Die Freigabe, `null` beim Zurückgeben.
  final StoryApproval? approval;

  /// Der Satz beim Zurückgeben.
  final String note;

  /// So lange lässt sie sich zurücknehmen.
  final Duration pause;

  /// Wo sie steht.
  final DecisionState state;

  /// Warum sie gescheitert ist.
  final EditorialFailureKind? failure;

  /// Ob die Geschichte auf die Karte kommt.
  bool get isApproval => approval != null;

  /// Ob es um [other] in genau diesem Stand geht. Wer zurückzieht und neu
  /// einreicht, behält die Kennung und bekommt einen neuen Stand.
  bool isAbout(OpenStory other) =>
      story.id == other.id && story.version == other.version;

  /// Ob ein zweiter Versuch oder ein Zurück in den Stapel Sinn ergibt.
  bool get isOpenAgain =>
      state == DecisionState.failed && failure != EditorialFailureKind.gone;

  StoryDecision _with({DecisionState? state, EditorialFailureKind? failure}) =>
      StoryDecision(
        operation: operation,
        story: story,
        approval: approval,
        note: note,
        pause: pause,
        state: state ?? this.state,
        failure: failure,
      );
}

/// Was seit dem Öffnen der App entschieden wurde, die neueste zuerst.
final editorialDecisionsProvider =
    NotifierProvider<EditorialDecisions, List<StoryDecision>>(
      EditorialDecisions.new,
    );

/// Hält jede Entscheidung zehn Sekunden zurück und schickt sie dann ab (J216).
///
/// Wird die App vorher geschlossen, ist nichts entschieden. Im Hintergrund hält
/// die Zeit an, damit nichts hinausgeht, was niemand mehr sieht.
class EditorialDecisions extends Notifier<List<StoryDecision>> {
  /// Die Zeit zum Zurücknehmen.
  static const Duration pause = Duration(seconds: 10);

  /// Dieselbe mit Vorlesehilfe: bis der Hinweis vorgelesen und der Knopf
  /// gefunden ist, sind zehn Sekunden um.
  static const Duration longPause = Duration(seconds: 30);

  final Map<String, Timer> _timers = <String, Timer>{};

  /// Zählt die Konten. Eine Antwort für das vorige zählt nicht mehr.
  int _turn = 0;

  @override
  List<StoryDecision> build() {
    _turn++;
    ref
      ..watch(editorialAccountProvider)
      ..listen<bool>(appForegroundProvider, (_, bool isForeground) {
        isForeground ? _startAgain() : _stopAll();
      })
      ..onDispose(_stopAll);
    return const <StoryDecision>[];
  }

  /// Gibt [story] mit [note] zurück.
  void giveBack(
    OpenStory story,
    String note, {
    Duration pause = EditorialDecisions.pause,
  }) => _hold(story, null, note, pause);

  /// Setzt [story] mit allem aus [work] auf die Karte.
  void approve(
    OpenStory story,
    StoryWork work, {
    Duration pause = EditorialDecisions.pause,
  }) => _hold(story, approvalOf(story, work), '', pause);

  void _hold(
    OpenStory story,
    StoryApproval? approval,
    String note,
    Duration pause,
  ) {
    if (ref.read(editorialAccountProvider) == null ||
        state.any((StoryDecision d) => d.isAbout(story))) {
      return;
    }
    final StoryDecision decision = StoryDecision(
      operation: ref.read(editorialOperationIdProvider)(),
      story: story,
      approval: approval,
      note: note,
      pause: pause,
    );
    state = <StoryDecision>[decision, ...state];
    if (ref.read(appForegroundProvider)) {
      _start(decision);
    }
  }

  /// Nimmt eine zurück, die noch hier liegt oder nicht angekommen ist. Die
  /// Geschichte steht danach wieder im Stapel. `null`, wenn es zu spät ist.
  OpenStory? undo(String operation) {
    final StoryDecision? decision = _find(operation);
    if (decision == null ||
        !(decision.state == DecisionState.held || decision.isOpenAgain)) {
      return null;
    }
    _timers.remove(operation)?.cancel();
    state = <StoryDecision>[
      for (final StoryDecision d in state)
        if (d.operation != operation) d,
    ];
    return decision.story;
  }

  /// Schickt eine gescheiterte noch einmal ab.
  void retry(String operation) {
    if (_find(operation)?.isOpenAgain ?? false) {
      unawaited(_send(operation));
    }
  }

  StoryDecision? _find(String operation) =>
      state.where((StoryDecision d) => d.operation == operation).firstOrNull;

  void _put(StoryDecision changed) => state = <StoryDecision>[
    for (final StoryDecision d in state)
      d.operation == changed.operation ? changed : d,
  ];

  void _start(StoryDecision decision) {
    _timers[decision.operation]?.cancel();
    _timers[decision.operation] = Timer(decision.pause, () {
      _timers.remove(decision.operation);
      unawaited(_send(decision.operation));
    });
  }

  void _stopAll() {
    for (final Timer timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }

  void _startAgain() {
    for (final StoryDecision decision in state) {
      if (decision.state == DecisionState.held) {
        _start(decision);
      }
    }
  }

  Future<void> _send(String operation) async {
    final StoryDecision? decision = _find(operation);
    final String? account = ref.read(editorialAccountProvider);
    if (decision == null ||
        account == null ||
        decision.state == DecisionState.sending) {
      return;
    }
    final int turn = _turn;
    final EditorialRepository repository = ref.read(
      editorialRepositoryProvider,
    );
    _put(decision._with(state: DecisionState.sending));
    EditorialFailureKind? failure;
    try {
      if (decision.approval case final StoryApproval approval) {
        await repository.approve(account, approval, operation: operation);
      } else {
        await repository.giveBack(
          account,
          storyId: decision.story.id,
          version: decision.story.version,
          note: decision.note,
          operation: operation,
        );
      }
    } on EditorialFailure catch (error) {
      failure = error.kind;
    }
    if (!ref.mounted || turn != _turn) {
      return;
    }
    _put(
      decision._with(
        state: failure == null ? DecisionState.done : DecisionState.failed,
        failure: failure,
      ),
    );
    if (failure == null) {
      ref.read(storyWorksProvider.notifier).forget(decision.story.id);
    } else if (failure == EditorialFailureKind.gone ||
        failure == EditorialFailureKind.notAllowed) {
      ref.invalidate(openStoriesProvider(account));
    }
    ref.invalidate(editorialWaitingProvider(account));
  }
}
