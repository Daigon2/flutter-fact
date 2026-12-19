import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:flutter/material.dart';

/// Ein gekaufter Sticker als runder Aufkleber (P44d).
///
/// Groß auf dem Deckel (48 Pixel, Rand 3, abwechselnd um 8 Grad gedreht,
/// `screen-wallet.jsx:466-478`), klein auf dem Buchrücken (24 Pixel, Rand 2,
/// `:1018-1026`). Auf dem Deckel trägt er seinen Namen für Hilfstechnik
/// (`role="img"`), auf dem Rücken nicht: der Rücken liest seinen Satz als
/// Ganzes vor.
class LibraryStickerBadge extends StatelessWidget {
  /// Der große Aufkleber auf dem Deckel, der [index]-te von links.
  const LibraryStickerBadge.cover(
    this.sticker, {
    required this.index,
    super.key,
  }) : size = 48,
       border = 3,
       shadow = libraryStickerShadow,
       announced = true;

  /// Der kleine Aufkleber auf dem Buchrücken.
  const LibraryStickerBadge.spine(this.sticker, {super.key})
    : index = 0,
      size = 24,
      border = 2,
      shadow = librarySpineStickerShadow,
      announced = false;

  /// Der Sticker.
  final LibrarySticker sticker;

  /// Stelle unter den Stickern des Bands, bestimmt die Drehung.
  final int index;

  /// Durchmesser.
  final double size;

  /// Breite des weißen Rands.
  final double border;

  /// Schlagschatten.
  final BoxShadow shadow;

  /// Ob der Name vorgelesen wird.
  final bool announced;

  @override
  Widget build(BuildContext context) {
    final Widget badge = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: libraryStickerFill,
        shape: BoxShape.circle,
        border: Border.all(color: libraryStickerBorder, width: border),
        boxShadow: <BoxShadow>[shadow],
      ),
      child: Text(
        sticker.glyph,
        style: TextStyle(
          fontSize: size / 2,
          height: 1,
          // Ein Emoji malt seine eigenen Farben; die Schriftfarbe zählt nur,
          // wenn das Gerät das Zeichen nicht kennt.
          color: FactColors.light.ink,
        ),
      ),
    );
    if (!announced) {
      return ExcludeSemantics(child: badge);
    }
    return Semantics(
      label: sticker.label,
      image: true,
      excludeSemantics: true,
      child: Transform.rotate(
        angle: (index.isOdd ? 8 : -8) * math.pi / 180,
        child: badge,
      ),
    );
  }
}
