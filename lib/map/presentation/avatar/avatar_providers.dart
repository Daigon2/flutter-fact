/// Die Naht, über die der Nutzermarker seine Figur bekommt.
///
/// ## Warum es diese Naht gibt, und sie ist keine Bequemlichkeit
///
/// **Ein `WebViewController` entsteht in keinem Widget-Test.** Er braucht die
/// Plattform-Umsetzung von `webview_flutter`, und die gibt es im Test nicht;
/// der Aufruf wirft. Stünde `AvatarView` fest im Baum des Kartenbildschirms,
/// wäre damit **jeder** Test dieses Bildschirms rot, und das sind nicht wenige.
///
/// Derselbe Grund und dieselbe Bauform wie bei `MapProjectionDriver` und
/// `MapCameraDriver`: was ohne Gerät nicht entstehen kann, kommt über einen
/// Provider herein, und der Test setzt etwas anderes ein.
///
/// **Und es ist mehr als eine Testhilfe.** Der Nutzermarker ist damit ohne
/// WebView prüfbar: seine Lage, sein Verschwinden ohne Ortung, sein Pulsring
/// und die Animation, die er weitergibt. Das ist alles, was er entscheidet.
library;

import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:fact_app/map/presentation/avatar/avatar_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die Figur in einem Bildaufbau zeigen soll.
///
/// Ein Wertobjekt statt einer wachsenden Liste von Parametern: P30 brachte
/// den Jubel, P31 Drehung und Aufnäher, und jeder davon hätte jeden Bauplan
/// im Test gebrochen.
@immutable
final class AvatarFigure {
  /// Erzeugt den Stand der Figur.
  const AvatarFigure({
    required this.animation,
    this.cheers = 0,
    this.yawDegrees = 0,
    this.patchColors = const <int>[],
    this.gender = AvatarGender.male,
    this.outfit = AvatarOutfit.none,
  });

  /// Was die Figur tut.
  final AvatarAnimation animation;

  /// Wie oft sie bisher jubeln sollte (P30).
  final int cheers;

  /// Wie weit sie gedreht ist, in ganzen Grad (P31b).
  final int yawDegrees;

  /// Die Farben der Stadt-Aufnäher, `0xRRGGBB` (P31).
  final List<int> patchColors;

  /// Welche Fassung läuft (P60, E-84), aus [avatarGenderProvider].
  final AvatarGender gender;

  /// Was die Figur trägt (P44c), aus [avatarOutfitProvider].
  final AvatarOutfit outfit;

  @override
  bool operator ==(Object other) =>
      other is AvatarFigure &&
      other.animation == animation &&
      other.cheers == cheers &&
      other.yawDegrees == yawDegrees &&
      other.gender == gender &&
      other.outfit == outfit &&
      listEquals(other.patchColors, patchColors);

  @override
  int get hashCode => Object.hash(
    animation,
    cheers,
    yawDegrees,
    gender,
    outfit,
    Object.hashAll(patchColors),
  );

  @override
  String toString() =>
      'AvatarFigure(${animation.jsName}, cheers: $cheers, '
      'yaw: $yawDegrees, patches: $patchColors, ${gender.jsName}, $outfit)';
}

/// Baut die Figur für [figure].
typedef AvatarFigureBuilder = Widget Function(AvatarFigure figure);

/// Wer die Figur baut.
///
/// In der App [AvatarView], im Test etwas, das sich zeichnen lässt.
final Provider<AvatarFigureBuilder> avatarFigureBuilderProvider =
    Provider<AvatarFigureBuilder>(
      (ref) =>
          (AvatarFigure figure) => AvatarView(
            animation: figure.animation,
            cheers: figure.cheers,
            yawDegrees: figure.yawDegrees,
            patchColors: figure.patchColors,
            gender: figure.gender,
            outfit: figure.outfit,
          ),
    );

/// Welche Fassung der Figur läuft, P60.
///
/// Die Wahl gehört `settings` (`figureChoiceProvider`), und der Karten-Host
/// sieht kein Feature (Regel 18). Deshalb steht hier nur die Vorgabe der
/// Figur selbst, `male`; `productionOverrides` in `lib/app/bootstrap.dart`
/// verbindet den Provider mit der Einstellung.
///
/// Ein Wechsel kommt als neues [AvatarFigure] bei `AvatarView` an, und
/// `avatarScriptsToSend` setzt die Szene genau einmal neu auf.
final Provider<AvatarGender> avatarGenderProvider = Provider<AvatarGender>(
  (ref) => AvatarGender.male,
);

/// Was die Figur trägt, P44c.
///
/// Dieselbe Naht wie [avatarGenderProvider]: die angezogenen Teile gehören
/// `progression`, und der Karten-Host sieht kein Feature (Regel 18). Hier
/// steht die Vorgabe der Figur, nichts angezogen; `productionOverrides` in
/// `lib/app/bootstrap.dart` verbindet den Provider mit der Auswahl des
/// Kontos.
final Provider<AvatarOutfit> avatarOutfitProvider = Provider<AvatarOutfit>(
  (ref) => AvatarOutfit.none,
);
