import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/editorial/application/editorial_decisions.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/translation_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_lists.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/give_back_sheet.dart';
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
  reading,
  category,
  translation,
  comparing,
  wording,
  lastLook,
}

typedef _Stop = ({_Step step, String? storyId});

const _Stop _start = (step: _Step.start, storyId: null);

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

  void _go(_Step step, [String? storyId]) => setState(
    () => _trail = <_Stop>[..._trail, (step: step, storyId: storyId)],
  );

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
      (step: _Step.reading, storyId: story.id),
      if (work.isTaken) (step: _stepFor(story, work), storyId: story.id),
    ];
    _pasteNote = null;
    _reset(stops);
  }

  String? get _account => ref.read(editorialAccountProvider);

  _Step _stepFor(OpenStory story, StoryWork work) {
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

  /// Nach einer beantworteten Frage: die nächste, an Stelle der jetzigen.
  void _advance(OpenStory story) {
    final StoryWork work = ref.read(storyWorksProvider.notifier).of(story);
    setState(() {
      _pasteNote = null;
      _trail = <_Stop>[
        ..._trail.takeWhile((_Stop s) => s.step != _Step.reading),
        (step: _Step.reading, storyId: story.id),
        (step: _stepFor(story, work), storyId: story.id),
      ];
    });
  }

  _Stacks _stacks(OpenStories? open) {
    final List<StoryDecision> decisions = ref.read(editorialDecisionsProvider);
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
    final String? note = await showGiveBackSheet(context, story);
    // Das Konto kann gewechselt haben, während das Blatt offen war.
    if (note == null || !mounted || _account != account || account == null) {
      return;
    }
    _decisions.giveBack(story, note, pause: pause);
    _next();
  }

  void _approve(OpenStory story) {
    final StoryWork work = ref.read(storyWorksProvider.notifier).of(story);
    if (!story.canBeApproved || openQuestionsOf(story, work).isNotEmpty) {
      return;
    }
    _decisions.approve(story, work, pause: _pause);
    _next();
  }

  void _undo(StoryDecision decision) {
    final OpenStory? story = _decisions.undo(decision.operation);
    if (story == null) {
      return;
    }
    if (decision.isApproval) {
      _open(story);
    } else {
      _reset(<_Stop>[(step: _Step.reading, storyId: story.id)]);
    }
  }

  Future<void> _paste(OpenStory story) async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _trail.last.storyId != story.id) {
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
    final _Stacks stacks = _stacks(open);
    final _Stop stop = _trail.last;
    switch (stop.step) {
      case _Step.start:
        return _startPage(strings, stacks);
      case _Step.all:
        return _allPage(strings, stacks);
      case _Step.decided:
        return _decidedPage(strings);
      case _:
        final OpenStory? story = <OpenStory>[
          ...stacks.fresh,
          ...stacks.taken,
        ].where((OpenStory s) => s.id == stop.storyId).firstOrNull;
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

  /// Die neueste Entscheidung, die noch etwas braucht: Zeit oder einen Blick.
  Widget? _banner(AppStrings strings) {
    final StoryDecision? decision = ref
        .read(editorialDecisionsProvider)
        .where(
          (StoryDecision d) => switch (d.state) {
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
      strings.text(
        isHeld
            ? decision.isApproval
                  ? 'editorial.held.approve'
                  : 'editorial.held.back'
            : decision.failure == EditorialFailureKind.gone
            ? 'editorial.held.gone'
            : 'editorial.held.failed',
        params: <String, String>{'title': decisionTitle(strings, decision)},
      ),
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
            onPressed: () => ref.invalidate(openStoriesProvider(_account!)),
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
        if (ref.read(editorialDecisionsProvider).isNotEmpty)
          EditorialRow(
            key: EditorialKeys.decided,
            title: strings.text('editorial.decided'),
            subtitle: strings.text('editorial.decided.sub'),
            onTap: () => _go(_Step.decided),
          ),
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

  Widget _decidedPage(AppStrings strings) {
    final List<StoryDecision> decisions = ref.read(editorialDecisionsProvider);
    // Wer die Liste sieht, braucht den Hinweis daraus nicht noch einmal.
    _seen.addAll(<String>[
      for (final StoryDecision d in decisions)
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
        for (final StoryDecision decision in decisions)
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
          actions: <Widget>[
            if (!story.canBeApproved)
              PrimaryButton(
                key: EditorialKeys.giveBack,
                label: strings.text('editorial.giveBack'),
                onPressed: () => unawaited(_giveBack(story)),
              )
            else if (hasEditorialLargeText(context)) ...<Widget>[
              _take(strings, story),
              const SizedBox(height: 14),
              _giveBackButton(strings, story),
            ] else
              Row(
                children: <Widget>[
                  Expanded(child: _giveBackButton(strings, story)),
                  const SizedBox(width: 12),
                  Expanded(child: _take(strings, story)),
                ],
              ),
          ],
          children: <Widget>[
            StoryReader(
              story: story,
              parts: widget.parts,
              left: stacks.fresh.length,
            ),
          ],
        );
    }
  }

  Widget _giveBackButton(AppStrings strings, OpenStory story) =>
      EditorialOutlinedButton(
        key: EditorialKeys.giveBack,
        label: strings.text('editorial.giveBack'),
        onPressed: () => unawaited(_giveBack(story)),
      );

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
