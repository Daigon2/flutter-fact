import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_photo_remove.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_remove.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_state.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Meine Geschichten“ im Reisebuch (P66, P107), `screen-wallet.jsx:1134-1166`.
///
/// Wie in der Quelle nur zu sehen, wenn es etwas gibt. Ein Tipp öffnet die
/// Geschichte, eine zurückgegebene lässt sich überarbeiten; beides erst mit dem
/// Server aus P108 ([MySubmission.isReadable]). Gibt es von ihr schon eine neue
/// Fassung, führt der Knopf dorthin (P110). Eine nie abgeschickte lässt sich
/// weiterschreiben oder löschen. Anders als in der Quelle kommt die Liste vom Server (`list_my_submissions`) statt aus dem
/// Gerätespeicher, und der Zustand ist der echte: die Quelle zeigte „In
/// Prüfung“, bis ein lokales Feld umsprang, das nie jemand umstellte (E-175).
/// Geht der Reiter auf, lädt die Liste nach ([MyStoriesRefresh], E-333); bis
/// dahin bleibt die alte stehen.
/// Kommt jemand vom Abschicken ([creatorStoriesRequestProvider]), rückt der
/// Abschnitt ins Bild, sobald die Liste da ist.
/// Hier steht nichts von Münzen: was eine Freigabe bringt, sagt die Vorschau vor
/// dem Abschicken (P111).
class MyStoriesSection extends ConsumerStatefulWidget {
  /// Erzeugt den Abschnitt.
  const MyStoriesSection({
    required this.onOpen,
    required this.onRevise,
    required this.onContinue,
    this.newsOf,
    super.key,
  });

  /// Öffnet eine zum Lesen.
  final ValueChanged<String> onOpen;

  /// Öffnet eine zurückgegebene zum Überarbeiten.
  final ValueChanged<String> onRevise;

  /// Öffnet eine nie abgeschickte zum Weiterschreiben.
  final ValueChanged<String> onContinue;

  /// Was es zu einer Neues gibt, als fertiger Satz, `null` ohne (P129d).
  final String? Function(String id)? newsOf;

  /// Eine Zeile.
  static Key rowKey(String id) => Key('my-story-$id');

  /// „Überarbeiten“ in einer Zeile.
  static Key reviseKey(String id) => Key('my-story-revise-$id');

  /// „Neuere Fassung ansehen“ in einer Zeile.
  static Key newerKey(String id) => Key('my-story-newer-$id');

  /// „Weiterschreiben“ in einer Zeile.
  static Key continueKey(String id) => Key('my-story-continue-$id');

  /// „Löschen“ in einer Zeile.
  static Key removeKey(String id) => Key('my-story-remove-$id');

  /// „Foto entfernen“ in einer Zeile.
  static Key removePhotoKey(String id) => Key('my-story-remove-photo-$id');

  @override
  ConsumerState<MyStoriesSection> createState() => _MyStoriesSectionState();
}

