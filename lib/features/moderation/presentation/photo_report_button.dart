import 'dart:async';

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Fähnchen auf einem Nutzerfoto, das dieses Foto meldet (P127, F14).
///
/// Auf dem Foto und nicht unten bei der Geschichte: wer sich darauf erkennt,
/// soll nicht erst lesen müssen, und „Geschichte melden“ bleibt eindeutig.
class PhotoReportButton extends ConsumerWidget {
  /// Erzeugt es für das Foto [photoId].
  const PhotoReportButton({
    required this.photoId,
    required this.onSignIn,
    super.key,
  });

  /// Der Knopf.
  static const Key buttonKey = Key('photo-report');

  /// Die Kennung des Fotos.
  final String photoId;

  /// Führt einen Gast zur Anmeldung.
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoidCallback? onTap = ref.watch(moderationProvider)
        ? null
        : () => unawaited(
            reportContent(
              context,
              ref,
              PhotoTarget(photoId),
              onSignIn: onSignIn,
            ),
          );
    return Semantics(
      key: buttonKey,
      container: true,
      button: true,
      enabled: onTap != null,
      label: ref.watch(appStringsProvider).text('moderation.reportPhoto'),
      onTap: onTap,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              // Wie die Knöpfe oben auf dem Bild, nur leiser.
              decoration: BoxDecoration(
                color: const Color(0x8C000000),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: const Icon(
                Icons.flag_outlined,
                size: 19,
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
