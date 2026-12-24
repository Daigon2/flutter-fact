/// Die letzten beiden Schritte: Vorschau und abgeschickt (P107).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_name_card.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// So liest man sie später. Der obere Teil kommt aus `facts` ([preview]) und
/// zeichnet mit denselben Bausteinen wie die Fakt-Seite.
class CreatorPreview extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const CreatorPreview({
    required this.preview,
    required this.failure,
    required this.onBack,
    required this.onClose,
    required this.onChangePlace,
    required this.onShowName,
    required this.onSend,
    super.key,
  });

  /// Die Seite, wie sie nach der Freigabe aussieht, mit dem Namen darunter, wenn
  /// er dabeisteht.
  final Widget Function(StoryDraft draft, String? author) preview;

  /// Warum das Senden zuletzt nicht ging.
  final SubmissionFailureKind? failure;

  /// Zurück zum Titel.
  final VoidCallback onBack;

  /// Den Creator verlassen.
  final VoidCallback onClose;

  /// Zurück zur Karte.
  final VoidCallback onChangePlace;

  /// Der Name soll dabeistehen oder nicht.
  final ValueChanged<bool> onShowName;

  /// Abschicken, und ob der Namensschalter dabei zu sehen und an war.
  final ValueChanged<bool> onSend;

  /// „Abschicken“.
  static const Key sendKey = Key('creator-next');

  /// „Ort ändern“.
  static const Key placeKey = Key('creator-change-place');

  @override
  ConsumerState<CreatorPreview> createState() => _CreatorPreviewState();
}

class _CreatorPreviewState extends ConsumerState<CreatorPreview> {
  /// Was zuletzt zu sehen war. Nach dem Abschicken ist der Entwurf leer, und
  /// die Seite blendet noch aus.
  StoryDraft _shown = const StoryDraft();

  /// Ob der Name hier schon einmal an war. Der Schalter verschwindet nicht unter
  /// dem Finger, der ihn ausschaltet.
  bool _wasNamed = false;

  @override
  Widget build(BuildContext context) {
    final SubmissionFailureKind? failure = widget.failure;
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final StoryDraft now = ref.watch(creatorDraftProvider);
    if (!now.isEmpty) {
      _shown = now;
    }
    final StoryDraft draft = _shown;
    final bool isSending =
        ref.watch(creatorSubmitProvider) == CreatorSubmitStatus.sending;
    final StoryDraftProblem? problem = draft.problemIn(
      languageCode: ref.watch(appLanguageProvider).code,
      cityId: ref.watch(creatorCityOfDraftProvider)?.cityId,
    );
    final String? trouble = problem == StoryDraftProblem.tooLong
        ? 'creator.tooLong'
        : switch (failure) {
            null => null,
            SubmissionFailureKind.invalid => 'creator.tooLong',
            SubmissionFailureKind.tooShort => 'creator.tooShort',
            SubmissionFailureKind.limitReached => 'creator.limitReached',
            SubmissionFailureKind.superseded => 'creator.superseded',
            // Steht noch da, wenn jemand das Fenster dazu weggetippt hat.
            _ when failure.isAboutPhoto => photoFailureKey(failure),
            _ when draft.photo != null => 'creator.photo.send.offline',
            _ => 'creator.submitFailed',
          };
    _wasNamed = _wasNamed || draft.showsAuthorName;
    final bool canName = canChooseStoryName(ref, isChosen: _wasNamed);
    final bool isNamed = canName && draft.showsAuthorName;
    return CreatorReading(
      preview: widget.preview(
        draft,
        isNamed ? ref.watch(creatorUsernameProvider).value : null,
      ),
      below: _afterwards(
        strings,
        colors,
        draft,
        canName: canName,
        isSending: isSending,
      ),
      backLabel: strings.text('common.back'),
      closeLabel: strings.text('common.close'),
      onBack: widget.onBack,
      onClose: widget.onClose,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (trouble != null) ...<Widget>[
            // Bei großer Schrift auf einem kleinen Handy schöbe der Satz sonst
            // „Abschicken“ aus dem Bild.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.3,
              ),
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: KeepWordsWhole(
                    child: Text(
                      strings.text(trouble),
                      style: creatorText(
                        colors,
                      ).copyWith(color: colors.redText),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          PrimaryButton(
            key: CreatorPreview.sendKey,
            label: strings.text(
              isSending ? 'creator.submitting' : 'creator.look.send',
            ),
            onPressed: problem == null && !isSending
                ? () => widget.onSend(isNamed)
                : null,
          ),
          if (failure != null && draft.photo != null && !isSending)
            CreatorQuietButton(
              key: CreatorPhotoKeys.later,
              label: strings.text('creator.photo.sendLater'),
              onPressed: widget.onClose,
            ),
        ],
      ),
    );
  }

