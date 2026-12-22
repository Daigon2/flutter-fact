/// „Teilen“ unter der aufgelösten Geschichte des Tages (P94, J49).
///
/// Quelle `daily-story.jsx:643-666` und `:910-914`. Die PWA teilt ein Bild
/// mit Frage und eigenem Ergebnis; Version 1 teilt als Link (J49), das Bild
/// kommt danach. Geteilt wird wie in der Quelle der Anreißer, nie Titel,
/// Geschichte oder Lösung, und dazu ein Link auf
/// `www.fact-guide.com/daily/<Kennung>`. Die PWA verlinkte nur ihre
/// Startseite. Auch Gäste dürfen teilen, die Quelle fragt nach keinem Konto.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Knopf.
class DailyShareButton extends ConsumerWidget {
  /// Erzeugt den Knopf für [question].
  const DailyShareButton({required this.question, super.key});

  /// Kennung für Tests.
  static const Key buttonKey = Key('daily-share');

  /// Die Geschichte, die geteilt wird.
  final DailyQuestion question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return OutlinedButton(
      key: buttonKey,
      // `flex: 0 0 auto`, `minHeight: 48`, `padding: 0 18px`, `:910-913`.
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        foregroundColor: colors.ink,
        side: BorderSide(color: colors.border, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        textStyle: FactTypography.emphasis.copyWith(fontSize: 14.5),
      ),
      onPressed: () => _share(context, ref),
      child: Text(strings.text('daily.share')),
    );
  }

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    final AppStrings strings = ref.read(appStringsProvider);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final RenderObject? box = context.findRenderObject();
    final Rect? origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final Uri link = dailyShareUri(question.storyId);
    final ShareOutcome outcome = await ref
        .read(linkSharerProvider)
        .share(
          ShareMessage(
            text: strings.text(
              'daily.shareText',
              params: <String, String>{'title': question.teaser},
            ),
            link: link,
            origin: origin,
          ),
        );
    final String? notice = switch (outcome) {
      ShareOutcome.opened => null,
      // „Text kopiert“, wie die Quelle nach `clipboard.writeText`.
      ShareOutcome.copied => strings.text('daily.shared'),
      ShareOutcome.failed => link.toString(),
    };
    if (notice == null) {
      return;
    }
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2400),
          content: Text(notice),
        ),
      );
  }
}
