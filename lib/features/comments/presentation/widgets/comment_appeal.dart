import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Widerspruch: ein Satz mit der Adresse, der eine Mail mit der
/// Kennung vorbereitet. Ohne Mailprogramm steht die Adresse trotzdem da.
class CommentAppeal extends ConsumerWidget {
  /// Erzeugt den Satz.
  const CommentAppeal({required this.commentId, super.key});

  /// Um welchen Kommentar es geht. Steht im Betreff, damit die Moderation ihn
  /// findet.
  final String commentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Align(
      alignment: Alignment.centerLeft,
      child: CommentTextButton(
        label: strings.text(
          'comments.appeal',
          params: const <String, String>{'address': supportEmailAddress},
        ),
        onPressed: () => unawaited(
          ref
              .read(linkOpenerProvider)
              .open(
                supportMailUri(
                  subject: strings.text(
                    'comments.appealSubject',
                    params: <String, String>{'id': commentId},
                  ),
                  body: '',
                ),
              ),
        ),
      ),
    );
  }
}
