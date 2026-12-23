import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kopfzeile und Liste, im Aufbau wie „Blockierte Personen“.
class CommentPageFrame extends ConsumerWidget {
  /// Erzeugt den Rahmen.
  const CommentPageFrame({
    required this.title,
    required this.onClose,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
  });

  /// Der Titel.
  final String title;

  /// „‹ Profil“ oben links.
  final VoidCallback onClose;

  /// Wie viele Einträge.
  final int itemCount;

  /// Baut einen Eintrag. Gebaut wird nur, was zu sehen ist.
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Material(
      color: context.factColors.bg,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: title,
              backLabel: '‹ ${strings.text('tab.profil')}',
              onClose: onClose,
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: itemCount,
                itemBuilder: itemBuilder,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein Satz statt der Liste, mit oder ohne Knopf.
class CommentPageMessage extends StatelessWidget {
  /// Erzeugt den Satz.
  const CommentPageMessage(
    this.text, {
    this.buttonLabel,
    this.onPressed,
    super.key,
  });

  /// Der Satz.
  final String text;

  /// Beschriftung des Knopfs, `null` ohne.
  final String? buttonLabel;

  /// Was er tut.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CommentNotice(text),
      if (buttonLabel case final String label) ...<Widget>[
        const SizedBox(height: 16),
        PrimaryButton(label: label, onPressed: onPressed),
      ],
    ],
  );
}
