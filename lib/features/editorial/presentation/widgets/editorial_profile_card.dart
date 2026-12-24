import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Eintrag „Redaktion“ im Profil, mit der Zahl der offenen Geschichten.
///
/// Leer ohne Rolle, auch solange die Antwort fehlt: wer nicht dazugehört, soll
/// nie etwas aufblitzen sehen. Das ist Ordnung und kein Schutz.
class EditorialProfileCard extends ConsumerWidget {
  /// Erzeugt ihn.
  const EditorialProfileCard({required this.onOpen, super.key});

  /// Öffnet die Seite.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(editorialAccountProvider);
    final EditorialWaiting? waiting = account == null
        ? null
        : ref.watch(editorialWaitingProvider(account)).value;
    if (waiting == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final DateTime? oldest = waiting.oldest;
    return EditorialRow(
      title: strings.text('editorial.title'),
      subtitle: waiting.count == 0
          ? strings.text('editorial.card.none')
          : <String>[
              strings.plural('editorial.card.waiting', waiting.count),
              if (oldest != null)
                strings.text(
                  'editorial.card.oldest',
                  params: <String, String>{
                    'since': waitingSinceText(
                      strings,
                      oldest,
                      ref.watch(editorialClockProvider)(),
                    ),
                  },
                ),
            ].join('. '),
      leading: Icon(
        Icons.rate_review_outlined,
        size: 26,
        color: context.factColors.redText,
      ),
      onTap: onOpen,
    );
  }
}
