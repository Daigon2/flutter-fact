import 'package:fact_app/core/theme/big_screen.dart';
import 'package:flutter/material.dart';

/// Was am Design von der Größe des Fensters abhängt, für [child] und alles
/// darunter.
///
/// Auf einem Tablet stehen kurze Meldungen (`SnackBar`) schmal in der Mitte,
/// statt über die ganze Breite zu gehen (E-849), und Dialoge stehen in der Mitte
/// des Bildschirms (E-878). Auf Handys ändert sich nichts.
class AppWindowTheme extends StatelessWidget {
  /// Erzeugt die Hülle.
  const AppWindowTheme({required this.child, super.key});

  /// Alles darunter.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final EdgeInsets edge = MediaQuery.paddingOf(context);
    // `Theme` steht immer im Baum, sonst baute Flutter beim Teilen des
    // Bildschirms alles darunter neu auf.
    return Theme(
      data: isBigScreen(MediaQuery.sizeOf(context))
          ? theme.copyWith(
              dialogTheme: theme.dialogTheme.copyWith(
                alignment: _ScreenCenter((edge.right - edge.left) / 2),
              ),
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

/// Die Mitte des Bildschirms statt der des freien Platzes.
///
/// Ein Dialog steht zwischen den Schutzrändern. Quer liegt die Kamera nur an
/// einer Seite, dort rückte er um [shift] aus der Mitte.
@immutable
class _ScreenCenter extends Alignment {
  const _ScreenCenter(this.shift) : super(0, 0);

  final double shift;

  /// [free] ist, was neben und über dem Dialog übrig bleibt.
  @override
  Offset alongOffset(Offset free) =>
      Offset((free.dx / 2 + shift).clamp(0, free.dx), free.dy / 2);

  @override
  bool operator ==(Object other) =>
      other is _ScreenCenter && other.shift == shift;

  @override
  int get hashCode => shift.hashCode;
}
