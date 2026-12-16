import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Schließt die Anmeldung und zeigt wieder den Ort, von dem sie geöffnet wurde
/// (P40).
///
/// Wartet dafür ein Bild ab. Die neue Sitzung löst in `app_router.dart` ein
/// `router.refresh()` aus, und das liest die zuletzt gemeldete Adresse, also
/// noch die Anmeldung. Ein `pop` im selben Bild würde damit rückgängig gemacht:
/// der Nutzer wäre angemeldet und stünde trotzdem weiter vor dem Formular.
Future<void> returnToOrigin(BuildContext context) async {
  await WidgetsBinding.instance.endOfFrame;
  if (context.mounted && context.canPop()) {
    context.pop();
  }
}
