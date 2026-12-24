import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/keyboard_scroll_padding.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_dialog.dart';
import 'package:fact_app/features/moderation/presentation/report_reason_sheet.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// „Melden“ und „Blockieren“ unter einer Geschichte oder auf einer
/// Spielerkarte (P84). Kein Gegenstück in der PWA: dort fehlt beides, und
/// beide Stores verlangen es für nutzererstellte Inhalte.
///
/// Leise gesetzt, zwei Textknöpfe in `ink2`: es ist ein Ausweg, kein Angebot.
/// Melden öffnet ein Blatt mit Gründen, Blockieren fragt vorher nach. Beides
/// sagt danach in einem Dialog, was geschah. [onBlocked] läuft erst nach
/// diesem Dialog, damit ein Aufrufer, der dabei die Seite schließt, den Satz
/// nicht mitnimmt.
class ModerationActions extends ConsumerWidget {
  /// Erzeugt die Knöpfe zu [target].
  const ModerationActions({
    required this.target,
    required this.onSignIn,
    this.playerName,
    this.canBlock = true,
    this.onBlocked,
    super.key,
  });

  /// Der Knopf „Melden“.
  static const Key reportButtonKey = Key('moderation-report');

  /// Der Knopf „Blockieren“.
  static const Key blockButtonKey = Key('moderation-block');

  /// Der Knopf „Melden“ im Blatt.
  static const Key sendButtonKey = Key('moderation-send');

  /// Der Knopf „Blockieren“ im Bestätigungsdialog.
  static const Key confirmBlockKey = Key('moderation-confirm-block');

  /// „Anmelden“ im Hinweis an einen Gast.
  static const Key signInKey = Key('moderation-sign-in');

  /// Die Mail an den Support im Hinweis an einen Gast, der eine
  /// Geschichte oder ein Foto melden will.
  static const Key mailKey = Key('moderation-mail');

  /// Das Freitextfeld im Blatt.
  static const Key detailsFieldKey = Key('moderation-details');

  /// Was gemeldet oder blockiert wird.
  final ModerationTarget target;

  /// Führt einen Gast zur Anmeldung (E-337).
  final VoidCallback onSignIn;

  /// Der Name der Person, für Titel und Sätze. Nicht bei [StoryTarget]. An
  /// einem Kommentar `null`, wenn er ausgeblendet ist.
  final String? playerName;

  /// Ob es jemanden zum Blockieren gibt. Eine redaktionelle Geschichte hat
  /// keine Verfasserin aus der Community.
  final bool canBlock;

  /// Nach einem erfolgreichen Block, etwa um die Liste neu zu laden.
  final VoidCallback? onBlocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool busy = ref.watch(moderationProvider);
    final FactColors colors = context.factColors;
    final ButtonStyle style = TextButton.styleFrom(
      foregroundColor: colors.ink2,
      minimumSize: const Size(48, 48),
      textStyle: FactTypography.bodyText.copyWith(fontSize: 13),
    );
    return Wrap(
      spacing: 8,
      children: <Widget>[
        TextButton.icon(
          key: reportButtonKey,
          style: style,
          onPressed: busy
              ? null
              : () => unawaited(
                  reportContent(
                    context,
                    ref,
                    target,
                    onSignIn: onSignIn,
                    playerName: playerName,
                  ),
                ),
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(
            strings.text(switch (target) {
              StoryTarget() => 'moderation.reportStory',
              PhotoTarget() => 'moderation.reportPhoto',
              PlayerTarget() || CommentTarget() => 'moderation.reportPlayer',
            }),
          ),
        ),
        if (canBlock)
          TextButton.icon(
            key: blockButtonKey,
            style: style,
            onPressed: busy ? null : () => unawaited(_block(context, ref)),
            icon: const Icon(Icons.block, size: 18),
            label: Text(
              strings.text(switch (target) {
                StoryTarget() || PhotoTarget() => 'moderation.blockAuthor',
                PlayerTarget() || CommentTarget() => 'moderation.blockPlayer',
              }),
            ),
          ),
      ],
    );
  }

  Map<String, String> get _nameParams => <String, String>{
    'name': playerName ?? '',
  };

  Future<void> _block(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = ref.read(appStringsProvider);
    if (await _needsAccount(context, ref, onSignIn) || !context.mounted) {
      return;
    }
    final bool confirmed = await _confirmBlock(
      context,
      strings,
      withComments: ref.read(moderationCoversCommentsProvider),
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    // Vor der Anfrage geholt: danach kann die Seite weg sein und `ref` mit ihr.
    final void Function(BlockScope) reload = ref.read(moderationReloadProvider);
    final ModerationResult? result = await ref
        .read(moderationProvider.notifier)
        .block(target);
    if (result == null) {
      return;
    }
    if (!context.mounted) {
      // E-274: sonst blieben die Inhalte bis zum nächsten Laden stehen.
      if (result is BlockDone) {
        reload(target.scope);
      }
      return;
    }
    await tellModeration(
      context,
      strings,
      _messageOf(strings, target, result, playerName: playerName),
    );
    if (result is BlockDone) {
      onBlocked?.call();
    }
  }

  Future<bool> _confirmBlock(
    BuildContext context,
    AppStrings strings, {
    required bool withComments,
  }) async =>
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => ModerationDialog(
          title: strings.text(switch (target) {
            StoryTarget() || PhotoTarget() => 'moderation.blockAuthorTitle',
            CommentTarget() when playerName == null =>
              'moderation.blockUnnamedTitle',
            PlayerTarget() || CommentTarget() => 'moderation.blockPlayerTitle',
          }, params: _nameParams),
          body:
              '${strings.text(switch (target) {
                StoryTarget() || PhotoTarget() => 'moderation.blockAuthorBody',
                PlayerTarget() when withComments => 'moderation.blockPlayerBodyWithComments',
                PlayerTarget() => 'moderation.blockPlayerBody',
                CommentTarget() when playerName == null => 'moderation.blockUnnamedBody',
                CommentTarget() => 'moderation.blockCommentBody',
              }, params: _nameParams)} '
              '${strings.text('moderation.undoLater')}',
          primaryKey: confirmBlockKey,
          primaryLabel: strings.text('moderation.blockConfirm'),
          secondaryLabel: strings.text('common.cancel'),
        ),
      ) ??
      false;
}

