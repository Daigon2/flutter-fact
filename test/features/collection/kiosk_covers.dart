import 'package:fact_app/features/collection/application/library_kiosk_look.dart';

/// Die vier Einbände des Kiosks (`kiosk.jsx:62-65`), für die Kontrastproben
/// im Reisebuch (P44d).
///
/// Hier abgeschrieben, weil `collection` den Kiosk nicht sehen darf (Regel
/// 8). `kiosk_effects_composition_test.dart` hält die Liste gleich mit
/// `kioskLooks`: kommt ein Einband dazu oder ändert sich eine Farbe, wird
/// der Test dort rot, bevor eine ungeprüfte Farbe ins Buch kommt.
const List<(String, LibraryCover)> kioskCovers = <(String, LibraryCover)>[
  ('cover_linen', LibraryCover(from: '#D8CBB0', to: '#A8987A')),
  ('cover_ink', LibraryCover(from: '#1F2A44', to: '#0E1424')),
  ('cover_leather', LibraryCover(from: '#6B3F22', to: '#3D2312')),
  ('cover_gilded', LibraryCover(from: '#B8862B', to: '#6E4D12')),
];