  /// Was nicht auf der Fakt-Seite steht: der Ort, der Name, und was die Redaktion
  /// tut.
  Widget _afterwards(
    AppStrings strings,
    FactColors colors,
    StoryDraft draft, {
    required bool canName,
    required bool isSending,
  }) {
    final StoryPlace? place = draft.place;
    if (place == null) {
      return const SizedBox.shrink();
    }
    final CreatorPlaceTitle title = creatorPlaceTitle(
      strings,
      latitude: place.latitude,
      longitude: place.longitude,
      name: place.name,
      city: ref.watch(creatorCityOfDraftProvider)?.name,
    );
    final int coins = ref.watch(storyTermsProvider).approvalCoins;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            border: Border.all(color: colors.border2),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                KeepWordsWhole(
                  child: Text(
                    title.heading,
                    style: FactTypography.heading.copyWith(
                      fontSize: 16,
                      height: 1.25,
                      color: colors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                KeepWordsWhole(
                  child: Text(title.detail, style: creatorText(colors, 13)),
                ),
                const SizedBox(height: 6),
                KeepWordsWhole(
                  child: Text(
                    strings.text('creator.place.public'),
                    style: creatorText(colors, 13),
                  ),
                ),
                TextButton(
                  key: CreatorPreview.placeKey,
                  onPressed: widget.onChangePlace,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.redText,
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                    textStyle: FactTypography.emphasis.copyWith(fontSize: 14),
                  ),
                  child: KeepWordsWhole(
                    child: Text(strings.text('creator.place.change')),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (ref.watch(creatorPhotosAreOnProvider)) ...<Widget>[
          const SizedBox(height: 12),
          CreatorPhotoCard(isEnabled: !isSending),
        ],
        if (canName) ...<Widget>[
          const SizedBox(height: 12),
          StoryNameCard(
            isShown: draft.showsAuthorName,
            onChanged: isSending ? null : widget.onShowName,
            detail: strings.text('creator.byline.before'),
            warnsOfBlock: draft.showsAuthorName,
          ),
        ],
        const SizedBox(height: 16),
        KeepWordsWhole(
          child: Text(
            strings.text('creator.look.editors'),
            style: creatorText(colors),
          ),
        ),
        // Beim Schreiben war dafür kein Platz (P121, E-661).
        if (hasCreatorLargeText(context)) ...<Widget>[
          const SizedBox(height: 12),
          KeepWordsWhole(
            child: Text(
              strings.text('creator.write.care'),
              style: creatorText(colors),
            ),
          ),
        ],
        if (coins > 0) ...<Widget>[
          const SizedBox(height: 12),
          StoryCoins(coins),
        ],
      ],
    );
  }
}

/// Abgeschickt: der Ballon steigt über seiner Stelle auf und wird blass, weil
/// ihn noch niemand sonst sieht.
class CreatorSent extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const CreatorSent({
    required this.category,
    required this.attribution,
    required this.onShowStories,
    required this.onClose,
    this.status = CreatorSubmitStatus.done,
    super.key,
  });

  /// Die Kategorie der Geschichte.
  final FactCategory? category;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Zu „Meine Geschichten“.
  final VoidCallback onShowStories;

  /// Fertig.
  final VoidCallback onClose;

  /// Was angekommen ist. Eine frühere Fassung ist dann schon erschienen.
  final CreatorSubmitStatus status;

  /// „Meine Geschichten“.
  static const Key storiesKey = Key('creator-next');

  /// „Meinen Text kopieren“.
  static const Key copyKey = Key('creator-sent-copy');

  /// „Fertig“.
  static const Key doneKey = Key('creator-done');

  /// So weit steigt er.
  static const double height = 84;

  /// So lange dauert es. Man sieht es selten, darum darf es dauern.
  static const Duration duration = Duration(milliseconds: 900);

  @override
  ConsumerState<CreatorSent> createState() => _CreatorSentState();
}

class _CreatorSentState extends ConsumerState<CreatorSent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _up = AnimationController(
    vsync: this,
    duration: CreatorSent.duration,
  );
  bool _isStill = false;

  /// Der geänderte Text, festgehalten beim Öffnen: wechselt das Konto, ist der
  /// Entwurf ein anderer.
  late final String _text;
  bool _isCopied = false;

