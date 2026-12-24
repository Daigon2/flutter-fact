import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/editorial/application/editorial_decisions.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/translation_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_lists.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/give_back_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/photo_stage.dart';
import 'package:fact_app/features/editorial/presentation/widgets/photo_steps.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart'
    show EditorialParts;

enum _Step {
  start,
  all,
  decided,
  photos,
  loosePhoto,
  loosePhotoTexts,
  reading,
  photo,
  photoTexts,
  category,
  translation,
  comparing,
  wording,
  lastLook,
}

/// Ein Halt auf dem Weg, mit der Geschichte oder dem Foto, um das es geht.
typedef _Stop = ({_Step step, String? id});

const _Stop _start = (step: _Step.start, id: null);

/// Die Seite der Redaktion, `/editorial` (P141).
///
/// Eine Geschichte nach der anderen, die älteste zuerst: lesen, nehmen oder
/// zurückgeben, und danach zehn Sekunden Zeit, es sich anders zu überlegen.
/// Ob jemand darf, entscheidet allein der Server.
class EditorialPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const EditorialPage({
    required this.parts,
    required this.onClose,
    required this.onSignIn,
    super.key,
  });

  /// Was andere Features beisteuern.
  final EditorialParts parts;

  /// Verlassen.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  @override
  ConsumerState<EditorialPage> createState() => _EditorialPageState();
}

class _EditorialPageState extends ConsumerState<EditorialPage> {
  /// Der Weg hierher. Zurück nimmt den letzten Halt weg.
  List<_Stop> _trail = const <_Stop>[_start];

  /// Was in diesem Durchgang mit „Später“ übersprungen ist.
  final Set<String> _later = <String>{};

  /// Gescheiterte Entscheidungen, die schon in der Liste gelesen wurden.
  final Set<String> _seen = <String>{};

  /// Hinweis nach dem letzten Einfügen, als Schlüssel.
  String? _pasteNote;

  EditorialDecisions get _decisions =>
      ref.read(editorialDecisionsProvider.notifier);

  void _go(_Step step, [String? id]) =>
      setState(() => _trail = <_Stop>[..._trail, (step: step, id: id)]);

  /// Von vorn: die Übersicht und darauf [stops].
  void _reset([List<_Stop> stops = const <_Stop>[]]) =>
      setState(() => _trail = <_Stop>[_start, ...stops]);

  void _back() {
    if (_trail.length == 1) {
      widget.onClose();
      return;
    }
    setState(() {
      _pasteNote = null;
      _trail = _trail.sublist(0, _trail.length - 1);
    });
  }

  /// Weiter mit der nächsten ungelesenen, danach mit den genommenen, sonst zur
  /// Übersicht.
  void _next() {
    final _Stacks stacks = _stacks(
      ref.read(openStoriesProvider(_account!)).value,
    );
    final OpenStory? next = (stacks.fresh.isEmpty ? stacks.taken : stacks.fresh)
        .where((OpenStory s) => !_later.contains(s.id))
        .firstOrNull;
    if (next == null) {
      _reset();
    } else {
      _open(next, fromStart: true);
    }
  }

  /// Eine genommene geht gleich zur nächsten offenen Frage. Zurück führt zum
  /// Lesen, dort lässt sie sich auch zurückgeben.
  void _open(OpenStory story, {bool fromStart = false}) {
    final StoryWork work = ref.read(storyWorksProvider.notifier).of(story);
    final List<_Stop> stops = <_Stop>[
      if (!fromStart) ..._trail.skip(1),
      (step: _Step.reading, id: story.id),
      if (work.isTaken) (step: _stepFor(story, work), id: story.id),
    ];
    _pasteNote = null;
    _reset(stops);
  }

  String? get _account => ref.read(editorialAccountProvider);

  /// Das neue Foto zu [story], `null` ohne eines.
  ReviewPhoto? _photoOf(OpenStory story) => photoOfStory(
    story,
    ref.read(reviewPhotosProvider(_account!)).value?.photos ??
        const <ReviewPhoto>[],
    ref.read(editorialDecisionsProvider),
  );

