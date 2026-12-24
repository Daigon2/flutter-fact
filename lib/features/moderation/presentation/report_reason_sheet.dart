/// Der Grund einer Meldung, für alles, was gemeldet werden kann.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Die Gründe zum Ankreuzen.
class ReportReasonList extends StatelessWidget {
  /// Erzeugt die Liste.
  const ReportReasonList({
    required this.reasons,
    required this.selected,
    required this.onSelected,
    required this.strings,
    this.isPhoto = false,
    super.key,
  });

  /// Was zur Wahl steht.
  final List<ReportReason> reasons;

  /// Was angekreuzt ist.
  final ReportReason? selected;

  /// Meldet die Wahl.
  final ValueChanged<ReportReason?> onSelected;

  /// Die Texte.
  final AppStrings strings;

  /// Ob es um ein Foto geht. Was daran nicht stimmt, ist der Ort.
  final bool isPhoto;

  @override
  Widget build(BuildContext context) => RadioGroup<ReportReason>(
    groupValue: selected,
    onChanged: onSelected,
    child: Column(
      children: <Widget>[
        for (final ReportReason reason in reasons)
          RadioListTile<ReportReason>(
            key: Key('moderation-reason-${reason.wireName}'),
            value: reason,
            contentPadding: EdgeInsets.zero,
            title: WholeWordText(
              strings.text(
                isPhoto && reason == ReportReason.incorrect
                    ? 'moderation.reason.wrongPlace'
                    : 'moderation.reason.${reason.wireName}',
              ),
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                color: context.factColors.ink,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Fragt nach dem Grund, eine Person namens [name] zu melden. `null` heißt
/// abgebrochen. Für Personen ohne Spielerkarte, etwa in einer Runde (P126);
/// sonst melden `ModerationActions`.
Future<ReportReason?> askReportReason(
  BuildContext context, {
  required String name,
}) => showModalBottomSheet<ReportReason>(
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
  builder: (BuildContext context) => _ReasonSheet(name),
);

class _ReasonSheet extends ConsumerStatefulWidget {
  const _ReasonSheet(this.name);

  final String name;

  @override
  ConsumerState<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends ConsumerState<_ReasonSheet> {
  ReportReason? _reason;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final ReportReason? reason = _reason;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: WholeWordText(
              strings.text(
                'moderation.reportPlayerTitle',
                params: <String, String>{'name': widget.name},
              ),
              style: FactTypography.emphasis.copyWith(
                fontSize: 20,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 6),
          WholeWordText(
            strings.text('moderation.reportIntro'),
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              color: colors.ink2,
            ),
          ),
          const SizedBox(height: 8),
          ReportReasonList(
            reasons: ReportReason.forPerson,
            selected: reason,
            onSelected: (ReportReason? value) =>
                setState(() => _reason = value),
            strings: strings,
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: const Key('moderation-send'),
            label: strings.text('moderation.send'),
            onPressed: reason == null ? null : () => context.pop(reason),
          ),
          TextButton(
            onPressed: () => context.pop(),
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
