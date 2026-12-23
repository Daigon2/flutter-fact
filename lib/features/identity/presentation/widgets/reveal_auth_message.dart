import 'dart:async';

import 'package:flutter/widgets.dart';

/// Holt die Meldung über dem Formular ins Bild (P115).
///
/// `AuthErrorBox` und `AuthNoticeBox` stehen als erstes im Formular. Auf der
/// Registrierung ist oben schon weggescrollt, wer unten auf den Knopf tippt:
/// die Meldung erschien, nur sah sie niemand, und der Knopf wirkte tot.
///
/// Die Seite ruft das nach jedem Versuch, der nicht weiterführt, und nicht die
/// Box beim Erscheinen: derselbe Fehler zum zweiten Mal lässt die Box stehen,
/// gescrollt wurde inzwischen trotzdem wieder. Steht die Meldung schon im Bild
/// oder gibt es keine, passiert nichts.
void revealAuthMessage(GlobalKey message) {
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      final BuildContext? context = message.currentContext;
      if (context == null || !context.mounted) {
        return;
      }
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        ),
      );
    })
    ..scheduleFrame();
}