  /// Die Fotos, die für sich geprüft werden.
  List<ReviewPhoto> get _loosePhotos => loosePhotosOf(
    ref.read(reviewPhotosProvider(_account!)).value?.photos ??
        const <ReviewPhoto>[],
    ref.read(editorialDecisionsProvider),
  );

  PhotoWork _photoWork(ReviewPhoto photo) =>
      ref.read(photoWorksProvider.notifier).of(photo.id);

  /// Die Geschichte zu [photo], wenn dieses Gerät sie gerade entschieden hat.
  /// Der Server nennt sie nicht (D99).
  OpenStory? _storyOf(ReviewPhoto photo) => ref
      .read(editorialDecisionsProvider)
      .whereType<StoryDecision>()
      .where((StoryDecision d) => d.story.id == photo.submissionId)
      .firstOrNull
      ?.story;

  _Step _stepFor(OpenStory story, StoryWork work) {
    if (_photoOf(story) case final ReviewPhoto photo) {
      switch (photoQuestionOf(_photoWork(photo))) {
        case PhotoQuestion.verdict:
          return _Step.photo;
        case PhotoQuestion.texts:
          return _Step.photoTexts;
        case null:
      }
    }
    final List<StoryQuestion> open = openQuestionsOf(story, work);
    return open.contains(StoryQuestion.category)
        ? _Step.category
        // Vor der Übersetzung: beides soll mit auf das Blatt.
        : open.contains(StoryQuestion.source) ||
              open.contains(StoryQuestion.original)
        ? _Step.wording
        : open.contains(StoryQuestion.translation)
        ? _Step.translation
        : _Step.lastLook;
  }

  /// Nach einem Urteil zum Foto: wer noch liest, liest weiter.
  void _afterPhoto(OpenStory story) {
    if (ref.read(storyWorksProvider.notifier).of(story).isTaken) {
      _advance(story);
    } else {
      setState(
        () => _trail = <_Stop>[
          ..._trail.takeWhile((_Stop s) => s.step != _Step.reading),
          (step: _Step.reading, id: story.id),
        ],
      );
    }
  }

  /// Nach einer beantworteten Frage: die nächste, an Stelle der jetzigen.
  void _advance(OpenStory story) {
    final StoryWork work = ref.read(storyWorksProvider.notifier).of(story);
    setState(() {
      _pasteNote = null;
      _trail = <_Stop>[
        ..._trail.takeWhile((_Stop s) => s.step != _Step.reading),
        (step: _Step.reading, id: story.id),
        (step: _stepFor(story, work), id: story.id),
      ];
    });
  }

  _Stacks _stacks(OpenStories? open) {
    final Iterable<StoryDecision> decisions = ref
        .read(editorialDecisionsProvider)
        .whereType<StoryDecision>();
    final Map<String, StoryWork> works = ref.read(storyWorksProvider);
    final List<OpenStory> waiting = <OpenStory>[
      for (final OpenStory story in open?.stories ?? const <OpenStory>[])
        if (!decisions.any((StoryDecision d) => d.isAbout(story))) story,
    ];
    return (
      fresh: <OpenStory>[
        for (final OpenStory s in waiting)
          if (!workOn(works, s).isTaken) s,
      ],
      taken: <OpenStory>[
        for (final OpenStory s in waiting)
          if (workOn(works, s).isTaken) s,
      ],
    );
  }

  Duration get _pause => MediaQuery.accessibleNavigationOf(context)
      ? EditorialDecisions.longPause
      : EditorialDecisions.pause;

  Future<void> _giveBack(OpenStory story) async {
    final String? account = _account;
    final Duration pause = _pause;
    final AppStrings strings = ref.read(appStringsProvider);
    final ReviewPhoto? photo = _photoOf(story);
    final PhotoReview? review = photo == null
        ? null
        : photoReviewOf(photo, _photoWork(photo), storyAppears: false);
    final String? note = await showGiveBackSheet(
      context,
      story,
      photoNote: photo == null
          ? null
          : review == null
          ? strings.text('editorial.photo.back.waits')
          : strings.text(
              'editorial.photo.back.refused',
              params: <String, String>{
                'reason': strings.text(
                  'editorial.photo.reason.${review.reason?.name}',
                ),
              },
            ),
    );
    // Das Konto kann gewechselt haben, während das Blatt offen war.
    if (note == null || !mounted || _account != account || account == null) {
      return;
    }
    _decisions.giveBack(story, note, photo: review, pause: pause);
    _next();
  }

