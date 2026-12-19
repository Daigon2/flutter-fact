import 'package:fact_app/app/kiosk/avatar_outfit_composition.dart';
import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Welche Kiosk-Teile die 3D-Figur trägt (P44c).
void main() {
  test('nichts angezogen ist nichts an der Figur', () {
    expect(avatarOutfitOfItems(const <String, String>{}), AvatarOutfit.none);
  });

  test('Hemd als Farbe, Kopf und Schal als Modell mit Farben', () {
    final AvatarOutfit outfit = avatarOutfitOfItems(const <String, String>{
      'shirt': 'shirt_navy',
      'head': 'head_straw',
      'neck': 'neck_scarf_rom',
      'coat': 'coat_explorer',
    });
    expect(outfit.shirt, 0x23395d);
    expect(
      outfit.pieces[AvatarOutfitSlot.head],
      // Der Strohhut ist ein Sonnenhut in anderer Farbe, `kiosk.jsx:46`.
      const AvatarOutfitPiece(AvatarOutfitModel.sunhat, 0xd9b45a),
    );
    expect(
      outfit.pieces[AvatarOutfitSlot.neck],
      const AvatarOutfitPiece(
        AvatarOutfitModel.scarf,
        0x8e1b1b,
        color2: 0xe0a82e,
      ),
    );
    expect(
      outfit.pieces[AvatarOutfitSlot.coat],
      const AvatarOutfitPiece(AvatarOutfitModel.coat, 0x6b4a2b),
    );
  });

  test('Spur, Einband, Rahmen und Unbekanntes tragen nichts', () {
    expect(
      avatarOutfitOfItems(const <String, String>{
        'trail': 'trail_gold',
        'cover': 'cover_ink',
        'frame': 'frame_ocean',
        'head': 'head_gibt_es_nicht',
      }),
      AvatarOutfit.none,
    );
  });

  test('ein Teil auf dem falschen Platz trägt die Figur nicht', () {
    expect(
      avatarOutfitOfItems(const <String, String>{'eyes': 'head_cap_blue'}),
      AvatarOutfit.none,
    );
  });

  test(
    'jedes Teil des Katalogs an der Figur hat ein Modell auf seinem Platz',
    () {
      // Ein Teil ohne Modell wäre gekauft und nirgends zu sehen, wie vor P44c.
      final List<KioskItem> figureItems = bundledGuestKioskCatalog.items
          .where((KioskItem item) => kioskFigureSlots.contains(item.slot))
          .toList();
      expect(figureItems, isNotEmpty);
      for (final KioskItem item in figureItems) {
        final AvatarOutfit outfit = avatarOutfitOfItems(<String, String>{
          item.slot: item.key,
        });
        if (item.slot == 'shirt') {
          expect(outfit.shirt, isNotNull, reason: item.key);
        } else {
          expect(
            outfit.pieces.values.single.model.slot.name,
            item.slot,
            reason: item.key,
          );
        }
      }
    },
  );
}