  @override
  void initState() {
    super.initState();
    final StoryDraft draft = ref.read(creatorDraftProvider);
    _text = <String>[
      draft.title,
      draft.body,
      draft.source,
    ].map((String part) => part.trim()).where((p) => p.isNotEmpty).join('\n\n');
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _text));
    } on PlatformException {
      // Dann bleibt der Knopf, wie er ist.
      return;
    }
    if (mounted) {
      setState(() => _isCopied = true);
    }
  }

  void _leave(VoidCallback go) {
    unawaited(ref.read(creatorSubmitProvider.notifier).leaveEarlier());
    go();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    if (_isStill) {
      _up.value = 1;
    } else if (_up.isDismissed) {
      unawaited(_up.forward());
    }
  }

  @override
  void dispose() {
    _up.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final bool isTight = isCreatorTight(context);
    return CreatorStatusBar(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final Offset middle = box.biggest.center(Offset.zero);
          final double side = 12 + sideRoom(box.maxWidth - 24);
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              AnimatedBuilder(
                animation: _up,
                builder: (BuildContext context, _) {
                  final double t = Curves.easeInOutCubic.transform(_up.value);
                  final CreatorBalloon balloon = CreatorBalloon(
                    headSize: 68,
                    category: widget.category,
                    rise: CreatorSent.height * t,
                    paleness: t,
                  );
                  return Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Positioned(
                        left: middle.dx - balloon.size.width / 2,
                        top: middle.dy - balloon.groundY,
                        child: ExcludeSemantics(
                          child: CustomPaint(
                            painter: CreatorGroundRing(
                              Offset(balloon.size.width / 2, balloon.groundY),
                            ),
                            child: balloon,
                          ),
                        ),
                      ),
                      // Dasselbe steht im Text darunter.
                      if (!isTight && !widget.status.isEarlier)
                        Positioned(
                          left: 24,
                          right: 24,
                          top:
                              middle.dy -
                              balloon.groundY +
                              balloon.headY +
                              46 -
                              CreatorSent.height * t,
                          child: Opacity(
                            opacity: ((t - 0.6) / 0.4).clamp(0, 1),
                            child: Center(
                              child: CreatorTag(
                                strings.text('creator.sent.tag'),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              Positioned(
                left: side,
                right: side,
                bottom: math.max(bottom, 12) + 4,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    // Ist es eng oder der Text lang, reicht sie bis unter den
                    // Ballon.
                    maxHeight: math.max(
                      0,
                      middle.dy -
                          bottom -
                          (isTight || widget.status.isEarlier
                              ? -CreatorSent.height
                              : 32),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: widget.attribution,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(child: _card(strings, colors)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Sie scrollt als Ganzes: bei doppelter Schrift bliebe neben zwei festen
  /// Knöpfen vom Text eine halbe Zeile.
  Widget _card(AppStrings strings, FactColors colors) {
    final bool hasText = widget.status.isEarlier && _text.isNotEmpty;
    return DecoratedBox(
      decoration: creatorCard(colors),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                liveRegion: true,
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    CreatorHeadline(
                      strings.text(
                        widget.status.isEarlier
                            ? 'creator.sent.earlierTitle'
                            : 'creator.sent.title',
                      ),
                      size: 22,
                    ),
                    for (final String key
                        in switch (widget.status) {
                          CreatorSubmitStatus.doneEarlier => <String>[
                            'creator.sent.earlier',
                            'creator.sent.earlierUnnamed',
                          ],
                          CreatorSubmitStatus.doneEarlierNamed => <String>[
                            'creator.sent.earlier',
                            'creator.sent.earlierNamed',
                          ],
                          _ => <String>['creator.sent.body'],
                        }.followedBy(<String>[
                          if (hasText) 'creator.sent.earlierText',
                        ])) ...<Widget>[
                      const SizedBox(height: 6),
                      KeepWordsWhole(
                        child: Text(
                          strings.text(key),
                          style: creatorText(colors, 15),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (hasText)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: CreatorSent.copyKey,
                    onPressed: () => unawaited(_copy()),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.redText,
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
                    ),
                    icon: Icon(_isCopied ? Icons.check : Icons.copy, size: 18),
                    label: Semantics(
                      liveRegion: _isCopied,
                      child: KeepWordsWhole(
                        child: Text(
                          strings.text(
                            _isCopied
                                ? 'creator.sent.copied'
                                : 'creator.sent.copy',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(height: hasText ? 6 : 14),
              PrimaryButton(
                key: CreatorSent.storiesKey,
                label: strings.text('wallet.myStoriesLabel'),
                onPressed: () => _leave(widget.onShowStories),
              ),
              const SizedBox(height: 8),
              CreatorQuietButton(
                key: CreatorSent.doneKey,
                label: strings.text('creator.sent.done'),
                onPressed: () => _leave(widget.onClose),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sagt, dass die frühere Fassung inzwischen zurückkam, und warum ([note]).
Future<void> showStoryReturned(
  BuildContext context,
  AppStrings strings,
  String? note,
) => showDialog<void>(
  context: context,
  builder: (BuildContext context) => AlertDialog(
    scrollable: true,
    // Größer bräche „Geschichte“ bei 320 Punkten mitten im Wort.
    title: MediaQuery.withClampedTextScaling(
      maxScaleFactor: creatorHeadingMaxScale,
      child: KeepWordsWhole(
        child: Text(
          strings.text('creator.returned.title'),
          style: FactTypography.heading.copyWith(fontSize: 21),
        ),
      ),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        KeepWordsWhole(child: Text(strings.text('creator.returned.body'))),
        if (note != null) ...<Widget>[
          const SizedBox(height: 16),
          KeepWordsWhole(
            child: Text(
              strings.text('creator.story.note'),
              style: FactTypography.emphasis,
            ),
          ),
          const SizedBox(height: 4),
          CreatorNote(child: Text(note)),
        ],
      ],
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => context.pop(),
        child: KeepWordsWhole(child: Text(strings.text('common.close'))),
      ),
    ],
  ),
);
