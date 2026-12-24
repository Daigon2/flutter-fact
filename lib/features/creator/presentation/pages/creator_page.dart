import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo_crop.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine eigene Geschichte: Wo? Was ist hier passiert? Titel, Vorschau,
/// abgeschickt (P66, P99, neu in P107).
///
/// Ein Ballon trägt sie vom Ort bis zum Abschicken. Alles liegt auf **einer**
/// Seite über **einer** Karte, damit zwischen den Schritten nichts neu lädt. Was
/// jemand eingibt, steht sofort im Entwurf; Zurück führt einen Schritt zurück
/// und verliert nichts.
///
/// Womit sie beginnt, sagt [creatorEntryProvider]: mit dem Entwurf, mit einer
/// Stelle von der Hauptkarte, mit einer zurückgegebenen oder mit einer nie
/// abgeschickten Geschichte.
///
/// Ohne Konto zeigt die Seite den Weg zur Anmeldung; einreichen kann nur ein
/// Konto (`private.command_begin` verlangt es).
///
/// Karte, Nachweis und Vorschau kommen aus `app_routes.dart`, weil `creator`
/// weder `map/presentation` noch `discovery` oder `facts/presentation` kennen
/// darf (Regeln 8 und 18).
class CreatorPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const CreatorPage({
    required this.map,
    required this.attribution,
    required this.preview,
    required this.onClose,
    required this.onSignIn,
    required this.onShowStories,
    super.key,
  });

  /// Baut die Karte unter dem Ballon.
  final Widget Function(MapSpotPicker picker) map;

  /// Der Kartennachweis, solange die Karte zu sehen ist.
  final Widget attribution;

  /// Die Geschichte, wie die Fakt-Seite sie zeigt, mit dem Namen darunter, wenn
  /// er dabeisteht.
  final Widget Function(StoryDraft draft, String? author) preview;

  /// Schließen.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Nach dem Einreichen zu „Meine Geschichten“.
  final VoidCallback onShowStories;

  /// „Weiterschreiben“ am angefangenen Entwurf.
  static const Key keepKey = Key('creator-entry-keep');

  /// „Verwerfen und …“.
  static const Key replaceKey = Key('creator-entry-replace');

  /// Noch einmal laden.
  static const Key retryKey = Key('creator-entry-retry');

  /// „Meine Geschichten“, wenn es schon eine neuere Fassung gibt.
  static const Key storiesKey = Key('creator-entry-stories');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(creatorAccountProvider);
    return account == null
        ? _Guest(onClose: onClose, onSignIn: onSignIn)
        : _Entrance(
            key: ValueKey<String>(account),
            account: account,
            page: this,
          );
  }
}

/// Setzt den Entwurf auf, bevor [_Flow] ihn liest, und fragt vorher, wenn dafür
/// etwas Angefangenes weichen müsste.
class _Entrance extends ConsumerStatefulWidget {
  const _Entrance({required this.account, required this.page, super.key});

  final String account;
  final CreatorPage page;

  @override
  ConsumerState<_Entrance> createState() => _EntranceState();
}

enum _Arrival { arriving, asking, failed, superseded, open }

class _EntranceState extends ConsumerState<_Entrance> {
  late final CreatorEntry? _entry = ref.read(creatorEntryProvider);
  late _Arrival _now = _entry == null ? _Arrival.open : _Arrival.arriving;

  @override
  void initState() {
    super.initState();
    if (_entry != null) {
      // Beim Aufbau darf kein Provider geschrieben werden.
      WidgetsBinding.instance.addPostFrameCallback((_) => _arrive());
    }
  }

  void _arrive() {
    if (!mounted) {
      return;
    }
    // Verbraucht: das nächste Konto auf dieser Seite beginnt ohne sie.
    ref.read(creatorEntryProvider.notifier).clear();
    final StoryDraft draft = ref.read(creatorDraftProvider);
    final bool isUnderWay = switch (_entry) {
      CreatorRevisionEntry(:final String submissionId) =>
        draft.revision?.id == submissionId,
      CreatorContinueEntry(:final String submissionId) =>
        draft.attempt?.submissionId == submissionId,
      _ => false,
    };
    if (isUnderWay ||
        ref.read(creatorSubmitProvider) == CreatorSubmitStatus.sending) {
      setState(() => _now = _Arrival.open);
    } else if (draft.hasStory) {
      setState(() => _now = _Arrival.asking);
    } else {
      unawaited(_begin());
    }
  }

