import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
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

/// Eine Entscheidung und was aus ihr wurde.
sealed class EditorialDecision {
  const EditorialDecision({
    required this.operation,
    required this.pause,
    this.state = DecisionState.held,
    this.failure,
  });

  /// Kennung für den Server. Ein zweiter Versuch nimmt dieselbe.
  final String operation;

  /// So lange lässt sie sich zurücknehmen.
  final Duration pause;

  /// Wo sie steht.
  final DecisionState state;

  /// Warum sie gescheitert ist.
  final EditorialFailureKind? failure;

  /// Ob ein zweiter Versuch Sinn ergibt.
  bool get isOpenAgain =>
      state == DecisionState.failed && failure != EditorialFailureKind.gone;

  /// Ob sie sich gerade zurücknehmen lässt.
  bool get canUndo => state == DecisionState.held || isOpenAgain;

  EditorialDecision _with(DecisionState state, [EditorialFailure? failure]);
}

/// Eine Entscheidung über eine Geschichte.
final class StoryDecision extends EditorialDecision {
  /// Erzeugt sie.
  const StoryDecision({
    required super.operation,
    required this.story,
    required this.approval,
    required this.note,
    required super.pause,
    this.photo,
    super.state,
    super.failure,
  });

  /// Worüber.
  final OpenStory story;

  /// Die Freigabe, `null` beim Zurückgeben.
  final StoryApproval? approval;

  /// Der Satz beim Zurückgeben.
  final String note;

  /// Was danach zum Foto hinausgeht, `null` für nichts.
  final PhotoReview? photo;

  /// Ob die Geschichte auf die Karte kommt.
  bool get isApproval => approval != null;

  /// Ob es um [other] in genau diesem Stand geht. Wer zurückzieht und neu
  /// einreicht, behält die Kennung und bekommt einen neuen Stand.
  bool isAbout(OpenStory other) =>
      story.id == other.id && story.version == other.version;

  @override
  StoryDecision _with(DecisionState state, [EditorialFailure? failure]) =>
      StoryDecision(
        operation: operation,
        story: story,
        approval: approval,
        note: note,
        pause: pause,
        photo: photo,
        state: state,
        failure: failure?.kind,
      );
}

/// Eine Entscheidung über ein Foto, für sich oder gleich nach seiner
/// Geschichte.
final class PhotoDecision extends EditorialDecision {
  /// Erzeugt sie.
  const PhotoDecision({
    required super.operation,
    required this.review,
    required super.pause,
    this.story,
    this.isAfterReturn = false,
    this.now,
    super.state,
    super.failure,
  });

  /// Was mit welchem Foto geschieht.
  final PhotoReview review;

  /// Die Geschichte dazu, wenn dieses Gerät sie kennt.
  final OpenStory? story;

  /// Ob die Geschichte zurückgegeben ist. Der Server zeigt ihr Foto dann
  /// niemandem mehr, also lässt es sich auch nicht wieder öffnen.
  final bool isAfterReturn;

  /// Wie das Foto steht, wenn jemand anderes schneller war.
  final ReviewPhotoState? now;

  @override
  bool get canUndo => super.canUndo && !isAfterReturn;

  @override
  PhotoDecision _with(DecisionState state, [EditorialFailure? failure]) =>
      PhotoDecision(
        operation: operation,
        review: review,
        pause: pause,
        story: story,
        isAfterReturn: isAfterReturn,
        now: failure?.photoNow,
        state: state,
        failure: failure?.kind,
      );
}

/// Die Fotos aus [all], die nicht mit ihrer Geschichte geprüft werden: sie ist
/// schon entschieden, oder jemand hat das Foto gemeldet.
List<ReviewPhoto> loosePhotosOf(
  List<ReviewPhoto> all,
  List<EditorialDecision> decisions,
) => <ReviewPhoto>[
  for (final ReviewPhoto photo in all)
    if ((photo.isReported ||
            !photo.isStoryOpen ||
            _isJustApproved(photo, decisions)) &&
        !_isDecided(photo, decisions))
      photo,
];