  void _approve(OpenStory story) {
    final StoryWork work = ref.read(storyWorksProvider.notifier).of(story);
    if (!story.canBeApproved || openQuestionsOf(story, work).isNotEmpty) {
      return;
    }
    final ReviewPhoto? photo = _photoOf(story);
    _decisions.approve(
      story,
      work,
      // Kam das Foto erst jetzt dazu, wartet es danach für sich.
      photo: photo == null
          ? null
          : photoReviewOf(photo, _photoWork(photo), storyAppears: true),
      pause: _pause,
    );
    _next();
  }

  /// Lehnt ein neues Foto ab, mit einem Grund.
  Future<void> _refusePhoto(OpenStory story, ReviewPhoto photo) async {
    final PhotoReason? reason = await _askReason();
    if (reason != null) {
      ref
          .read(photoWorksProvider.notifier)
          .update(
            photo.id,
            (PhotoWork w) => w.decided(PhotoVerdict.refuse, reason: reason),
          );
      _afterPhoto(story);
    }
  }

  /// Lehnt ein Foto für sich ab oder entfernt es.
  Future<void> _dropLoose(ReviewPhoto photo, PhotoAction action) async {
    final PhotoReason? reason = await _askReason(
      isRemoval: action == PhotoAction.remove,
    );
    if (reason != null) {
      _decideLoose(PhotoReview(photo: photo, action: action, reason: reason));
    }
  }

  /// `null` auch, wenn inzwischen jemand anderes angemeldet ist.
  Future<PhotoReason?> _askReason({bool isRemoval = false}) async {
    final String? account = _account;
    final PhotoReason? reason = await showPhotoReasonSheet(
      context,
      isRemoval: isRemoval,
    );
    return mounted && account != null && _account == account ? reason : null;
  }

  void _decideLoose(PhotoReview review) {
    _decisions.reviewPhoto(
      review,
      story: _storyOf(review.photo),
      pause: _pause,
    );
    _toPhotos();
  }

  /// Zu den übrigen Fotos, oder zur Übersicht, wenn keines mehr wartet.
  void _toPhotos() => _reset(<_Stop>[
    if (_loosePhotos.isNotEmpty) (step: _Step.photos, id: null),
  ]);

  void _undo(EditorialDecision decision) {
    if (!_decisions.undo(decision.operation)) {
      return;
    }
    switch (decision) {
      case StoryDecision(isApproval: true, :final OpenStory story):
        _open(story);
      case StoryDecision(:final OpenStory story):
        _reset(<_Stop>[(step: _Step.reading, id: story.id)]);
      case PhotoDecision(:final PhotoReview review):
        _reset(<_Stop>[
          (step: _Step.photos, id: null),
          (step: _Step.loosePhoto, id: review.photo.id),
        ]);
    }
  }