class _MyStoriesSectionState extends ConsumerState<MyStoriesSection> {
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(18));

  late final AppLifecycleListener _lifecycle;
  bool _isVisible = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Im verborgenen Reiter und unter einer anderen Seite ist er aus.
    final bool isVisible = TickerMode.valuesOf(context).enabled;
    if (isVisible && !_isVisible) {
      // Erst nach dem Bild, im Aufbau darf niemand neu laden.
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
    _isVisible = isVisible;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted && _isVisible) {
      ref.read(myStoriesRefreshProvider).onOpen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<MySubmission>?> mine = ref.watch(
      mySubmissionsProvider,
    );
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<MySubmission>? stories = ref.watch(myStoriesProvider);
    if (ref.watch(creatorStoriesRequestProvider) && !mine.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !ref.read(creatorStoriesRequestProvider)) {
          return;
        }
        ref.read(creatorStoriesRequestProvider.notifier).done();
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: 0.1,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: creatorCurve,
          ),
        );
      });
    }
    if (mine.hasError && stories == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
        child: KeepWordsWhole(
          child: Text(
            ref.watch(failedTextProvider('wallet.myStoriesFailed')),
            style: FactTypography.bodyText.copyWith(
              fontSize: 13,
              color: colors.ink2,
            ),
          ),
        ),
      );
    }
    if (stories == null || stories.isEmpty) {
      return const SizedBox.shrink();
    }
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final Widget label = KeepWordsWhole(
      child: Text(
        strings.text('wallet.myStoriesLabel').toUpperCase(),
        style: FactTypography.mono.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 11,
          letterSpacing: 1.5,
          color: colors.ink2,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Row(
              children: <Widget>[
                // Bei großer Schrift braucht das Wort den Platz der Linie.
                if (isLarge)
                  Expanded(child: label)
                else ...<Widget>[
                  label,
                  const SizedBox(width: 8),
                  Expanded(child: Container(height: 1, color: colors.border)),
                ],
                const SizedBox(width: 8),
                KeepWordsWhole(
                  child: Text(
                    '${stories.length}',
                    style: FactTypography.heading.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      color: colors.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < stories.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            _row(strings, colors, stories[i]),
          ],
        ],
      ),
    );
  }

  /// Was sich mit [story] tun lässt.
  List<Widget> _actions(
    AppStrings strings,
    FactColors colors,
    MySubmission story,
  ) {
    Widget action(
      Key key,
      String text,
      VoidCallback onPressed, {
      bool isQuiet = false,
    }) => TextButton(
      key: key,
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: isQuiet ? colors.ink : colors.redText,
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
      ),
      child: KeepWordsWhole(child: Text(strings.text(text))),
    );

    final StorySuccessor? newer = story.revisedBy;
    final SubmissionPhoto? photo = _photoOf(story);
    return <Widget>[
      if (story.canRevise)
        action(
          MyStoriesSection.reviseKey(story.id),
          'creator.story.revise',
          () => widget.onRevise(story.id),
        )
      else if (newer != null)
        action(
          MyStoriesSection.newerKey(story.id),
          'creator.story.newer',
          () => widget.onOpen(newer.id),
        ),
      if (story.isUnsent) ...<Widget>[
        action(
          MyStoriesSection.continueKey(story.id),
          'creator.entry.keep',
          () => widget.onContinue(story.id),
        ),
        action(
          MyStoriesSection.removeKey(story.id),
          'creator.story.remove',
          () => unawaited(removeStory(context, ref, story.id)),
          isQuiet: true,
        ),
      ],
      if (photo != null && photo.state.canWithdraw)
        RemoveStoryPhotoButton(
          photo,
          key: MyStoriesSection.removePhotoKey(story.id),
        ),
    ];
  }

  /// Das Foto dazu. Ein Entwurf ist noch nirgends, sein Foto auch nicht.
  SubmissionPhoto? _photoOf(MySubmission story) =>
      story.state == SubmissionState.draft
      ? null
      : ref.watch(myStoryPhotosProvider)[story.id];

  Widget _row(AppStrings strings, FactColors colors, MySubmission story) {
    final String? note = story.reviewNote ?? story.takenDown?.reason;
    final List<Widget> actions = _actions(strings, colors, story);
    final Widget head = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: <Widget>[
          ExcludeSemantics(
            // Ein Stück Schnur genügt; die ganze machte jede Zeile doppelt so
            // hoch wie ihren Text.
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 0.66,
                child: CreatorBalloon(
                  headSize: 30,
                  category: switch (story.categoryId) {
                    final String id => FactCategory.ofId(id),
                    null => null,
                  },
                  isGlowing: false,
                  hasGround: false,
                  // Wie auf der Karte: blass, solange nur du sie siehst.
                  paleness: story.isPublished ? 0 : 1,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  story.title ?? strings.text('wallet.myStoryUntitled'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    height: 1.2,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                StoryStateLine(
                  story.state,
                  isTakenDown: story.takenDown != null,
                ),
                if (_photoOf(story)
                    case final SubmissionPhoto photo) ...<Widget>[
                  const SizedBox(height: 2),
                  StoryPhotoLine(photo),
                ],
                if (widget.newsOf?.call(story.id)
                    case final String news) ...<Widget>[
                  const SizedBox(height: 4),
                  KeepWordsWhole(
                    child: Text(
                      news,
                      style: FactTypography.heading.copyWith(
                        fontSize: 14,
                        height: 1.25,
                        color: colors.redText,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (story.isReadable)
            Icon(Icons.chevron_right, size: 22, color: colors.ink2),
        ],
      ),
    );
    return Material(
      key: MyStoriesSection.rowKey(story.id),
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: _radius,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (story.isReadable)
            Semantics(
              container: true,
              button: true,
              child: InkWell(onTap: () => widget.onOpen(story.id), child: head),
            )
          else
            head,
          if (note != null)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, actions.isEmpty ? 14 : 0),
              child: CreatorNote(
                child: Text(
                  note,
                  style: creatorText(colors).copyWith(color: colors.ink),
                ),
              ),
            ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              // Bricht bei großer Schrift um.
              child: Wrap(spacing: 24, children: actions),
            ),
        ],
      ),
    );
  }
}