/// Die Liste kann älter sein als die eigene Freigabe, etwa wenn danach das Netz
/// abreißt.
bool _isJustApproved(ReviewPhoto photo, List<EditorialDecision> decisions) =>
    decisions.whereType<StoryDecision>().any(
      (StoryDecision d) =>
          d.story.id == photo.submissionId &&
          d.isApproval &&
          d.state == DecisionState.done,
    );

/// Das neue Foto aus [all], das mit [story] zu prüfen ist.
ReviewPhoto? photoOfStory(
  OpenStory story,
  List<ReviewPhoto> all,
  List<EditorialDecision> decisions,
) => all
    .where(
      (ReviewPhoto photo) =>
          photo.submissionId == story.id &&
          !photo.isReported &&
          !_isDecided(photo, decisions),
    )
    .firstOrNull;

bool _isDecided(ReviewPhoto photo, List<EditorialDecision> decisions) =>
    decisions.whereType<PhotoDecision>().any(
      (PhotoDecision d) => d.review.photo.isSameAs(photo),
    );

/// Was seit dem Öffnen der App entschieden wurde, die neueste zuerst.
final editorialDecisionsProvider =
    NotifierProvider<EditorialDecisions, List<EditorialDecision>>(
      EditorialDecisions.new,
    );

/// Hält jede Entscheidung zehn Sekunden zurück und schickt sie dann ab (J216).
///
/// Wird die App vorher geschlossen, ist nichts entschieden. Im Hintergrund hält
/// die Zeit an, damit nichts hinausgeht, was niemand mehr sieht.
///
/// Gehört ein Foto dazu, geht erst die Geschichte hinaus und danach das Foto
/// als eigene Entscheidung (F11). Hakt es an der Geschichte, ist am Foto noch
/// nichts entschieden. Hakt es am Foto, steht die Geschichte ohne Foto da, und
/// nie umgekehrt.
class EditorialDecisions extends Notifier<List<EditorialDecision>> {
  /// Die Zeit zum Zurücknehmen.
  static const Duration pause = Duration(seconds: 10);

  /// Dieselbe mit Vorlesehilfe: bis der Hinweis vorgelesen und der Knopf
  /// gefunden ist, sind zehn Sekunden um.
  static const Duration longPause = Duration(seconds: 30);

  final Map<String, Timer> _timers = <String, Timer>{};

  /// Zählt die Konten. Eine Antwort für das vorige zählt nicht mehr.
  int _turn = 0;

  @override
  List<EditorialDecision> build() {
    _turn++;
    ref
      ..watch(editorialAccountProvider)
      ..listen<bool>(appForegroundProvider, (_, bool isForeground) {
        isForeground ? _startAgain() : _stopAll();
      })
      ..onDispose(_stopAll);
    return const <EditorialDecision>[];
  }

  /// Gibt [story] mit [note] zurück und schickt danach [photo].
  void giveBack(
    OpenStory story,
    String note, {
    PhotoReview? photo,
    Duration pause = EditorialDecisions.pause,
  }) => _holdStory(story, null, note, photo, pause);

  /// Setzt [story] mit allem aus [work] auf die Karte und schickt danach
  /// [photo].
  void approve(
    OpenStory story,
    StoryWork work, {
    PhotoReview? photo,
    Duration pause = EditorialDecisions.pause,
  }) => _holdStory(story, approvalOf(story, work), '', photo, pause);

  /// Entscheidet über ein Foto, das nicht mit seiner Geschichte geprüft wird.
  void reviewPhoto(
    PhotoReview review, {
    OpenStory? story,
    Duration pause = EditorialDecisions.pause,
  }) {
    if (!_isDecided(review.photo, state)) {
      _hold(
        PhotoDecision(
          operation: ref.read(editorialOperationIdProvider)(),
          review: review,
          story: story,
          pause: pause,
        ),
      );
    }
  }

  void _holdStory(
    OpenStory story,
    StoryApproval? approval,
    String note,
    PhotoReview? photo,
    Duration pause,
  ) {
    if (!state.any((d) => d is StoryDecision && d.isAbout(story))) {
      _hold(
        StoryDecision(
          operation: ref.read(editorialOperationIdProvider)(),
          story: story,
          approval: approval,
          note: note,
          photo: photo,
          pause: pause,
        ),
      );
    }
  }

