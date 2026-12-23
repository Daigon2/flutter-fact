import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/place_questions/application/place_question_desk.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_status.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/presentation/place_question_texts.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_answer_card.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_card.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_field.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob man zu dieser Geschichte fragen kann.
enum _Gate {
  /// Ja.
  open,

  /// Erst sammeln.
  collectFirst,

  /// Gesammelt, aber der Server weiß es noch nicht.
  syncing,

  /// Kein Ortsblatt, oder der Stand lädt noch.
  closed,
}

/// „Erfahre mehr über diesen Ort“ in der Akte und auf der Buchseite (P130a),
/// `screen-wallet.jsx:1553-1660`.
///
/// Gibt es kein Ortsblatt oder die Funktion nicht, steht hier nichts, auch kein
/// Fehler. Was schon am Gerät liegt, bleibt lesbar.
class PlaceQuestionSection extends ConsumerStatefulWidget {
  /// Erzeugt den Abschnitt.
  const PlaceQuestionSection({
    required this.factId,
    required this.accent,
    required this.onSignIn,
    required this.onOpenKiosk,
    super.key,
  });

  /// „Noch einmal holen“.
  static const Key fetchAgainKey = Key('place-question-fetch-again');

  /// „Verwerfen“.
  static const Key discardKey = Key('place-question-discard');

  /// „Noch einmal“ für den Abgleich der Sammlung.
  static const Key resyncKey = Key('place-question-resync');

  /// „Mehr Fragen im Kiosk“.
  static const Key kioskKey = Key('place-question-kiosk');

  /// „Anmelden oder Konto erstellen“.
  static const Key signInKey = Key('place-question-sign-in');

  /// Zu welcher Geschichte.
  final int factId;

  /// Die Farbe der Kategorie oder der Stadt.
  final Color accent;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  /// Öffnet den Kiosk.
  final VoidCallback onOpenKiosk;

  @override
  ConsumerState<PlaceQuestionSection> createState() =>
      _PlaceQuestionSectionState();
}

