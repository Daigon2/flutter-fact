/// Übersetzt angezogene Kiosk-Teile in Kleidung der 3D-Figur, P44c.
///
/// Hier und nicht in einem Feature, aus demselben Grund wie die Fassung der
/// Figur (`avatarGenderProvider` in `bootstrap.dart`): die Teile gehören
/// `progression`, die Figur dem Karten-Host, und nur `lib/app/` sieht beide
/// (Regel 18). Der Kiosk bekommt die Figur für die Anprobe über denselben Weg
/// (`KioskRoute`).
library;

import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:flutter/painting.dart';

final Map<String, AvatarOutfitModel> _models = AvatarOutfitModel.values
    .asNameMap();

int _rgb(Color color) => color.toARGB32() & 0xFFFFFF;

/// Was die Figur trägt, wenn das Konto [itemsBySlot] angezogen hat
/// (Schlüssel des Teils je Platz, `KioskEquipment.itemsBySlot`).
///
/// Ein Teil ohne Aussehen im Bundle, ohne Modell oder auf einem Platz, der
/// nicht zu seinem Modell passt, fällt heraus: die Figur trägt dort ihren
/// Standard. Plätze, die nicht an der Figur sitzen (Spur, Einband, Rahmen),
/// sind ohne Modell und fallen damit ebenso heraus.
AvatarOutfit avatarOutfitOfItems(Map<String, String> itemsBySlot) {
  int? shirt;
  final Map<AvatarOutfitSlot, AvatarOutfitPiece> pieces =
      <AvatarOutfitSlot, AvatarOutfitPiece>{};
  for (final MapEntry<String, String> entry in itemsBySlot.entries) {
    final KioskLook? look = kioskLookOf(entry.value);
    final Color? color = look?.color;
    if (look == null || color == null) {
      continue;
    }
    if (entry.key == 'shirt') {
      shirt = _rgb(color);
      continue;
    }
    final AvatarOutfitModel? model = _models[look.model];
    if (model == null || model.slot.name != entry.key) {
      continue;
    }
    final Color? color2 = look.color2;
    pieces[model.slot] = AvatarOutfitPiece(
      model,
      _rgb(color),
      color2: color2 == null ? null : _rgb(color2),
    );
  }
  return AvatarOutfit(shirt: shirt, pieces: pieces);
}
