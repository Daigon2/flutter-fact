import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';

/// Wendet die Schriftgröße aus dem Profil auf [child] an, P40.
///
/// Die PWA setzt `zoom: 1.15` auf ihre Lese-Bildschirme
/// (`styles.css:391-393`). Hier wird der Faktor auf die Schriftskalierung des
/// Systems **multipliziert**: wer am Telefon große Schrift eingestellt hat,
/// behält sie, und „Groß“ kommt obendrauf. Texte mit fester Größe
/// (`TextScaler.noScaling`, vor allem auf der Karte) bleiben unverändert.
///
/// Auf einem Tablet kommt [bigScreenTextFactor] dazu, ebenfalls obendrauf
/// (P143). Bewusst nur die Schrift und kein Zoom über alles: Knöpfe wachsen
/// mit ihrem Text, und jede Seite ist auf große Schrift geprüft. Ein Zoom
/// verschöbe dagegen alles, was über der Karte an einem Ort liegt.
class AppTextScale extends StatelessWidget {
  /// [size] kommt aus `textSizeProvider`.
  const AppTextScale({required this.size, required this.child, super.key});

  /// Die gewählte Schriftgröße.
  final TextSize size;

  /// Alles, was mitwächst.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // `MediaQuery` steht immer im Baum, auch bei „Normal“: käme er erst mit
    // der Umschaltung dazu, baute Flutter alles darunter neu auf, und jeder
    // Zustand der App wäre weg.
    final MediaQueryData media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: MultipliedTextScaler(
          base: media.textScaler,
          factor:
              size.factor * (isBigScreen(media.size) ? bigScreenTextFactor : 1),
        ),
      ),
      child: child,
    );
  }
}

/// [base] mal [factor].
///
/// Eigene Klasse statt `TextScaler.linear`, weil die Skalierung des Systems
/// seit Android 14 nicht linear ist: große Schrift wächst dort weniger als
/// kleine, und `linear` würfe diese Kurve weg.
@immutable
final class MultipliedTextScaler extends TextScaler {
  /// Erzeugt die zusammengesetzte Skalierung.
  const MultipliedTextScaler({required this.base, required this.factor});

  /// Die Skalierung des Systems.
  final TextScaler base;

  /// Der Faktor der App.
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // Der Vertrag von `TextScaler` verlangt den veralteten Wert noch.
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is MultipliedTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}
