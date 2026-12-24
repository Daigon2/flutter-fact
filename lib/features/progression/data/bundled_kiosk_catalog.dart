import 'package:fact_app/features/progression/domain/kiosk.dart';

/// Der Katalog für Gäste (P44b).
///
/// Ein Gast hat in der App keine Sitzung, und `get_kiosk` verlangt eine
/// (`signed-in session required`, auch für Gastkonten). Damit der Kiosk für
/// Gäste trotzdem zu sehen ist, steht hier, was die Migration
/// `20261219090000_kiosk_level_rewards` zum Verkauf stellt: die 28 aktiven
/// Teile, in der Reihenfolge von `get_kiosk` (Platz, Preis, Schlüssel). Ohne
/// Kennung, denn kaufen kann ein Gast nicht. Drei Level kommen aus
/// `20261223118000_kiosk_levels` (P144). `supabase_kiosk_repository_test`
/// vergleicht die Liste mit beiden Migrationen; ändert sich ein Preis dort,
/// wird der Test rot. Ein Preis, den jemand später ohne Migration ändert, fällt
/// nicht auf, kostet aber nichts: nach dem Anmelden zeigt die App den
/// Serverpreis, und gekauft wird nur zu dem (40001). Frage D30.
const KioskCatalog bundledGuestKioskCatalog = KioskCatalog(
  items: <KioskItem>[
    KioskItem(id: '', key: 'back_pack', slot: 'back', price: 400),
    KioskItem(
      id: '',
      key: 'coat_explorer',
      slot: 'coat',
      price: 2500,
      minLevel: 5,
    ),
    KioskItem(id: '', key: 'cover_linen', slot: 'cover', price: 300),
    KioskItem(id: '', key: 'cover_ink', slot: 'cover', price: 400),
    KioskItem(id: '', key: 'cover_leather', slot: 'cover', price: 1500),
    KioskItem(
      id: '',
      key: 'cover_gilded',
      slot: 'cover',
      price: 2000,
      minLevel: 5,
    ),
    KioskItem(id: '', key: 'eyes_sun', slot: 'eyes', price: 250),
    KioskItem(id: '', key: 'frame_ocean', slot: 'frame', price: 300),
    KioskItem(id: '', key: 'frame_simple', slot: 'frame', price: 300),
    KioskItem(id: '', key: 'head_cap_blue', slot: 'head', price: 150),
    KioskItem(id: '', key: 'head_cap_green', slot: 'head', price: 150),
    KioskItem(id: '', key: 'head_beanie', slot: 'head', price: 300),
    KioskItem(id: '', key: 'head_sunhat', slot: 'head', price: 300),
    KioskItem(id: '', key: 'neck_scarf_muc', slot: 'neck', price: 500),
    KioskItem(id: '', key: 'neck_scarf_rom', slot: 'neck', price: 500),
    KioskItem(id: '', key: 'shirt_forest', slot: 'shirt', price: 100),
    KioskItem(id: '', key: 'shirt_navy', slot: 'shirt', price: 100),
    KioskItem(id: '', key: 'shirt_berry', slot: 'shirt', price: 150),
    KioskItem(id: '', key: 'shirt_sun', slot: 'shirt', price: 150),
    KioskItem(id: '', key: 'shirt_night', slot: 'shirt', price: 300),
    KioskItem(id: '', key: 'shirt_gold', slot: 'shirt', price: 1500),
    KioskItem(id: '', key: 'sparkle_collect', slot: 'sparkle', price: 400),
    KioskItem(id: '', key: 'title_flaneur', slot: 'title', price: 150),
    KioskItem(id: '', key: 'title_spurnase', slot: 'title', price: 400),
    KioskItem(id: '', key: 'title_chronist', slot: 'title', price: 600),
    KioskItem(
      id: '',
      key: 'title_legende',
      slot: 'title',
      price: 2500,
      minLevel: 6,
    ),
    KioskItem(id: '', key: 'trail_dots', slot: 'trail', price: 600),
    KioskItem(
      id: '',
      key: 'trail_gold',
      slot: 'trail',
      price: 2000,
      minLevel: 5,
    ),
  ],
);
