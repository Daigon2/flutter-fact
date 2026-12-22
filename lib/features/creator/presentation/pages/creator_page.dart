import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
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

  /// Die Geschichte, wie die Fakt-Seite sie zeigt.
  final Widget Function(StoryDraft draft) preview;

  /// Schließen.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  /// Nach dem Einreichen zu „Meine Geschichten“.
  final VoidCallback onShowStories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(creatorAccountProvider);
    return account == null
        ? _Guest(onClose: onClose, onSignIn: onSignIn)
        : _Flow(key: ValueKey<String>(account), page: this);
  }
}

class _Flow extends ConsumerStatefulWidget {
  const _Flow({required this.page, super.key});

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

  /// Die Kategorie der abgeschickten Geschichte und ob es eine frühere Fassung
  /// war; der Entwurf ist dann schon weg.
  ({FactCategory? category, bool isEarlier})? _sent;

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
        setState(
          () => _sent = (
            category: _category,
            isEarlier: now == CreatorSubmitStatus.doneEarlier,
          ),
        );
      }
    });
    _category = _categoryOf(draft);
  }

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
    FocusManager.instance.primaryFocus?.unfocus();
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
    FocusManager.instance.primaryFocus?.unfocus();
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

  Future<void> _send() async {
    setState(() => _failure = null);
    final SubmissionFailureKind? failure = await ref
        .read(creatorSubmitProvider.notifier)
        .submit(languageCode: ref.read(appLanguageProvider).code);
    if (mounted) {
      setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final StoryStep step = ref.watch(
      creatorDraftProvider.select((StoryDraft draft) => draft.step),
    );
    final ({FactCategory? category, bool isEarlier})? sent = _sent;
    return PopScope(
      // Beim Ort entscheidet `CreatorWhere`, dort kann noch die Suche offen sein.
      canPop: sent != null || step == StoryStep.place,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop && step != StoryStep.place) {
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
                    key: ValueKey<Object>(sent == null ? step : 'sent'),
                    child: sent == null
                        ? _step(step)
                        : CreatorSent(
                            category: sent.category,
                            isEarlier: sent.isEarlier,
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
      onSend: () => unawaited(_send()),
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
    final FactColors colors = context.factColors;
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: CreatorRoundButton(
                  key: CreatorTopBar.backKey,
                  icon: Icons.arrow_back_ios_new,
                  label: strings.text('common.back'),
                  onPressed: onClose,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: ExcludeSemantics(
                          child: CreatorBalloon(
                            headSize: isCreatorTight(context) ? 48 : 84,
                          ),
                        ),
                      ),
                      SizedBox(height: isCreatorTight(context) ? 10 : 20),
                      CreatorHeadline(
                        strings.text('creator.guest.title'),
                        size: 26,
                        align: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.text('creator.guest.body'),
                        textAlign: TextAlign.center,
                        style: creatorText(colors, 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Fest am unteren Rand: bei großer Schrift läge er sonst unter dem
            // Bild, und niemand sähe, dass man scrollen kann.
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: PrimaryButton(
                label: strings.text('creator.guest.signIn'),
                onPressed: onSignIn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
