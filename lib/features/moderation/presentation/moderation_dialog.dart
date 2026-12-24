import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Der Satz zu [kind], als Textschlüssel.
String moderationFailureKey(ModerationFailureKind kind) => switch (kind) {
  ModerationFailureKind.accountRequired => 'moderation.error.accountRequired',
  ModerationFailureKind.limitReached => 'moderation.error.limit',
  ModerationFailureKind.notAvailableYet => 'moderation.error.notAvailableYet',
  ModerationFailureKind.targetGone => 'moderation.error.gone',
  ModerationFailureKind.unavailable => 'moderation.error.unavailable',
};

/// Sagt [message] in einem Dialog mit „Schließen“.
Future<void> tellModeration(
  BuildContext context,
  AppStrings strings,
  String message,
) => showDialog<bool>(
  context: context,
  useRootNavigator: true,
  builder: (BuildContext context) => ModerationDialog(
    body: message,
    primaryLabel: strings.text('common.close'),
  ),
);

/// Ein schlichter Dialog: optional ein Titel, ein Satz, ein oder zwei Knöpfe.
/// Liefert `true` für den Hauptknopf.
class ModerationDialog extends StatelessWidget {
  /// Erzeugt den Dialog.
  const ModerationDialog({
    required this.body,
    required this.primaryLabel,
    this.title,
    this.primaryKey,
    this.secondaryLabel,
    this.extra,
    super.key,
  });

  /// Der Titel, wenn es etwas zu entscheiden gibt.
  final String? title;

  /// Der Satz.
  final String body;

  /// Beschriftung des Hauptknopfs.
  final String primaryLabel;

  /// Schlüssel des Hauptknopfs, für Tests.
  final Key? primaryKey;

  /// Beschriftung des zweiten Knopfs. Er liefert `false`.
  final String? secondaryLabel;

  /// Ein weiterer Knopf zwischen den beiden. Er schließt den Dialog nicht.
  final Widget? extra;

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
              WholeWordText(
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
              ?extra,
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