  Future<void> _begin() async {
    final StoryDraft draft;
    switch (_entry!) {
      case CreatorSpotEntry(:final StoryPlace place, :final bool isExact):
        draft = StoryDraft(
          place: place,
          step: isExact ? StoryStep.write : StoryStep.place,
        );
      case CreatorRevisionEntry(:final String submissionId):
        setState(() => _now = _Arrival.arriving);
        final MyStory? story = await _load(submissionId);
        if (!mounted) {
          return;
        }
        // Nur eine zurückgegebene lässt sich überarbeiten (40001).
        if (story == null || story.state != SubmissionState.rejected) {
          setState(() => _now = _Arrival.failed);
          return;
        }
        // Die Liste kann älter sein als die neue Fassung.
        final String? newer = story.revisedBy?.id;
        if (newer != null &&
            !ref.read(creatorDiscardsProvider).contains(newer)) {
          refreshMyStories(ref.invalidate);
          setState(() => _now = _Arrival.superseded);
          return;
        }
        draft = StoryDraft.revising(story);
      case CreatorContinueEntry(:final String submissionId):
        setState(() => _now = _Arrival.arriving);
        final MyStory? story = await _load(submissionId);
        // Der Hinweis der Redaktion steht an der alten Fassung. Ohne ihn geht
        // es auch.
        final String? old = story?.revisesId;
        final String? note = old == null
            ? null
            : (await _load(old))?.reviewNote;
        if (!mounted) {
          return;
        }
        if (story == null || story.saved == null) {
          setState(() => _now = _Arrival.failed);
          return;
        }
        draft = StoryDraft.continuing(
          story,
          note: note,
          newId: ref.read(creatorOperationIdProvider),
          // Vielleicht hängt dort ein Foto von einem anderen Handy.
          mayHavePhoto: ref.read(creatorPhotosAreOnProvider),
        );
    }
    // Ein Foto, das noch beim Zuschneiden ist, gehörte zur alten.
    ref.read(creatorPhotoDeskProvider.notifier).cancel();
    unawaited(ref.read(creatorDraftProvider.notifier).replace(draft));
    setState(() => _now = _Arrival.open);
  }

  Future<MyStory?> _load(String id) async {
    try {
      return await ref
          .read(submissionRepositoryProvider)
          .story(widget.account, id);
    } on SubmissionFailure {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_now == _Arrival.open) {
      return _Flow(page: widget.page);
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    final String title = draft.title.trim();
    return CreatorStop(
      balloon: CreatorBalloon(headSize: isCreatorTight(context) ? 48 : 84),
      backLabel: strings.text('common.back'),
      onBack: widget.page.onClose,
      title: switch (_now) {
        _Arrival.asking => strings.text('creator.entry.title'),
        _Arrival.failed => strings.text('creator.story.failedTitle'),
        _Arrival.superseded => strings.text('creator.story.newerTitle'),
        _ => null,
      },
      body: switch (_now) {
        _Arrival.asking =>
          title.isEmpty
              ? strings.text('creator.entry.untitled')
              : strings.text(
                  'creator.entry.body',
                  params: <String, String>{'title': title},
                ),
        _Arrival.failed => strings.text('creator.story.failed'),
        _Arrival.superseded => strings.text('creator.story.newerBody'),
        _ => null,
      },
      actions: switch (_now) {
        _Arrival.asking => <Widget>[
          PrimaryButton(
            key: CreatorPage.keepKey,
            label: strings.text('creator.entry.keep'),
            onPressed: () => setState(() => _now = _Arrival.open),
          ),
          const SizedBox(height: 10),
          CreatorQuietButton(
            key: CreatorPage.replaceKey,
            label: strings.text(switch (_entry) {
              CreatorRevisionEntry() => 'creator.entry.revise',
              CreatorContinueEntry() => 'creator.entry.continue',
              _ => 'creator.entry.replace',
            }),
            onPressed: () => unawaited(_begin()),
          ),
        ],
        _Arrival.failed => <Widget>[
          PrimaryButton(
            key: CreatorPage.retryKey,
            label: strings.text('creator.locationRetry'),
            onPressed: () => unawaited(_begin()),
          ),
        ],
        _Arrival.superseded => <Widget>[
          PrimaryButton(
            key: CreatorPage.storiesKey,
            label: strings.text('wallet.myStoriesLabel'),
            onPressed: () {
              ref.read(creatorStoriesRequestProvider.notifier).request();
              widget.page.onShowStories();
            },
          ),
        ],
        _ => const <Widget>[],
      },
    );
  }
}

class _Flow extends ConsumerStatefulWidget {
  const _Flow({required this.page});

