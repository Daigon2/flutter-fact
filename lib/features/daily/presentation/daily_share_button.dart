/// „Teilen“ unter der aufgelösten Geschichte des Tages (P94, J49).
///
/// Quelle `daily-story.jsx:643-666` und `:910-914`. Geteilt wird wie in der
/// Quelle ein Bild mit Frage und eigenem Ergebnis (P131f,
/// `daily_share_picture.dart`) und der Anreißer, nie Titel, Geschichte oder
/// Lösung, und dazu ein Link auf
/// `www.fact-guide.com/daily/<Kennung>`. Die PWA verlinkte nur ihre
/// Startseite. Auch Gäste dürfen teilen, die Quelle fragt nach keinem Konto.
library;

import 'dart:typed_data';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/presentation/daily_share_picture.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_links.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Knopf.
class DailyShareButton extends ConsumerStatefulWidget {
  /// Erzeugt den Knopf für [question].
  const DailyShareButton({
    required this.question,
    required this.record,
    required this.reveal,
    super.key,
  });

  /// Kennung für Tests.
  static const Key buttonKey = Key('daily-share');

  /// Die Geschichte, die geteilt wird.
  final DailyQuestion question;

  /// Das eigene Ergebnis, für die Zeile auf dem Bild.
  final DailyRecord record;

  /// Die Auflösung. Auf das Bild kommt davon nur, wie weit eine Schätzung
  /// daneben lag.
  final DailyReveal reveal;

  /// So lange darf das Bild brauchen. Danach geht nur der Text hinaus.
  static const Duration pictureTimeout = Duration(seconds: 4);

  @override
  ConsumerState<DailyShareButton> createState() => _DailyShareButtonState();
}

class _DailyShareButtonState extends ConsumerState<DailyShareButton> {
  /// Ein zweiter Tipp, während das Bild entsteht, öffnet kein zweites Menü.
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return OutlinedButton(
      key: DailyShareButton.buttonKey,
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
      onPressed: () async {
        if (_sharing) {
          return;
        }
        _sharing = true;
        try {
          await _share();
        } finally {
          _sharing = false;
        }
      },
      child: Text(strings.text('daily.share')),
    );
  }

  /// Das Bild, oder `null`, wenn keins zustande kommt.
  Future<ShareImage?> _picture(AppStrings strings) async {
    try {
      final Uint8List png = await ref
          .read(dailyShareRendererProvider)(
            dailyShareCard(
              question: widget.question,
              record: widget.record,
              reveal: widget.reveal,
              strings: strings,
              cities: ref.read(dailyCitiesProvider),
            ),
          )
          .timeout(DailyShareButton.pictureTimeout);
      return ShareImage(png: png, name: 'fact-daily.png');
    } on Object {
      // Ohne Bild bleiben Satz und Link, und die kommen überall an.
      return null;
    }
  }

  Future<void> _share() async {
    final AppStrings strings = ref.read(appStringsProvider);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    final RenderObject? box = context.findRenderObject();
    final Rect? origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final Uri link = dailyShareUri(widget.question.storyId);
    final LinkSharer sharer = ref.read(linkSharerProvider);
    final ShareImage? image = await _picture(strings);
    if (!mounted) {
      // Wer inzwischen weitergeblättert hat, will kein Menü mehr sehen.
      return;
    }
    final ShareOutcome outcome = await sharer.share(
      ShareMessage(
        text: strings.text(
          'daily.shareText',
          params: <String, String>{'title': widget.question.teaser},
        ),
        link: link,
        origin: origin,
        image: image,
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