/// Fragt nach dem Grund, meldet [target] und sagt, was daraus wurde. Ein Gast
/// kommt stattdessen zur Anmeldung.
///
/// Für die Knöpfe unter einer Geschichte und für das Fähnchen auf einem Foto
/// (P127, F14), damit es nur ein Blatt zum Melden gibt.
Future<void> reportContent(
  BuildContext context,
  WidgetRef ref,
  ModerationTarget target, {
  required VoidCallback onSignIn,
  String? playerName,
}) async {
  final AppStrings strings = ref.read(appStringsProvider);
  if (await _needsAccount(
        context,
        ref,
        onSignIn,
        mailSubject: _mailSubject(strings, target),
      ) ||
      !context.mounted) {
    return;
  }
  // Mit einem ausgeblendeten Foto verschwindet auch sein Knopf. Der Satz
  // danach braucht deshalb einen Platz, der bleibt.
  final GoRouter router = GoRouter.of(context);
  final ModerationResult? result = await showModalBottomSheet<ModerationResult>(
    context: context,
    // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.factColors.surface2,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext context) => _ReportSheet(
      target: target,
      title: strings.text(
        switch (target) {
          StoryTarget() => 'moderation.reportStoryTitle',
          PlayerTarget() => 'moderation.reportPlayerTitle',
          CommentTarget() => 'moderation.reportCommentTitle',
          PhotoTarget() => 'moderation.reportPhoto',
        },
        params: <String, String>{'name': playerName ?? ''},
      ),
    ),
  );
  final BuildContext? root = router.routerDelegate.navigatorKey.currentContext;
  if (result == null || root == null || !root.mounted) {
    return;
  }
  await tellModeration(
    root,
    strings,
    _messageOf(strings, target, result, playerName: playerName),
  );
}

/// Der Satz zum Ergebnis. Nach einem Block steht dahinter, wo man ihn
/// aufhebt (P98).
String _messageOf(
  AppStrings strings,
  ModerationTarget target,
  ModerationResult result, {
  String? playerName,
}) {
  final String message = strings.text(
    switch (result) {
      ReportDone(outcome: ReportOutcome.reported) => 'moderation.reported',
      ReportDone(outcome: ReportOutcome.alreadyReported) =>
        'moderation.alreadyReported',
      ReportDone(outcome: ReportOutcome.hidden) => 'moderation.photoHidden',
      BlockDone() => switch (target) {
        StoryTarget() || PhotoTarget() => 'moderation.blockedAuthor',
        CommentTarget() when playerName == null => 'moderation.blockedUnnamed',
        PlayerTarget() || CommentTarget() => 'moderation.blockedPlayer',
      },
      UnblockDone() => 'moderation.blocks.lifted',
      ModerationFailed(kind: ModerationFailureKind.targetGone)
          when target is PhotoTarget =>
        'moderation.photoGone',
      ModerationFailed(:final ModerationFailureKind kind) =>
        moderationFailureKey(kind),
    },
    params: <String, String>{'name': playerName ?? ''},
  );
  if (result is! BlockDone) {
    return message;
  }
  // Die Namen aus dem Profil selbst, damit der Hinweis nie auf eine
  // Überschrift zeigt, die dort anders heißt.
  final String undo = strings.text(
    'moderation.undoWhere',
    params: <String, String>{
      'section': strings.text('profil.legalSection'),
      'page': strings.text('moderation.blocks.title'),
    },
  );
  return '$message $undo';
}