  final CreatorPage page;

  @override
  ConsumerState<_Flow> createState() => _FlowState();
}

class _FlowState extends ConsumerState<_Flow> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _source;
  late final MapSpotPicker _picker;
  SubmissionFailureKind? _failure;

  /// Der Ort, solange er aus der Vorschau heraus geändert wird. Zurück stellt
  /// ihn wieder her, erst der Knopf nimmt den neuen.
  StoryPlace? _placeBefore;

  /// Die Kategorie der abgeschickten Geschichte und was davon ankam; der
  /// Entwurf ist dann schon weg.
  ({FactCategory? category, CreatorSubmitStatus status})? _sent;

  @override
  void initState() {
    super.initState();
    final StoryDraft draft = ref.read(creatorDraftProvider);
    _title = TextEditingController(text: draft.title);
    _body = TextEditingController(text: draft.body);
    _source = TextEditingController(text: draft.source);
    final StoryPlace? place = draft.place;
    _picker = MapSpotPicker(
      place == null
          ? ref.read(creatorMapStartProvider)
          : creatorCloseUp(place.latitude, place.longitude),
    );
    // Auch ein Senden, das vor dem Öffnen der Seite begann, endet hier.
    ref.listenManual(creatorSubmitProvider, (
      CreatorSubmitStatus? before,
      CreatorSubmitStatus now,
    ) {
      if (now.isDone) {
        unawaited(HapticFeedback.mediumImpact());
        setState(() => _sent = (category: _category, status: now));
      }
    });
    // Mit einem anderen Foto, oder ohne, gilt der alte Fehler nicht mehr.
    ref.listenManual(
      creatorDraftProvider.select((StoryDraft draft) => draft.photo?.file),
      (_, _) => setState(() => _failure = null),
    );
    // Auch eines, das schon vor dem Öffnen der Seite scheiterte.
    ref.listenManual(
      creatorPhotoDeskProvider.select((PhotoDesk desk) => desk.trouble),
      (_, PhotoTrouble? trouble) {
        if (trouble != null) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => unawaited(_tellTrouble(trouble)),
          );
        }
      },
      fireImmediately: true,
    );
    // Ab hier geladen, damit Schalter und Münzen in der Vorschau schon dastehen.
    ref.listenManual(storyTermsProvider, (_, _) {});
    _category = _categoryOf(draft);
    _settled = _picker.settled.listen((_) => unawaited(_nameSpot()));
  }

  late final StreamSubscription<MapCameraView> _settled;

  Future<void> _tellTrouble(PhotoTrouble trouble) async {
    if (!mounted) {
      return;
    }
    ref.read(creatorPhotoDeskProvider.notifier).acknowledge();
    await showPhotoTrouble(context, ref, trouble);
  }

  /// Eine Stelle von der Hauptkarte bringt keinen Namen mit. Sobald diese Karte
  /// steht, weiß sie ihn. Beim Schritt „Wo?“ fragt `CreatorWhere` selbst.
  Future<void> _nameSpot() async {
    final StoryPlace? place = ref.read(creatorDraftProvider).place;
    final MapPosition center = _picker.view.center;
    if (place == null ||
        place.name != null ||
        !_canName ||
        center.distanceInMetersTo(
              MapPosition(latitude: place.latitude, longitude: place.longitude),
            ) >
            1) {
      return;
    }
    final MapSpotName? spot = await _picker.nameHere(
      ref.read(appLanguageProvider).code,
    );
    if (!mounted || spot == null) {
      return;
    }
    if (_canName && ref.read(creatorDraftProvider).place == place) {
      _edit(
        (StoryDraft draft) => draft.copyWith(
          place: StoryPlace(
            latitude: place.latitude,
            longitude: place.longitude,
            name: creatorSpotName(spot, ref.read(appStringsProvider)),
          ),
        ),
      );
    }
  }

  bool get _canName =>
      _sent == null &&
      !_isSending &&
      ref.read(creatorDraftProvider).step != StoryStep.place;

  /// Zuletzt gewählt. Beim Erfolg ist der Entwurf schon leer.
  FactCategory? _category;

  static FactCategory? _categoryOf(StoryDraft draft) =>
      switch (draft.categoryId) {
        final String id => FactCategory.ofId(id),
        null => null,
      };

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _source.dispose();
    unawaited(_settled.cancel());
    _picker.dispose();
    super.dispose();
  }

  void _edit(StoryDraft Function(StoryDraft draft) change) {
    unawaited(ref.read(creatorDraftProvider.notifier).edit(change));
    setState(() {
      _failure = null;
      _category = _categoryOf(ref.read(creatorDraftProvider));
    });
  }

  void _go(StoryStep step) {
    if (step == StoryStep.preview) {
      retryStoryTerms(ref.read, ref.invalidate);
    }
    _edit((StoryDraft draft) => draft.copyWith(step: step));
  }

  bool get _isSending =>
      ref.read(creatorSubmitProvider) == CreatorSubmitStatus.sending;

  void _back(StoryStep step) {
    if (_isSending) {
      // Ändern geht jetzt nicht, hinaus schon: gesendet wird trotzdem weiter,
      // und bis zur Antwort bleibt der Entwurf liegen.
      widget.page.onClose();
      return;
    }
    _go(StoryStep.values[step.index - 1]);
  }

  void _changePlace() {
    if (_isSending) {
      return;
    }
    _placeBefore = ref.read(creatorDraftProvider).place;
    _go(StoryStep.place);
  }

  void _keepOldPlace(StoryPlace before) {
    _placeBefore = null;
    _edit(
      (StoryDraft draft) =>
          draft.copyWith(step: StoryStep.preview, place: before),
    );
    // Über dieser Stelle steigt nach dem Abschicken der Ballon auf.
    reportDetached(
      _picker.show(
        creatorCloseUp(before.latitude, before.longitude),
        animated: false,
      ),
      origin: 'creator.page.keep_place',
    );
  }

  void _takePlace() {
    final StoryStep next = _placeBefore == null
        ? StoryStep.write
        : StoryStep.preview;
    _placeBefore = null;
    _go(next);
  }

  void _showStories() {
    ref.read(creatorStoriesRequestProvider.notifier).request();
    widget.page.onShowStories();
  }

  Future<void> _send({required bool showsName}) async {
    setState(() => _failure = null);
    final SubmissionFailureKind? failure = await ref
        .read(creatorSubmitProvider.notifier)
        .submit(
          languageCode: ref.read(appLanguageProvider).code,
          showsName: showsName,
        );
    if (!mounted) {
      return;
    }
    if (failure == SubmissionFailureKind.returned) {
      // Der Entwurf steht jetzt beim Text, mit dem Hinweis daneben. Erst soll
      // er stehen: sonst öffnet sich das Feld über dem Fenster.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) {
        return;
      }
      await showStoryReturned(
        context,
        ref.read(appStringsProvider),
        ref.read(creatorDraftProvider).revision?.note,
      );
      return;
    }
    setState(() => _failure = failure);
    if (failure != null && failure.isAboutPhoto) {
      await showPhotoFailure(
        context,
        ref,
        failure,
        onSendWithout: () => unawaited(_sendWithoutPhoto(showsName: showsName)),
        onLater: widget.page.onClose,
      );
    }
  }

  Future<void> _sendWithoutPhoto({required bool showsName}) async {
    await dropPhoto(ref);
    if (mounted) {
      await _send(showsName: showsName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StoryStep step = ref.watch(
      creatorDraftProvider.select((StoryDraft draft) => draft.step),
    );
    final ({FactCategory? category, CreatorSubmitStatus status})? sent = _sent;
    final OpenPhoto? photo = ref.watch(
      creatorPhotoDeskProvider.select((PhotoDesk desk) => desk.open),
    );
    return PopScope(
      // Beim Ort entscheidet `CreatorWhere`, dort kann noch die Suche offen sein.
      canPop: sent != null || (step == StoryStep.place && photo == null),
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop && photo != null) {
          ref.read(creatorPhotoDeskProvider.notifier).cancel();
        } else if (!didPop && step != StoryStep.place) {
          _back(step);
        }
      },
      child: CreatorStatusBar(
        child: Scaffold(
          backgroundColor: context.factColors.bg,
          // Die Karte darf mit der Tastatur nicht schrumpfen; jeder Schritt
          // rechnet die Tastatur selbst ein.
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: <Widget>[
              Positioned.fill(child: _map(step, isSent: sent != null)),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: creatorMotion(context, 220),
                  switchInCurve: creatorCurve,
                  child: KeyedSubtree(
                    key: ValueKey<Object>(
                      sent != null
                          ? 'sent'
                          : photo == null
                          ? step
                          : 'photo',
                    ),
                    child: sent == null
                        ? photo == null
                              // Beim Ort bleibt die Karte rundherum frei.
                              ? step == StoryStep.place
                                    ? _step(step)
                                    : _step(step).inColumn()
                              : CreatorPhotoCrop(photo: photo)
                        : CreatorSent(
                            category: sent.category,
                            status: sent.status,
                            attribution: widget.page.attribution,
                            onShowStories: _showStories,
                            onClose: widget.page.onClose,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Beim Schreiben rückt der Ort unter den Ballon am oberen Rand.
  Widget _map(StoryStep step, {required bool isSent}) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final bool isWriting = !isSent && step == StoryStep.write;
      final double shift = isWriting
          ? MediaQuery.paddingOf(context).top +
                CreatorWrite.groundBelowSafeArea -
                box.maxHeight / 2
          : 0;
      return IgnorePointer(
        ignoring: isSent || step != StoryStep.place,
        child: ExcludeSemantics(
          child: ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: shift),
              duration: creatorMotion(context, 320),
              curve: creatorCurve,
              builder: (_, double y, Widget? child) =>
                  Transform.translate(offset: Offset(0, y), child: child),
              child: widget.page.map(_picker),
            ),
          ),
        ),
      );
    },
  );

  Widget _step(StoryStep step) => switch (step) {
    StoryStep.place => CreatorWhere(
      picker: _picker,
      attribution: widget.page.attribution,
      onBack: switch (_placeBefore) {
        null => widget.page.onClose,
        final StoryPlace before => () => _keepOldPlace(before),
      },
      onDone: _takePlace,
      closesPage: _placeBefore == null,
    ),
    StoryStep.write => CreatorWrite(
      controller: _body,
      attribution: widget.page.attribution,
      onChanged: (String text) => _edit(
        (StoryDraft draft) => draft.written(
          text,
          languageCode: ref.read(appLanguageProvider).code,
        ),
      ),
      onBack: () => _back(step),
      onClose: widget.page.onClose,
      onNext: () => _go(StoryStep.title),
    ),
    StoryStep.title => CreatorName(
      title: _title,
      source: _source,
      onEdit: _edit,
      onBack: () => _back(step),
      onClose: widget.page.onClose,
      onNext: () => _go(StoryStep.preview),
    ),
    StoryStep.preview => CreatorPreview(
      preview: widget.page.preview,
      failure: _failure,
      onBack: () => _back(step),
      onClose: widget.page.onClose,
      onChangePlace: _changePlace,
      onShowName: (bool isShown) =>
          _edit((StoryDraft draft) => draft.copyWith(showsAuthorName: isShown)),
      onSend: (bool showsName) => unawaited(_send(showsName: showsName)),
    ),
  };
}

/// Was ein Gast sieht: der Ballon wartet, ein Konto fehlt.
class _Guest extends ConsumerWidget {
  const _Guest({required this.onClose, required this.onSignIn});

  final VoidCallback onClose;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return CreatorStop(
      balloon: CreatorBalloon(headSize: isCreatorTight(context) ? 48 : 84),
      title: strings.text('creator.guest.title'),
      body: strings.text('creator.guest.body'),
      backLabel: strings.text('common.back'),
      onBack: onClose,
      actions: <Widget>[
        PrimaryButton(
          label: strings.text('creator.guest.signIn'),
          onPressed: onSignIn,
        ),
      ],
    );
  }
}