  Future<void> _paste(OpenStory story) async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _trail.last.id != story.id) {
      return;
    }
    final String text = data?.text?.trim() ?? '';
    final StoryWorks works = ref.read(storyWorksProvider.notifier);
    final published = storyAsPublished(story, works.of(story));
    final PastedTranslation pasted = readTranslationSheet(text);
    if (text.isEmpty) {
      setState(() => _pasteNote = 'editorial.paste.empty');
      return;
    }
    if (pasted.body == published.original.body.trim()) {
      setState(() => _pasteNote = 'editorial.paste.same');
      return;
    }
    works.update(
      story,
      (StoryWork work) => work.copyWith(
        translatedTitle: pasted.title,
        translatedBody: pasted.body,
        translatedSource: pasted.source,
      ),
    );
    _pasteNote = pasted.isSplit ? null : 'editorial.paste.unsplit';
    _go(_Step.comparing, story.id);
  }

  @override
  Widget build(BuildContext context) {
    // Ein anderes Konto fängt vorn an.
    ref.listen<String?>(editorialAccountProvider, (_, _) {
      _later.clear();
      _seen.clear();
      _pasteNote = null;
      _reset();
    });
    return PopScope(
      canPop: _trail.length == 1,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          _back();
        }
      },
      child: KeyedSubtree(
        // Jeder Halt fängt oben an.
        key: ValueKey<(int, _Stop)>((_trail.length, _trail.last)),
        child: _page(context),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? account = ref.watch(editorialAccountProvider);
    if (account == null) {
      return _message(
        strings,
        title: strings.text('editorial.noAccount.title'),
        body: strings.text('editorial.noAccount.body'),
        button: strings.text('auth.signIn'),
        onPressed: widget.onSignIn,
      );
    }
    ref
      ..watch(storyWorksProvider)
      ..watch(photoWorksProvider)
      ..watch(editorialDecisionsProvider);
    final AsyncValue<OpenStories> loading = ref.watch(
      openStoriesProvider(account),
    );
    final OpenStories? open = loading.value;
    if (open == null) {
      return loading.hasError
          ? _message(
              strings,
              title: strings.text('editorial.failed.title'),
              body: ref.watch(failedTextProvider('editorial.loadFailed')),
              button: strings.text('editorial.retry'),
              onPressed: () => ref
                  .read(loadRecoveryProvider)
                  .retryNow(also: openStoriesProvider(account)),
            )
          : _frame(
              strings,
              children: <Widget>[
                const SizedBox(height: 80),
                Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: strings.text('editorial.loading'),
                  ),
                ),
              ],
            );
    }
    if (open.refusal case final EditorialFailureKind kind) {
      return _message(
        strings,
        title: strings.text('editorial.refusal.${kind.name}.title'),
        body: strings.text('editorial.refusal.${kind.name}'),
        button: strings.text('editorial.leave'),
        onPressed: widget.onClose,
      );
    }
    ref.watch(reviewPhotosProvider(account));
    final _Stacks stacks = _stacks(open);
    final _Stop stop = _trail.last;
    switch (stop.step) {
      case _Step.start:
        return _startPage(strings, stacks);
      case _Step.all:
        return _allPage(strings, stacks);
      case _Step.decided:
        return _decidedPage(strings);
      case _Step.photos:
        return _photosPage(strings);
      case _Step.loosePhoto || _Step.loosePhotoTexts:
        final ReviewPhoto? photo = _loosePhotos
            .where((ReviewPhoto p) => p.id == stop.id)
            .firstOrNull;
        return photo == null
            ? _photoGone(strings, _toPhotos)
            : photo.isReported
            ? _reportedPage(strings, photo)
            : stop.step == _Step.loosePhoto
            ? _loosePage(strings, photo)
            : _photoTextsPage(
                strings,
                photo,
                button: 'editorial.photo.show',
                needsPicture: true,
                onDone: () => _decideLoose(
                  photoReviewOf(photo, _photoWork(photo), storyAppears: true)!,
                ),
              );
      case _:
        final OpenStory? story = <OpenStory>[
          ...stacks.fresh,
          ...stacks.taken,
        ].where((OpenStory s) => s.id == stop.id).firstOrNull;
        return story == null
            ? _message(
                strings,
                title: strings.text('editorial.gone.title'),
                body: strings.text('editorial.gone.body'),
                button: strings.text('editorial.gone.next'),
                onPressed: _next,
              )
            : _storyPage(strings, stop.step, story, stacks);
    }
  }

  Widget _frame(
    AppStrings strings, {
    required List<Widget> children,
    List<Widget> actions = const <Widget>[],
    Widget? aside,
    bool pinsActions = true,
    bool showsBanner = true,
  }) => EditorialFrame(
    backLabel: strings.text('common.back'),
    onBack: _back,
    aside: aside,
    banner: showsBanner ? _banner(strings) : null,
    pinsActions: pinsActions,
    actions: actions,
    children: children,
  );

  Widget _message(
    AppStrings strings, {
    required String title,
    required String body,
    required String button,
    required VoidCallback onPressed,
  }) => _frame(
    strings,
    actions: <Widget>[PrimaryButton(label: button, onPressed: onPressed)],
    children: <Widget>[
      const SizedBox(height: 32),
      EditorialHeadline(title),
      const SizedBox(height: 10),
      EditorialBody(body),
    ],
  );

  Widget _photoGone(AppStrings strings, VoidCallback onNext) => _message(
    strings,
    title: strings.text('editorial.photo.gone.title'),
    body: strings.text('editorial.photo.gone.body'),
    button: strings.text('editorial.gone.next'),
    onPressed: onNext,
  );

  /// Die neueste Entscheidung, die noch etwas braucht: Zeit oder einen Blick.
  Widget? _banner(AppStrings strings) {
    final EditorialDecision? decision = ref
        .read(editorialDecisionsProvider)
        .where(
          (EditorialDecision d) => switch (d.state) {
            DecisionState.held => true,
            DecisionState.failed => !_seen.contains(d.operation),
            DecisionState.sending || DecisionState.done => false,
          },
        )
        .firstOrNull;
    if (decision == null) {
      return null;
    }
    final bool isHeld = decision.state == DecisionState.held;
    return EditorialNotice(
      key: ValueKey<String>('${decision.operation}-${decision.state.name}'),
      decisionNotice(strings, decision),
      icon: isHeld ? Icons.schedule : Icons.error_outline,
      isProblem: !isHeld,
      isAnnounced: true,
      actionLabel: strings.text(isHeld ? 'editorial.undo' : 'editorial.look'),
      onAction: isHeld ? () => _undo(decision) : () => _go(_Step.decided),
    );
  }

  Widget _startPage(AppStrings strings, _Stacks stacks) {
    final int fresh = stacks.fresh.length;
    final int taken = stacks.taken.length;
    final OpenStory? first = stacks.fresh.firstOrNull;
    final List<ReviewPhoto> photos = _loosePhotos;
    final int reported = photos.where((ReviewPhoto p) => p.isReported).length;
    return _frame(
      strings,
      actions: <Widget>[
        if (first != null || taken > 0)
          PrimaryButton(
            key: EditorialKeys.begin,
            label: strings.text(
              first != null ? 'editorial.begin' : 'editorial.continue',
            ),
            onPressed: () {
              _later.clear();
              _open(first ?? stacks.taken.first, fromStart: true);
            },
          )
        else
          EditorialOutlinedButton(
            label: strings.text('editorial.checkAgain'),
            onPressed: () => ref
              ..invalidate(openStoriesProvider(_account!))
              ..invalidate(reviewPhotosProvider(_account!)),
          ),
      ],
      children: <Widget>[
        const SizedBox(height: 8),
        EditorialHeadline(
          fresh > 0
              ? strings.plural('editorial.waiting', fresh)
              : strings.text('editorial.empty.title'),
        ),
        const SizedBox(height: 8),
        EditorialBody(
          fresh > 0
              ? strings.text('editorial.intro')
              : taken > 0
              ? strings.plural('editorial.empty.taken', taken)
              : strings.text('editorial.empty.body'),
        ),
        const SizedBox(height: 20),
        if (first != null) ...<Widget>[
          StoryTeaser(
            story: first,
            parts: widget.parts,
            onTap: () => _open(first),
          ),
          const SizedBox(height: 12),
        ],
        if (fresh + taken > 1)
          EditorialRow(
            key: EditorialKeys.all,
            title: strings.text('editorial.all'),
            subtitle: taken > 0
                ? strings.plural('editorial.all.taken', taken)
                : null,
            onTap: () => _go(_Step.all),
          ),
        if (photos.isNotEmpty)
          EditorialRow(
            key: EditorialPhotoKeys.all,
            title: strings.plural('editorial.photos.waiting', photos.length),
            subtitle: reported == 0
                ? null
                : strings.text(
                    'editorial.photos.reported',
                    params: <String, String>{'n': '$reported'},
                  ),
            onTap: () => _go(_Step.photos),
          ),
        if (ref.read(editorialDecisionsProvider).isNotEmpty)
          EditorialRow(
            key: EditorialKeys.decided,
            title: strings.text('editorial.decided'),
            subtitle: strings.text('editorial.decided.sub'),
            onTap: () => _go(_Step.decided),
          ),
        if (ref.read(reviewPhotosProvider(_account!)).value?.isMissing ??
            false) ...<Widget>[
          const SizedBox(height: 12),
          EditorialNotice(strings.text('editorial.photos.off')),
        ],
      ],
    );
  }

  Widget _allPage(AppStrings strings, _Stacks stacks) => _frame(
    strings,
    children: <Widget>[
      EditorialHeadline(strings.text('editorial.all')),
      for (final (String label, List<OpenStory> stories)
          in <(String, List<OpenStory>)>[
            ('editorial.all.fresh', stacks.fresh),
            ('editorial.all.takenTitle', stacks.taken),
          ])
        if (stories.isNotEmpty) ...<Widget>[
          EditorialLabel(strings.text(label)),
          for (final OpenStory story in stories)
            StoryRow(
              key: EditorialKeys.story(story.id),
              story: story,
              parts: widget.parts,
              onTap: () => _open(story),
            ),
        ],
      if (stacks.fresh.isEmpty && stacks.taken.isEmpty) ...<Widget>[
        const SizedBox(height: 10),
        EditorialBody(strings.text('editorial.empty.body')),
      ],
    ],
  );

  Widget _photosPage(AppStrings strings) {
    final List<ReviewPhoto> photos = _loosePhotos;
    return _frame(
      strings,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.photos.title')),
        const SizedBox(height: 8),
        EditorialBody(
          strings.text(
            photos.isEmpty
                ? 'editorial.photos.empty'
                : 'editorial.photos.intro',
          ),
        ),
        const SizedBox(height: 16),
        for (final ReviewPhoto photo in photos)
          PhotoListRow(
            key: EditorialPhotoKeys.photo(photo.id),
            photo: photo,
            story: _storyOf(photo),
            onTap: () => _go(_Step.loosePhoto, photo.id),
          ),
      ],
    );
  }

  /// Ein neues Foto, dessen Geschichte schon auf der Karte steht.
  Widget _loosePage(AppStrings strings, ReviewPhoto photo) => _frame(
    strings,
    actions: _photoChoice(
      strings,
      photo,
      onRefuse: () => unawaited(_dropLoose(photo, PhotoAction.reject)),
      onTake: () => _go(_Step.loosePhotoTexts, photo.id),
    ),
    children: <Widget>[PhotoVerdictStep(photo: photo, story: _storyOf(photo))],
  );

  Widget _reportedPage(AppStrings strings, ReviewPhoto photo) => _frame(
    strings,
    actions: _choice(
      no: EditorialOutlinedButton(
        key: EditorialPhotoKeys.remove,
        label: strings.text('editorial.photo.remove'),
        onPressed: () => unawaited(_dropLoose(photo, PhotoAction.remove)),
      ),
      yes: PrimaryButton(
        key: EditorialPhotoKeys.restore,
        label: strings.text(
          photo.state == ReviewPhotoState.hidden
              ? 'editorial.photo.restore'
              : 'editorial.photo.keep',
        ),
        onPressed: shownPictureOf(ref, photo) == null
            ? null
            : () => _decideLoose(
                PhotoReview(photo: photo, action: PhotoAction.restore),
              ),
      ),
    ),
    children: <Widget>[PhotoReportStep(photo: photo)],
  );

  /// „Nicht nehmen“ und „Nehmen“. Nehmen geht erst, wenn das Bild zu sehen ist.
  List<Widget> _photoChoice(
    AppStrings strings,
    ReviewPhoto photo, {
    required VoidCallback onRefuse,
    required VoidCallback onTake,
  }) => _choice(
    no: EditorialOutlinedButton(
      key: EditorialPhotoKeys.refuse,
      label: strings.text('editorial.photo.refuse'),
      onPressed: onRefuse,
    ),
    yes: PrimaryButton(
      key: EditorialPhotoKeys.take,
      label: strings.text('editorial.take'),
      onPressed: shownPictureOf(ref, photo) == null
          ? null
          : () {
              ref
                  .read(photoWorksProvider.notifier)
                  .update(
                    photo.id,
                    (PhotoWork w) => w.decided(PhotoVerdict.take),
                  );
              onTake();
            },
    ),
  );

  Widget _photoTextsPage(
    AppStrings strings,
    ReviewPhoto photo, {
    required String button,
    required VoidCallback onDone,
    bool needsPicture = false,
  }) => _frame(
    strings,
    pinsActions: false,
    actions: <Widget>[
      PrimaryButton(
        key: EditorialPhotoKeys.textsDone,
        label: strings.text(button),
        onPressed:
            photoQuestionOf(_photoWork(photo)) != null ||
                (needsPicture && shownPictureOf(ref, photo) == null)
            ? null
            : onDone,
      ),
    ],
    children: <Widget>[
      PhotoTextsStep(key: ValueKey<String>(photo.id), photo: photo),
    ],
  );

  /// Was beim Lesen und beim letzten Blick zum Foto zu sagen ist.
  Widget? _photoPart(AppStrings strings, OpenStory story) {
    if (_photoOf(story) case final ReviewPhoto photo) {
      return PhotoRow(photo: photo, onTap: () => _go(_Step.photo, story.id));
    }
    final AsyncValue<ReviewPhotos> photos = ref.read(
      reviewPhotosProvider(_account!),
    );
    return photos.hasError && !photos.hasValue
        ? Padding(
            padding: const EdgeInsets.only(top: 16),
            child: EditorialNotice(
              strings.text('editorial.photo.unknown'),
              actionLabel: strings.text('editorial.retry'),
              onAction: () => ref
                  .read(loadRecoveryProvider)
                  .retryNow(also: reviewPhotosProvider(_account!)),
            ),
          )
        : null;
  }

  Widget _decidedPage(AppStrings strings) {
    final List<EditorialDecision> decisions = ref.read(
      editorialDecisionsProvider,
    );
    // Wer die Liste sieht, braucht den Hinweis daraus nicht noch einmal.
    _seen.addAll(<String>[
      for (final EditorialDecision d in decisions)
        if (d.state == DecisionState.failed) d.operation,
    ]);
    return _frame(
      strings,
      showsBanner: false,
      children: <Widget>[
        EditorialHeadline(strings.text('editorial.decided')),
        const SizedBox(height: 8),
        EditorialBody(strings.text('editorial.decided.sub')),
        const SizedBox(height: 16),
        for (final EditorialDecision decision in decisions)
          DecisionCard(
            key: ValueKey<String>(decision.operation),
            decision: decision,
            onUndo: () => _undo(decision),
            onRetry: () {
              _seen.remove(decision.operation);
              _decisions.retry(decision.operation);
            },
          ),
      ],
    );
  }

  Widget _storyPage(
    AppStrings strings,
    _Step step,
    OpenStory story,
    _Stacks stacks,
  ) {
    final StoryWork work = workOn(ref.read(storyWorksProvider), story);
    final StoryWorks works = ref.read(storyWorksProvider.notifier);
    final Widget laterButton = EditorialQuietButton(
      key: EditorialKeys.later,
      label: strings.text(
        step == _Step.reading ? 'editorial.later' : 'editorial.laterBatch',
      ),
      onPressed: () {
        _later.add(story.id);
        _next();
      },
    );
    switch (step) {
      case _Step.photo || _Step.photoTexts:
        final ReviewPhoto? photo = _photoOf(story);
        if (photo == null) {
          return _photoGone(strings, () => _afterPhoto(story));
        }
        if (step == _Step.photoTexts) {
          return _photoTextsPage(
            strings,
            photo,
            button: 'editorial.fits',
            onDone: () => _afterPhoto(story),
          );
        }
        return _frame(
          strings,
          aside: EditorialQuietButton(
            key: EditorialPhotoKeys.later,
            label: strings.text('editorial.photo.later'),
            onPressed: () {
              ref
                  .read(photoWorksProvider.notifier)
                  .update(photo.id, (w) => w.decided(PhotoVerdict.later));
              _afterPhoto(story);
            },
          ),
          actions: _photoChoice(
            strings,
            photo,
            onRefuse: () => unawaited(_refusePhoto(story, photo)),
            onTake: () => _go(_Step.photoTexts, story.id),
          ),
          children: <Widget>[PhotoVerdictStep(photo: photo, story: story)],
        );
      case _Step.category:
        return _frame(
          strings,
          actions: <Widget>[laterButton],
          children: <Widget>[
            CategoryStep(
              chosen: work.categoryId ?? story.categoryId,
              parts: widget.parts,
              onChosen: (String id) {
                works.update(story, (w) => w.copyWith(categoryId: id));
                _advance(story);
              },
            ),
          ],
        );
      case _Step.translation:
        return _frame(
          strings,
          actions: <Widget>[
            PrimaryButton(
              key: EditorialKeys.paste,
              label: strings.text('editorial.translate.paste'),
              onPressed: () => unawaited(_paste(story)),
            ),
            const SizedBox(height: 8),
            EditorialQuietButton(
              key: EditorialKeys.write,
              label: strings.text('editorial.translate.write'),
              onPressed: () {
                _pasteNote = null;
                _go(_Step.comparing, story.id);
              },
            ),
            laterButton,
          ],
          children: <Widget>[
            TranslationStep(story: story, work: work, note: _pasteNote),
          ],
        );
      case _Step.comparing || _Step.wording:
        final bool isTranslation = step == _Step.comparing;
        final Set<StoryQuestion> here = isTranslation
            ? const <StoryQuestion>{StoryQuestion.translation}
            : const <StoryQuestion>{
                StoryQuestion.source,
                StoryQuestion.original,
              };
        return _frame(
          strings,
          pinsActions: false,
          actions: <Widget>[
            PrimaryButton(
              key: EditorialKeys.fits,
              label: strings.text('editorial.fits'),
              onPressed: openQuestionsOf(story, work).any(here.contains)
                  ? null
                  : () => _advance(story),
            ),
          ],
          children: <Widget>[
            TextsStep(
              story: story,
              isTranslation: isTranslation,
              note: _pasteNote,
              needsSource: openQuestionsOf(
                story,
                work,
              ).contains(StoryQuestion.source),
            ),
          ],
        );
      case _Step.lastLook:
        return _frame(
          strings,
          actions: <Widget>[
            PrimaryButton(
              key: EditorialKeys.publish,
              label: strings.text('editorial.publish'),
              onPressed: openQuestionsOf(story, work).isEmpty
                  ? () => _approve(story)
                  : null,
            ),
          ],
          children: <Widget>[
            LastLookStep(
              story: story,
              work: work,
              parts: widget.parts,
              photo: _photoPart(strings, story),
              onChange: (change) => works.update(story, change),
              onCategory: () => _go(_Step.category, story.id),
              onFix: ({required bool isTranslation}) {
                _pasteNote = null;
                _go(isTranslation ? _Step.comparing : _Step.wording, story.id);
              },
            ),
          ],
        );
      case _:
        return _frame(
          strings,
          aside: laterButton,
          actions: story.canBeApproved
              ? _choice(
                  no: EditorialOutlinedButton(
                    key: EditorialKeys.giveBack,
                    label: strings.text('editorial.giveBack'),
                    onPressed: () => unawaited(_giveBack(story)),
                  ),
                  yes: _take(strings, story),
                )
              : <Widget>[
                  PrimaryButton(
                    key: EditorialKeys.giveBack,
                    label: strings.text('editorial.giveBack'),
                    onPressed: () => unawaited(_giveBack(story)),
                  ),
                ],
          children: <Widget>[
            StoryReader(
              story: story,
              parts: widget.parts,
              left: stacks.fresh.length,
              photo: _photoPart(strings, story),
            ),
          ],
        );
    }
  }

  /// Zwei Knöpfe nebeneinander, bei großer Schrift untereinander.
  List<Widget> _choice({required Widget no, required Widget yes}) =>
      hasEditorialLargeText(context)
      ? <Widget>[yes, const SizedBox(height: 14), no]
      : <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: no),
              const SizedBox(width: 12),
              Expanded(child: yes),
            ],
          ),
        ];

  Widget _take(AppStrings strings, OpenStory story) => PrimaryButton(
    key: EditorialKeys.take,
    label: strings.text('editorial.take'),
    onPressed: () {
      ref
          .read(storyWorksProvider.notifier)
          .update(story, (w) => w.copyWith(isTaken: true));
      _advance(story);
    },
  );
}

typedef _Stacks = ({List<OpenStory> fresh, List<OpenStory> taken});
