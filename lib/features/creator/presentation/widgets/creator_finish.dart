/// Die letzten beiden Schritte: Vorschau und abgeschickt (P107).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    required this.onSend,
    super.key,
  });

  /// Die Seite, wie sie nach der Freigabe aussieht.
  final Widget Function(StoryDraft draft) preview;

  /// Warum das Senden zuletzt nicht ging.
  final SubmissionFailureKind? failure;

  /// Zurück zum Titel.
  final VoidCallback onBack;

  /// Den Creator verlassen.
  final VoidCallback onClose;

  /// Zurück zur Karte.
  final VoidCallback onChangePlace;

  /// Abschicken.
  final VoidCallback onSend;

  /// „Abschicken“.
  static const Key sendKey = Key('creator-next');

  /// „Ort ändern“.
  static const Key placeKey = Key('creator-change-place');

  @override
  ConsumerState<CreatorPreview> createState() => _CreatorPreviewState();
}

class _CreatorPreviewState extends ConsumerState<CreatorPreview> {
  /// Ab hier liegt Text unter der Kopfzeile. Darüber steht nur das Titelbild.
  static const double _reading = 90;

  final ScrollController _scroll = ScrollController();
  bool _isReading = false;

  /// Was zuletzt zu sehen war. Nach dem Abschicken ist der Entwurf leer, und
  /// die Seite blendet noch aus.
  StoryDraft _shown = const StoryDraft();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final bool isReading = _scroll.offset > _reading;
      if (isReading != _isReading) {
        setState(() => _isReading = isReading);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
        : failure == null
        ? null
        : failure == SubmissionFailureKind.invalid
        ? 'creator.tooLong'
        : 'creator.submitFailed';
    final double top = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: colors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Stack(
              children: <Widget>[
                SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      widget.preview(draft),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        child: _afterwards(strings, colors, draft),
                      ),
                    ],
                  ),
                ),
                // Der Text läuft nicht unter Uhr und Akku durch.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: top + CreatorTopBar.height + 12,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _isReading ? 1 : 0,
                      duration: creatorMotion(context, 160),
                      // Der Schleier hat die Farbe des Blatts, der Kopf
                      // darunter will helle Zeichen.
                      child: CreatorStatusBar(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                colors.bg,
                                colors.bg,
                                colors.bg.withValues(alpha: 0),
                              ],
                              stops: const <double>[0, 0.72, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  child: CreatorTopBar(
                    backLabel: strings.text('common.back'),
                    closeLabel: strings.text('common.close'),
                    onBack: widget.onBack,
                    onClose: widget.onClose,
                  ),
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bg,
              border: Border(top: BorderSide(color: colors.border)),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                math.max(MediaQuery.paddingOf(context).bottom, 12) + 8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (trouble != null) ...<Widget>[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        strings.text(trouble),
                        style: creatorText(
                          colors,
                        ).copyWith(color: colors.redText),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Opacity(
                    opacity: problem == null && !isSending ? 1 : 0.45,
                    child: PrimaryButton(
                      key: CreatorPreview.sendKey,
                      label: strings.text(
                        isSending ? 'creator.submitting' : 'creator.look.send',
                      ),
                      onPressed: problem == null && !isSending
                          ? widget.onSend
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Was nicht auf der Fakt-Seite steht: der Ort und was die Redaktion tut.
  Widget _afterwards(AppStrings strings, FactColors colors, StoryDraft draft) {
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
                Text(
                  title.heading,
                  style: FactTypography.heading.copyWith(
                    fontSize: 16,
                    height: 1.25,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(title.detail, style: creatorText(colors, 13)),
                const SizedBox(height: 6),
                Text(
                  strings.text('creator.place.public'),
                  style: creatorText(colors, 13),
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
                  child: Text(strings.text('creator.place.change')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(strings.text('creator.look.editors'), style: creatorText(colors)),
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
    this.isEarlier = false,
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

  /// Ob eine frühere Fassung ankam und die letzte Änderung fehlt.
  final bool isEarlier;

  /// „Meine Geschichten“.
  static const Key storiesKey = Key('creator-next');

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
                      if (!isTight)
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
                              child: _Tag(strings.text('creator.sent.tag')),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: math.max(bottom, 12) + 4,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    // Ist es eng, reicht sie bis unter den Ballon.
                    maxHeight: math.max(
                      0,
                      middle.dy - bottom - (isTight ? -CreatorSent.height : 32),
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
  Widget _card(AppStrings strings, FactColors colors) => DecoratedBox(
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
                  CreatorHeadline(strings.text('creator.sent.title'), size: 22),
                  if (widget.isEarlier) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      strings.text('creator.sent.earlier'),
                      style: creatorText(
                        colors,
                        15,
                      ).copyWith(color: colors.ink),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    strings.text('creator.sent.body'),
                    style: creatorText(colors, 15),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              key: CreatorSent.storiesKey,
              label: strings.text('wallet.myStoriesLabel'),
              onPressed: widget.onShowStories,
            ),
            const SizedBox(height: 8),
            CreatorQuietButton(
              key: CreatorSent.doneKey,
              label: strings.text('creator.sent.done'),
              onPressed: widget.onClose,
            ),
          ],
        ),
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: FactTypography.heading.copyWith(
            fontSize: 14,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}
