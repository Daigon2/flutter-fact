import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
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

  /// Das Freitextfeld im Blatt.
  static const Key detailsFieldKey = Key('moderation-details');

  /// Was gemeldet oder blockiert wird.
  final ModerationTarget target;

  /// Der Name der Spielerin, für Titel und Sätze. Nur bei [PlayerTarget].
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
          onPressed: busy ? null : () => unawaited(_report(context, ref)),
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(
            strings.text(switch (target) {
              StoryTarget() => 'moderation.reportStory',
              PlayerTarget() => 'moderation.reportPlayer',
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
                StoryTarget() => 'moderation.blockAuthor',
                PlayerTarget() => 'moderation.blockPlayer',
              }),
            ),
          ),
      ],
    );
  }

  Map<String, String> get _nameParams => <String, String>{
    'name': playerName ?? '',
  };

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = ref.read(appStringsProvider);
    if (await _needsAccount(context, ref) || !context.mounted) {
      return;
    }
    final ModerationResult? result =
        await showModalBottomSheet<ModerationResult>(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: context.factColors.surface2,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          builder: (BuildContext context) => _ReportSheet(
            target: target,
            title: strings.text(switch (target) {
              StoryTarget() => 'moderation.reportStoryTitle',
              PlayerTarget() => 'moderation.reportPlayerTitle',
            }, params: _nameParams),
          ),
        );
    if (result == null || !context.mounted) {
      return;
    }
    await _tell(context, strings, _messageOf(result));
  }

  /// Ohne Konto sagt die App das gleich, statt erst nach Grund oder
  /// Bestätigung zu fragen.
  Future<bool> _needsAccount(BuildContext context, WidgetRef ref) async {
    if (ref.read(moderationSignedInProvider)) {
      return false;
    }
    await _tell(
      context,
      ref.read(appStringsProvider),
      _messageOf(const ModerationFailed(ModerationFailureKind.accountRequired)),
    );
    return true;
  }

  Future<void> _block(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = ref.read(appStringsProvider);
    if (await _needsAccount(context, ref) || !context.mounted) {
      return;
    }
    final bool confirmed = await _confirmBlock(context, strings);
    if (!confirmed || !context.mounted) {
      return;
    }
    final ModerationResult? result = await ref
        .read(moderationProvider.notifier)
        .block(target);
    if (result == null || !context.mounted) {
      return;
    }
    await _tell(context, strings, _messageOf(result));
    if (result is BlockDone) {
      onBlocked?.call();
    }
  }

  Future<bool> _confirmBlock(BuildContext context, AppStrings strings) async =>
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => _MessageDialog(
          title: strings.text(switch (target) {
            StoryTarget() => 'moderation.blockAuthorTitle',
            PlayerTarget() => 'moderation.blockPlayerTitle',
          }, params: _nameParams),
          body: strings.text(switch (target) {
            StoryTarget() => 'moderation.blockAuthorBody',
            PlayerTarget() => 'moderation.blockPlayerBody',
          }, params: _nameParams),
          primaryKey: confirmBlockKey,
          primaryLabel: strings.text('moderation.blockConfirm'),
          secondaryLabel: strings.text('common.cancel'),
        ),
      ) ??
      false;

  String Function(AppStrings) _messageOf(ModerationResult result) =>
      (AppStrings strings) => strings.text(switch (result) {
        ReportDone(outcome: ReportOutcome.reported) => 'moderation.reported',
        ReportDone(outcome: ReportOutcome.alreadyReported) =>
          'moderation.alreadyReported',
        BlockDone() => switch (target) {
          StoryTarget() => 'moderation.blockedAuthor',
          PlayerTarget() => 'moderation.blockedPlayer',
        },
        ModerationFailed(:final ModerationFailureKind kind) => switch (kind) {
          ModerationFailureKind.accountRequired =>
            'moderation.error.accountRequired',
          ModerationFailureKind.limitReached => 'moderation.error.limit',
          ModerationFailureKind.notAvailableYet =>
            'moderation.error.notAvailableYet',
          ModerationFailureKind.targetGone => 'moderation.error.gone',
          ModerationFailureKind.unavailable => 'moderation.error.unavailable',
        },
      }, params: _nameParams);

  static Future<void> _tell(
    BuildContext context,
    AppStrings strings,
    String Function(AppStrings) message,
  ) => showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (BuildContext context) => _MessageDialog(
      body: message(strings),
      primaryLabel: strings.text('common.close'),
    ),
  );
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

  Future<void> _send() async {
    final ReportReason? reason = _reason;
    if (reason == null) {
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
    final FactColors colors = context.factColors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        22,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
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
            strings.text('moderation.reportIntro'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              color: colors.ink2,
            ),
          ),
          const SizedBox(height: 8),
          RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (ReportReason? value) => setState(() => _reason = value),
            child: Column(
              children: <Widget>[
                for (final ReportReason reason in ReportReason.forTarget(
                  widget.target,
                ))
                  RadioListTile<ReportReason>(
                    key: Key('moderation-reason-${reason.wireName}'),
                    value: reason,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      strings.text('moderation.reason.${reason.wireName}'),
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 15,
                        color: colors.ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: ModerationActions.detailsFieldKey,
            controller: _details,
            maxLength: reportDetailsMaxLength,
            minLines: 2,
            maxLines: 4,
            style: FactTypography.bodyText.copyWith(color: colors.ink),
            decoration: InputDecoration(
              labelText: strings.text('moderation.detailsLabel'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: ModerationActions.sendButtonKey,
            label: strings.text('moderation.send'),
            onPressed: _reason == null || busy
                ? null
                : () => unawaited(_send()),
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
    );
  }
}

/// Ein schlichter Dialog: optional ein Titel, ein Satz, ein oder zwei Knöpfe.
/// Liefert `true` für den Hauptknopf.
class _MessageDialog extends StatelessWidget {
  const _MessageDialog({
    required this.body,
    required this.primaryLabel,
    this.title,
    this.primaryKey,
    this.secondaryLabel,
  });

  final String? title;
  final String body;
  final String primaryLabel;
  final Key? primaryKey;
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String? title = this.title;
    final String? secondaryLabel = this.secondaryLabel;
    return Dialog(
      backgroundColor: colors.surface2,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: colors.border2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (title != null) ...<Widget>[
                Text(
                  title,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: 20,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                body,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink2,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                key: primaryKey,
                label: primaryLabel,
                onPressed: () => context.pop(true),
              ),
              if (secondaryLabel != null)
                TextButton(
                  onPressed: () => context.pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.ink2,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(secondaryLabel),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