/// Der Betreff, mit dem ein Gast etwas per Mail meldet. Wer darauf oder darin
/// vorkommt, soll dafür kein Konto anlegen müssen (E5, E-818, E-883). Eine
/// Person sieht ein Gast nirgends, die Rangliste gibt es nur mit Konto.
String? _mailSubject(AppStrings strings, ModerationTarget target) =>
    switch (target) {
      StoryTarget(:final int factId) =>
        '${strings.text('moderation.reportStory')} ($factId)',
      PhotoTarget(:final String photoId) => strings.text(
        'moderation.photoMailSubject',
        params: <String, String>{'id': photoId},
      ),
      CommentTarget(:final String commentId) => strings.text(
        'moderation.commentMailSubject',
        params: <String, String>{'id': commentId},
      ),
      PlayerTarget() => null,
    };

/// Ohne Konto sagt die App das gleich, statt erst nach Grund oder
/// Bestätigung zu fragen, und bietet die Anmeldung an.
///
/// Mit [mailSubject] dazu die Support-Adresse, für eine Mail mit diesem
/// Betreff.
Future<bool> _needsAccount(
  BuildContext context,
  WidgetRef ref,
  VoidCallback onSignIn, {
  String? mailSubject,
}) async {
  if (ref.read(moderationSignedInProvider)) {
    return false;
  }
  final AppStrings strings = ref.read(appStringsProvider);
  final LinkOpener links = ref.read(linkOpenerProvider);
  final bool? signIn = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (BuildContext context) => ModerationDialog(
      body: strings.text(
        mailSubject == null
            ? moderationFailureKey(ModerationFailureKind.accountRequired)
            : 'moderation.photoGuest',
        params: const <String, String>{'address': supportEmailAddress},
      ),
      primaryKey: ModerationActions.signInKey,
      primaryLabel: strings.text('auth.signIn'),
      secondaryLabel: strings.text('common.close'),
      extra: switch (mailSubject) {
        final String subject => TextButton(
          key: ModerationActions.mailKey,
          onPressed: () =>
              unawaited(links.open(supportMailUri(subject: subject, body: ''))),
          style: TextButton.styleFrom(
            foregroundColor: context.factColors.ink,
            minimumSize: const Size.fromHeight(48),
          ),
          child: WholeWordText(
            strings.text('moderation.photoMail'),
            textAlign: TextAlign.center,
            style: FactTypography.heading.copyWith(
              fontSize: 14,
              color: context.factColors.ink,
            ),
          ),
        ),
        null => null,
      },
    ),
  );
  if ((signIn ?? false) && context.mounted) {
    onSignIn();
  }
  return true;
}

/// Grund wählen, optional ein Satz dazu, absenden. Schließt sich mit dem
/// Ergebnis, damit der Aufrufer es sagt.
class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.target, required this.title});

  final ModerationTarget target;
  final String title;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final TextEditingController _details = TextEditingController();
  ReportReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  /// Gezählt in Codepunkten und ohne Ränder, wie der Server es tut. Das Feld
  /// selbst zählte sichtbare Zeichen, und ein Familien-Emoji sind fünf
  /// Codepunkte: der Server lehnte dann ab, was hier noch passte (E-447).
  int get _length => _details.text.trim().runes.length;

  bool get _isTooLong => _length > reportDetailsMaxLength;

  Future<void> _send() async {
    final ReportReason? reason = _reason;
    if (reason == null || _isTooLong) {
      return;
    }
    final ModerationResult? result = await ref
        .read(moderationProvider.notifier)
        .report(widget.target, reason, details: _details.text);
    if (result != null && mounted) {
      context.pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool busy = ref.watch(moderationProvider);
    final bool isPhoto = widget.target is PhotoTarget;
    final bool canSend = _reason != null && !busy && !_isTooLong;
    final FactColors colors = context.factColors;
    // Außen und nicht als Rand der Rolle: sonst reicht sie unter die Tastatur
    // und hält für sichtbar, was dort liegt (P121, E-694).
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                widget.title,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.text(
                isPhoto
                    ? 'moderation.reportPhotoIntro'
                    : 'moderation.reportIntro',
              ),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                color: colors.ink2,
              ),
            ),
            const SizedBox(height: 8),
            ReportReasonList(
              reasons: ReportReason.forTarget(widget.target),
              selected: _reason,
              onSelected: (ReportReason? value) =>
                  setState(() => _reason = value),
              strings: strings,
              isPhoto: isPhoto,
            ),
            const SizedBox(height: 8),
            LabelledField(
              label: strings.text('moderation.detailsLabel'),
              field: TextField(
                key: ModerationActions.detailsFieldKey,
                controller: _details,
                onChanged: (_) => setState(() {}),
                minLines: 2,
                maxLines: 4,
                scrollPadding: keyboardScrollPadding(context),
                style: FactTypography.bodyText.copyWith(color: colors.ink),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  counterText: '$_length/$reportDetailsMaxLength',
                  counterStyle: FactTypography.bodyText.copyWith(
                    fontSize: 12.5,
                    color: _isTooLong ? colors.redText : colors.ink2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              key: ModerationActions.sendButtonKey,
              label: strings.text('moderation.send'),
              onPressed: canSend ? () => unawaited(_send()) : null,
            ),
            TextButton(
              onPressed: busy ? null : () => context.pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.ink2,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.text('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}