  void _hold(EditorialDecision decision) {
    if (ref.read(editorialAccountProvider) == null) {
      return;
    }
    state = <EditorialDecision>[decision, ...state];
    if (ref.read(appForegroundProvider)) {
      _start(decision);
    }
  }

  /// Nimmt eine zurück, die noch hier liegt oder nicht angekommen ist. Danach
  /// ist wieder offen, worum es ging. `false`, wenn es zu spät ist.
  bool undo(String operation) {
    if (!(_find(operation)?.canUndo ?? false)) {
      return false;
    }
    _timers.remove(operation)?.cancel();
    state = <EditorialDecision>[
      for (final EditorialDecision d in state)
        if (d.operation != operation) d,
    ];
    return true;
  }

  /// Schickt eine gescheiterte noch einmal ab.
  void retry(String operation) {
    if (_find(operation)?.isOpenAgain ?? false) {
      unawaited(_send(operation));
    }
  }

  EditorialDecision? _find(String operation) => state
      .where((EditorialDecision d) => d.operation == operation)
      .firstOrNull;

  void _put(EditorialDecision changed) => state = <EditorialDecision>[
    for (final EditorialDecision d in state)
      d.operation == changed.operation ? changed : d,
  ];

  void _start(EditorialDecision decision) {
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
    for (final EditorialDecision decision in state) {
      if (decision.state == DecisionState.held) {
        _start(decision);
      }
    }
  }

  Future<void> _send(String operation) async {
    final EditorialDecision? decision = _find(operation);
    final String? account = ref.read(editorialAccountProvider);
    if (decision == null ||
        account == null ||
        decision.state == DecisionState.sending) {
      return;
    }
    final int turn = _turn;
    _put(decision._with(DecisionState.sending));
    EditorialFailure? failure;
    try {
      await _deliver(account, decision);
    } on EditorialFailure catch (error) {
      failure = error;
    }
    // Das Konto auch selbst vergleichen: nach einem Wechsel zählt [_turn] erst
    // beim nächsten Aufbau weiter, und das Foto ginge für das neue hinaus.
    if (!ref.mounted ||
        turn != _turn ||
        ref.read(editorialAccountProvider) != account) {
      return;
    }
    _put(
      decision._with(
        failure == null ? DecisionState.done : DecisionState.failed,
        failure,
      ),
    );
    final bool isStale =
        failure == null ||
        failure.kind == EditorialFailureKind.gone ||
        failure.kind == EditorialFailureKind.notAllowed;
    switch (decision) {
      case StoryDecision():
        if (failure == null) {
          ref.read(storyWorksProvider.notifier).forget(decision.story.id);
          _sendPhotoOf(decision);
        } else if (isStale) {
          ref.invalidate(openStoriesProvider(account));
        }
        ref.invalidate(editorialWaitingProvider(account));
      case PhotoDecision():
        if (failure == null) {
          ref
              .read(photoWorksProvider.notifier)
              .forget(decision.review.photo.id);
        }
    }
    // Mit der Geschichte ändert sich auch, wo ihr Foto wartet.
    if (isStale) {
      ref.invalidate(reviewPhotosProvider(account));
    }
  }

  Future<void> _deliver(String account, EditorialDecision decision) =>
      switch (decision) {
        PhotoDecision() =>
          ref
              .read(editorialPhotoRepositoryProvider)
              .review(account, decision.review, operation: decision.operation),
        StoryDecision(:final StoryApproval approval) =>
          ref
              .read(editorialRepositoryProvider)
              .approve(account, approval, operation: decision.operation),
        StoryDecision() =>
          ref
              .read(editorialRepositoryProvider)
              .giveBack(
                account,
                storyId: decision.story.id,
                version: decision.story.version,
                note: decision.note,
                operation: decision.operation,
              ),
      };

  /// Das Foto hatte seine Zeit schon mit der Geschichte.
  void _sendPhotoOf(StoryDecision decision) {
    if (decision.photo case final PhotoReview review) {
      final PhotoDecision photo = PhotoDecision(
        operation: ref.read(editorialOperationIdProvider)(),
        review: review,
        story: decision.story,
        isAfterReturn: !decision.isApproval,
        pause: Duration.zero,
      );
      state = <EditorialDecision>[photo, ...state];
      unawaited(_send(photo.operation));
    }
  }
}
