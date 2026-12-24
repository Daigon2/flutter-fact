import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Blockierte Personen“, `/profile/blocked` (P98, E-245).
///
/// Zeigt, was `get_my_blocks` liefert, und nicht mehr: bei einer Person aus
/// der Rangliste ihren Namen, bei einer Geschichte deren Titel. Wer sie
/// geschrieben hat, steht dort nicht, denn das verriete der Block sonst.
///
/// Kein Gegenstück in der PWA, die kein Blockieren kennt.
class BlockedPeoplePage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const BlockedPeoplePage({
    required this.onClose,
    required this.onSignIn,
    super.key,
  });

  /// Der Knopf „Aufheben“ im Bestätigungsdialog.
  static const Key confirmKey = Key('moderation-confirm-unblock');

  /// „‹ Profil“ oben links. Die Route entscheidet, wohin es zurückgeht.
  final VoidCallback onClose;

  /// Ein Gast will sich anmelden.
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? account = ref.watch(moderationAccountProvider);
    return Material(
      color: context.factColors.bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: strings.text('moderation.blocks.title'),
              backLabel: '‹ ${strings.text('tab.profil')}',
              onClose: onClose,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: account == null
                    ? <Widget>[
                        _Message(strings.text('moderation.blocks.signedOut')),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          label: strings.text('auth.signIn'),
                          onPressed: onSignIn,
                        ),
                      ]
                    : _blocks(context, ref, strings, account),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Beim Neuladen steht „Lädt …“ statt der alten Liste: sonst bliebe ein
  /// gerade aufgehobener Eintrag noch einen Moment stehen.
  List<Widget> _blocks(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    String account,
  ) => ref
      .watch(myBlocksProvider(account))
      .when(
        skipLoadingOnRefresh: false,
        loading: () => <Widget>[_Message(strings.text('rally.ui.loading'))],
        error: (Object error, StackTrace _) => <Widget>[
          _Message(
            strings.text(
              moderationFailureKey(
                error is ModerationFailure
                    ? error.kind
                    : ModerationFailureKind.unavailable,
              ),
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: strings.text('rally.ui.retry'),
            onPressed: () => ref
                .read(loadRecoveryProvider)
                .retryNow(also: myBlocksProvider(account)),
          ),
        ],
        data: (List<BlockedEntry> blocks) => blocks.isEmpty
            ? <Widget>[_Message(strings.text('moderation.blocks.empty'))]
            : <Widget>[
                _Message(strings.text('moderation.blocks.intro')),
                const SizedBox(height: 8),
                for (final BlockedEntry entry in blocks)
                  _BlockRow(
                    key: ValueKey<String>(entry.blockId),
                    entry: entry,
                    strings: strings,
                    withComments: ref.watch(moderationCoversCommentsProvider),
                    onLift: ref.watch(moderationProvider)
                        ? null
                        : () => unawaited(_lift(context, ref, strings, entry)),
                  ),
              ],
      );

  Future<void> _lift(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    BlockedEntry entry,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          useRootNavigator: true,
          builder: (BuildContext context) => ModerationDialog(
            title: strings.text(
              'moderation.blocks.liftLabel',
              params: <String, String>{'name': _nameOf(strings, entry)},
            ),
            body: strings.text(switch (entry) {
              BlockedPlayer() when ref.read(moderationCoversCommentsProvider) =>
                'moderation.blocks.liftPlayerBodyWithComments',
              BlockedPlayer() => 'moderation.blocks.liftPlayerBody',
              BlockedStoryAuthor() => 'moderation.blocks.liftStoryBody',
            }),
            primaryKey: confirmKey,
            primaryLabel: strings.text('moderation.blocks.lift'),
            secondaryLabel: strings.text('common.cancel'),
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) {
      return;
    }
    final ModerationResult? result = await ref
        .read(moderationProvider.notifier)
        .unblock(entry);
    if (result == null || !context.mounted) {
      return;
    }
    await tellModeration(
      context,
      strings,
      strings.text(switch (result) {
        ModerationFailed(:final ModerationFailureKind kind) =>
          moderationFailureKey(kind),
        _ => 'moderation.blocks.lifted',
      }),
    );
  }
}

/// Wer blockiert ist, soweit die App das weiß und zeigen darf.
String _nameOf(AppStrings strings, BlockedEntry entry) => switch (entry) {
  BlockedPlayer(:final String username) => username,
  BlockedPlayer() => strings.text('moderation.blocks.unnamedPlayer'),
  BlockedStoryAuthor() => switch (entry.titleIn(strings.language.code)) {
    final String title => strings.text(
      'moderation.blocks.storyAuthor',
      params: <String, String>{'title': title},
    ),
    null => strings.text('moderation.blocks.untitledStoryAuthor'),
  },
};

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    // „Lädt …“ weicht der Liste oder dem Fehler, ohne dass jemand tippt.
    liveRegion: true,
    child: Text(
      text,
      style: FactTypography.bodyText.copyWith(
        fontSize: 15,
        height: 1.5,
        color: context.factColors.ink2,
      ),
    ),
  );
}

class _BlockRow extends StatelessWidget {
  const _BlockRow({
    required this.entry,
    required this.strings,
    required this.withComments,
    required this.onLift,
    super.key,
  });

  /// Ab dieser Schriftvergrößerung steht der Knopf unter dem Namen.
  static const double stackedFrom = 1.3;

  final BlockedEntry entry;
  final AppStrings strings;
  final bool withComments;
  final VoidCallback? onLift;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String name = _nameOf(strings, entry);
    final Widget who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          name,
          style: FactTypography.heading.copyWith(
            fontSize: 15,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          strings.text(switch (entry) {
            BlockedPlayer() when withComments =>
              'moderation.blocks.playerScopeWithComments',
            BlockedPlayer() => 'moderation.blocks.playerScope',
            BlockedStoryAuthor() => 'moderation.blocks.storyScope',
          }),
          style: FactTypography.bodyText.copyWith(
            fontSize: 13,
            color: colors.ink3Text,
          ),
        ),
      ],
    );
    final Widget lift = OutlinedButton(
      onPressed: onLift,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colors.ink,
        side: BorderSide(color: colors.border2),
        textStyle: FactTypography.heading.copyWith(fontSize: 14),
      ),
      child: Text(
        strings.text('moderation.blocks.lift'),
        semanticsLabel: strings.text(
          'moderation.blocks.liftLabel',
          params: <String, String>{'name': name},
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: MediaQuery.textScalerOf(context).scale(1) >= stackedFrom
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: <Widget>[who, lift],
              )
            : Row(
                spacing: 12,
                children: <Widget>[
                  Expanded(child: who),
                  lift,
                ],
              ),
      ),
    );
  }
}
