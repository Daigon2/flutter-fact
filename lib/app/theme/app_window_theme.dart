import 'package:fact_app/core/theme/big_screen.dart';
import 'package:flutter/material.dart';

/// Was am Design von der Größe des Fensters abhängt, für [child] und alles
/// darunter.
///
/// Auf einem Tablet stehen kurze Meldungen (`SnackBar`) schmal in der Mitte,
/// statt über die ganze Breite zu gehen (E-849). Auf Handys ändert sich nichts.
class AppWindowTheme extends StatelessWidget {
  /// Erzeugt die Hülle.
  const AppWindowTheme({required this.child, super.key});

  /// Alles darunter.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    // `Theme` steht immer im Baum, sonst baute Flutter beim Teilen des
    // Bildschirms alles darunter neu auf.
    return Theme(
      data: isBigScreen(MediaQuery.sizeOf(context))
          ? theme.copyWith(
              snackBarTheme: const SnackBarThemeData(
                behavior: SnackBarBehavior.floating,
                width: narrowColumn,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
            )
          : theme,
      child: child,
    );
  }
}
