import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_top_glow.dart';
import 'package:flutter/material.dart';

/// Das Gerüst von Anmeldung, Registrierung und „Neues Passwort“: der Grund
/// mit dem Lichtkegel, darüber der scrollende Inhalt.
///
/// ## Der Grund reicht hinter die Leisten (P123)
///
/// Der Lichtkegel beginnt an der oberen Kante des Bildschirms und läuft hinter
/// der Statusleiste durch. Bis P123 saß eine `SafeArea` um den ganzen Stapel;
/// darüber stand ein Streifen ohne Lichtkegel, mit einer harten Kante. Der
/// Lichtkegel ist dafür um die Höhe der Statusleiste höher und endet an
/// derselben Stelle des Inhalts wie im Prototyp.
///
/// Der Inhalt bleibt unter der Statusleiste. Unten scrollt er hinter der
/// Gestenleiste durch, und der letzte Abstand ist um ihre Höhe größer.
class AuthPageFrame extends StatelessWidget {
  /// Erzeugt das Gerüst.
  const AuthPageFrame({
    required this.topInset,
    required this.bottomInset,
    required this.children,
    super.key,
  });

  /// `paddingTop` des Scroll-Containers.
  final double topInset;

  /// `paddingBottom` des Scroll-Containers.
  final double bottomInset;

  /// Die Abschnitte der Seite, über die volle Breite.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets bars = MediaQuery.paddingOf(context);
    final double side = sideRoom(MediaQuery.sizeOf(context).width);
    return Scaffold(
      backgroundColor: context.factColors.bg,
      body: Stack(
        children: <Widget>[
          // Der Lichtkegel liegt **außerhalb** des Scrollbereichs und bleibt
          // beim Scrollen stehen. In der Quelle wandert er mit nach oben;
          // sichtbar wird der Unterschied nur, wenn man weit scrollt.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: AuthTopGlow.height + bars.top,
            child: const AuthTopGlow(),
          ),
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                side,
                topInset,
                side,
                bottomInset + bars.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