class _PlaceQuestionSectionState extends ConsumerState<PlaceQuestionSection> {
  /// Unter einer anderen Seite ist er aus.
  bool _isVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool isVisible = TickerMode.valuesOf(context).enabled;
    if (isVisible && !_isVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _comeBack());
    }
    _isVisible = isVisible;
  }

  /// Wer ohne Konto von der Anmeldung zurückkommt, hat sie abgebrochen. Sein
  /// Entwurf geht dann nicht mehr an das nächste Konto, das sich hier anmeldet.
  void _comeBack() {
    if (mounted &&
        ref.read(placeQuestionAccountProvider) == null &&
        ref.read(placeQuestionSignInProvider) == widget.factId) {
      ref.read(placeQuestionSignInProvider.notifier).done();
    }
  }

  void _signIn() {
    ref.read(placeQuestionSignInProvider.notifier).leaveFrom(widget.factId);
    widget.onSignIn();
  }

  _Gate _gateOf(PlaceQuestionStatusView view, {required bool isGuest}) {
    final PlaceQuestionStatus? status = view.status;
    if (status == null) {
      // Ohne Netz bleibt offen, was hier schon einmal ging.
      return view.failure == null ? _Gate.closed : _Gate.open;
    }
    if (!status.isAvailable) {
      return _Gate.closed;
    }
    final bool isCollectedHere = ref.watch(
      placeQuestionCollectedHereProvider(widget.factId),
    );
    if (isGuest ? isCollectedHere : status.isCollected) {
      return _Gate.open;
    }
    return isCollectedHere ? _Gate.syncing : _Gate.collectFirst;
  }

  @override
  Widget build(BuildContext context) {
    final PlaceQuestionKey key = (
      account: ref.watch(placeQuestionAccountProvider),
      factId: widget.factId,
    );
    final PlaceQuestionDesk desk = ref.watch(placeQuestionDeskProvider(key));
    final PlaceQuestionStatusView view = ref.watch(
      placeQuestionStatusProvider((
        account: key.account,
        factId: widget.factId,
      )),
    );
    final PlaceQuestionStatus? status = view.status;
    final bool hasTrace =
        desk.answer != null || desk.isLocked || desk.failure != null;
    final bool isUnknown = status == null && view.failure != null;
    if (view.failure == PlaceQuestionFailureKind.notAvailableYet ||
        !hasTrace &&
            !(status?.isAvailable ?? false) &&
            !(isUnknown && desk.text.isNotEmpty)) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool isGuest = key.account == null;
    final _Gate gate = _gateOf(view, isGuest: isGuest);
    final bool showsField =
        gate == _Gate.open ||
        desk.isLocked ||
        desk.text.isNotEmpty && (gate != _Gate.closed || desk.failure != null);
    final bool isOut = !isGuest && status != null && status.questionsLeft == 0;
    final List<Widget> below = _below(strings, key, desk, status, gate);
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.only(top: 18),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.factColors.border2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              strings.text('wallet.askTitle'),
              style: FactTypography.heading.copyWith(
                fontSize: 15,
                color: context.factColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (desk.answer case final PlaceAnswer answer) ...<Widget>[
            PlaceAnswerCard(
              key: ValueKey<String>(answer.questionId),
              questionKey: key,
              answer: answer,
              isNew: desk.isNewAnswer,
              accent: widget.accent,
            ),
            if (showsField) const SizedBox(height: 12),
          ],
          if (showsField)
            PlaceQuestionField(
              questionKey: key,
              canAsk:
                  gate == _Gate.open && !isOut && !(status?.isPaused ?? false),
              onSignIn: _signIn,
            ),
          if (below.isNotEmpty) const SizedBox(height: 8),
          ...below,
        ],
      ),
    );
  }

  /// Was unter dem Feld steht: immer nur das, was gerade zuerst zählt.
  List<Widget> _below(
    AppStrings strings,
    PlaceQuestionKey key,
    PlaceQuestionDesk desk,
    PlaceQuestionStatus? status,
    _Gate gate,
  ) {
    final PlaceQuestionDeskNotifier notifier = ref.read(
      placeQuestionDeskProvider(key).notifier,
    );
    final PlaceQuestionFailureKind? kind = desk.failure?.kind;
    String failureText() => placeQuestionFailureText(
      context,
      strings,
      kind,
      now: ref.read(placeQuestionClockProvider)(),
      resumesAt: desk.resumesAt,
      isOpen: desk.isOpen,
    );
    if (desk.asksConsent) {
      return <Widget>[PlaceConsentCard(questionKey: key, status: status)];
    }
    if (desk.isSending || desk.isWaiting) {
      return <Widget>[PlaceNotice(strings.text('placeQuestions.wait'))];
    }
    if (desk.isOpen) {
      return <Widget>[
        PlaceNotice(failureText()),
        Wrap(
          spacing: 20,
          children: <Widget>[
            PlaceTextButton(
              key: PlaceQuestionSection.fetchAgainKey,
              label: strings.text('placeQuestions.fetchAgain'),
              isStrong: true,
              onPressed: () => unawaited(notifier.send()),
            ),
            PlaceTextButton(
              key: PlaceQuestionSection.discardKey,
              label: strings.text('placeQuestions.discard'),
              onPressed: () => unawaited(notifier.discard()),
            ),
          ],
        ),
      ];
    }
    if (gate == _Gate.syncing) {
      return <Widget>[
        PlaceNotice(strings.text('placeQuestions.syncing')),
        PlaceTextButton(
          key: PlaceQuestionSection.resyncKey,
          label: strings.text('placeQuestions.retry'),
          isStrong: true,
          // Läuft er schon, wäre der zweite Anstoß ein zweiter Abgleich.
          onPressed: ref.watch(placeQuestionCollectionSyncingProvider)
              ? null
              : ref.read(placeQuestionResyncProvider),
        ),
      ];
    }
    if (gate == _Gate.collectFirst) {
      return <Widget>[PlaceNotice(strings.text('placeQuestions.collectFirst'))];
    }
    final bool isOut =
        key.account != null && status != null && status.questionsLeft == 0;
    if (kind != null && !(isOut && _isAboutStock(kind))) {
      return <Widget>[PlaceNotice(failureText(), isProblem: true)];
    }
    if (gate == _Gate.closed) {
      return const <Widget>[];
    }
    if (key.account == null) {
      return <Widget>[_guestBox(strings)];
    }
    if (status == null) {
      return const <Widget>[];
    }
    if (status.isPaused) {
      return <Widget>[PlaceNotice(strings.text('placeQuestions.paused'))];
    }
    final String? stock = placeQuestionStockText(strings, status);
    return <Widget>[
      if (desk.hasFoundNothing)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: PlaceNotice(strings.text('placeQuestions.nothing')),
        ),
      if (stock != null)
        Text(
          stock,
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            height: 1.45,
            color: context.factColors.ink2,
          ),
        ),
      if (isOut && status.packsLeft > 0)
        PlaceTextButton(
          key: PlaceQuestionSection.kioskKey,
          label: strings.text('wallet.askMore'),
          isStrong: true,
          onPressed: widget.onOpenKiosk,
        ),
    ];
  }

  /// Ob der Vorrat selbst schon alles dazu sagt.
  static bool _isAboutStock(PlaceQuestionFailureKind kind) =>
      kind == PlaceQuestionFailureKind.noQuestionsLeft;

  /// `screen-wallet.jsx:1572-1589`.
  Widget _guestBox(AppStrings strings) => PlaceBox(
    children: <Widget>[
      Text(
        strings.text('wallet.askGuestBody'),
        style: FactTypography.bodyText.copyWith(
          fontSize: 14,
          height: 1.45,
          color: context.factColors.ink2,
        ),
      ),
      const SizedBox(height: 12),
      PlacePrimaryButton(
        key: PlaceQuestionSection.signInKey,
        label: strings.text('wallet.askGuestCta'),
        onPressed: _signIn,
      ),
    ],
  );
}
