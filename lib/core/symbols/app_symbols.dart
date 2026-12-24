/// Alle eigenen Zeichen der App (P140), freigegeben von Janek am 24.12.2026.
///
/// Nur Daten, kein Pinsel. Raster, Stil und wie man ein Zeichen ergänzt, steht
/// in `docs/rebuild/p140-symbole.md`.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';

/// Die Zeichen, benannt nach dem Motiv.
abstract final class AppSymbols {
  /// Ionische Säule: Historisch.
  static const AppSymbol column = AppSymbol('column', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.3 6.8A3.3 3.3 0 1 1 8.9 6.8A3.3 3.3 0 1 1 2.3 6.8ZM4.4 6.8A1.2 1.2 0 1 1 6.8 6.8A1.2 1.2 0 1 1 4.4 6.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M15.1 6.8A3.3 3.3 0 1 1 21.7 6.8A3.3 3.3 0 1 1 15.1 6.8ZM17.2 6.8A1.2 1.2 0 1 1 19.6 6.8A1.2 1.2 0 1 1 17.2 6.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.4 3.5A1 1 0 0 1 5.4 2.5L18.6 2.5A1 1 0 0 1 19.6 3.5L19.6 4.5A1 1 0 0 1 18.6 5.5L5.4 5.5A1 1 0 0 1 4.4 4.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M7.4 5.1A0.1 0.1 0 0 1 7.5 5L16.5 5A0.1 0.1 0 0 1 16.6 5.1L16.6 7.9A0.1 0.1 0 0 1 16.5 8L7.5 8A0.1 0.1 0 0 1 7.4 7.9Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M7.4 7.1A0.1 0.1 0 0 1 7.5 7L9.6 7A0.1 0.1 0 0 1 9.7 7.1L9.7 18.5A0.1 0.1 0 0 1 9.6 18.6L7.5 18.6A0.1 0.1 0 0 1 7.4 18.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.85 7.1A0.1 0.1 0 0 1 10.95 7L13.05 7A0.1 0.1 0 0 1 13.15 7.1L13.15 18.5A0.1 0.1 0 0 1 13.05 18.6L10.95 18.6A0.1 0.1 0 0 1 10.85 18.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M14.3 7.1A0.1 0.1 0 0 1 14.4 7L16.5 7A0.1 0.1 0 0 1 16.6 7.1L16.6 18.5A0.1 0.1 0 0 1 16.5 18.6L14.4 18.6A0.1 0.1 0 0 1 14.3 18.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.4 19.5A1 1 0 0 1 5.4 18.5L18.6 18.5A1 1 0 0 1 19.6 19.5L19.6 20.5A1 1 0 0 1 18.6 21.5L5.4 21.5A1 1 0 0 1 4.4 20.5Z',
    ),
  ]);

  /// Drachenkopf: Mythos.
  static const AppSymbol dragon = AppSymbol('dragon', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M13.01 6.71A0.1 0.1 0 0 1 13.11 6.6L20.83 6.6A0.7 0.7 0 0 1 21.35 7.77L19.15 10.21A0.5 0.5 0 0 0 19.2 10.93L21.75 13.06A0.7 0.7 0 0 1 21.75 14.14L19.16 16.3A0.5 0.5 0 0 0 19.08 16.98L20.9 19.45A0.7 0.7 0 0 1 20.42 20.55L14.11 21.39A0.1 0.1 0 0 1 13.99 21.29Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.07 21.8A0.8 0.8 0 0 1 9.3 20.78L9.87 18.82A1.4 1.4 0 0 0 8.5 17.03L4.65 17.09A1 1 0 0 1 3.68 16.38L3.36 15.34A0.8 0.8 0 0 1 3.96 14.32L6.52 13.79A0.48 0.48 0 0 0 6.46 12.84L3.03 12.58A1 1 0 0 1 2.11 11.48L2.33 9.36A1.6 1.6 0 0 1 4.06 7.93L6.55 8.14A1.6 1.6 0 0 0 7.7 7.79L10.48 5.5A1.2 1.2 0 0 1 10.74 5.34L16.72 2.57A0.7 0.7 0 0 1 17.63 3.53L15.99 6.65A1 1 0 0 0 15.91 7.38L17.13 11.75A3 3 0 0 1 17.23 12.26L18.11 20.92A0.8 0.8 0 0 1 17.31 21.8ZM10.14 10.19A0.5 0.5 0 0 1 10.18 9.28L12.36 8.35A0.6 0.6 0 0 1 13.18 9.01L12.9 10.45A0.8 0.8 0 0 1 11.75 11.01Z',
    ),
  ]);

  /// Lachen, der Ballon ist das Gesicht: Fun-Fact.
  static const AppSymbol laugh = AppSymbol('laugh', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M3.9 8.8C4.4 6.6 5.3 5.5 6.7 5.5S9 6.6 9.5 8.8',
      2.4,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M14.5 8.8C15 6.6 15.9 5.5 17.3 5.5S19.6 6.6 20.1 8.8',
      2.4,
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.6 12.4H19.4C20.2 12.4 20.7 13 20.6 13.7C19.9 17.9 16.4 20.8 12 20.8S4.1 17.9 3.4 13.7C3.3 13 3.8 12.4 4.6 12.4Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M12 16.2C14.4 16.2 16.2 17.2 17.3 18.8C15.9 20.1 14.1 20.8 12 20.8S8.1 20.1 6.7 18.8C7.8 17.2 9.6 16.2 12 16.2Z',
    ),
  ]);

  /// Faltkarte: Geografie.
  static const AppSymbol foldedMap = AppSymbol('foldedMap', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.4 7.44A1.2 1.2 0 0 1 3.06 6.37L7.28 4.26A0.5 0.5 0 0 1 8 4.71L8 17.19A0.5 0.5 0 0 1 7.72 17.64L4.14 19.43A1.2 1.2 0 0 1 2.4 18.36Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.4 4.71A0.5 0.5 0 0 1 10.12 4.26L14.32 6.36A0.5 0.5 0 0 1 14.6 6.81L14.6 19.29A0.5 0.5 0 0 1 13.88 19.74L9.68 17.64A0.5 0.5 0 0 1 9.4 17.19Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M16 6.81A0.5 0.5 0 0 1 16.28 6.36L19.86 4.57A1.2 1.2 0 0 1 21.6 5.64L21.6 16.56A1.2 1.2 0 0 1 20.94 17.63L16.72 19.74A0.5 0.5 0 0 1 16 19.29Z',
    ),
  ]);

  /// Tor mit drei Bögen: Architektur.
  static const AppSymbol gate = AppSymbol('gate', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M6.2 3.6A1 1 0 0 1 7.2 2.6L16.8 2.6A1 1 0 0 1 17.8 3.6L17.8 6.6A1 1 0 0 1 16.8 7.6L7.2 7.6A1 1 0 0 1 6.2 6.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2 7.6A1 1 0 0 1 3 6.6L21 6.6A1 1 0 0 1 22 7.6L22 8.6A1 1 0 0 1 21 9.6L3 9.6A1 1 0 0 1 2 8.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.9 9.1A0.1 0.1 0 0 1 3 9L21 9A0.1 0.1 0 0 1 21.1 9.1L21.1 20.6A0.8 0.8 0 0 1 20.3 21.4L3.7 21.4A0.8 0.8 0 0 1 2.9 20.6ZM9.1 21.4V15.5A2.9 2.9 0 0 1 14.9 15.5V21.4ZM5 21.4V16.75A1.15 1.15 0 0 1 7.3 16.75V21.4ZM16.7 21.4V16.75A1.15 1.15 0 0 1 19 16.75V21.4Z',
    ),
  ]);

  /// Junger Trieb: Natur.
  static const AppSymbol sprout = AppSymbol('sprout', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12.6 12.8C6.6 13.2 2.7 9.8 2.4 3.9C2.4 3.2 2.9 2.7 3.6 2.7C9.5 2.9 13 6.7 12.6 12.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M13.3 17.4C13.1 12 16 8.9 20.7 8.6C21.3 8.6 21.7 9 21.7 9.6C21.5 14.6 18.5 17.5 13.3 17.4Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M8.5 8.4C10.9 11 12 14.2 12 20.7', 2.4),
  ]);

  /// Dampfende Schüssel: Kulinarik.
  static const AppSymbol bowl = AppSymbol('bowl', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M3.5 11.8H20.5C21.3 11.8 21.8 12.4 21.7 13.1C21.2 16.2 19.2 18.7 16.4 19.9V20.2C16.4 21 15.8 21.6 15 21.6H9C8.2 21.6 7.6 21 7.6 20.2V19.9C4.8 18.7 2.8 16.2 2.3 13.1C2.2 12.4 2.7 11.8 3.5 11.8Z',
    ),
    SymbolPart.line(SymbolTone.light, 'M8.9 8.8C7.2 6.6 10.6 5.3 8.9 3.1', 2.4),
    SymbolPart.line(
      SymbolTone.light,
      'M15.1 8.8C13.4 6.6 16.8 5.3 15.1 3.1',
      2.4,
    ),
  ]);

  /// Büste im Profil: Persönlichkeiten.
  static const AppSymbol bust = AppSymbol('bust', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M11.2 1.9C14.3 1.9 16.1 3.6 16.3 6.1L17.7 8.2C18 8.7 17.7 9.1 17.2 9.2L16.5 9.3L16.3 11.1C16.2 12 15.6 12.4 14.8 12.3L13.8 12.2V13.4C16.5 13.7 18.6 14.6 19.3 16C19.7 16.7 19.3 17.3 18.6 17.4C16.2 17.6 14.7 18 14.2 19.2H9.8C9.3 18 7.8 17.6 5.4 17.4C4.7 17.3 4.3 16.7 4.7 16C5.4 14.7 7 13.9 9 13.5V11.5C7.2 10.6 6 9 6 6.9C6 4 8.2 1.9 11.2 1.9Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M6.2 20A1 1 0 0 1 7.2 19L16.8 19A1 1 0 0 1 17.8 20L17.8 20.9A1 1 0 0 1 16.8 21.9L7.2 21.9A1 1 0 0 1 6.2 20.9Z',
    ),
  ]);

  /// Geteilte Theatermaske: Kunst & Kultur.
  static const AppSymbol mask = AppSymbol('mask', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12 3.8C9.2 3.8 6.4 3.3 4.2 2.5C3.5 2.3 2.9 2.7 2.9 3.4V11.4C2.9 16.3 6.4 20 12 21.8ZM5.2 9.8C6 8.6 8.5 8.6 9.3 9.8C8.5 11.3 6 11.3 5.2 9.8ZM12 17.4C9.3 17.4 7 16 6.4 13.7H12Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M12 3.8C14.8 3.8 17.6 3.3 19.8 2.5C20.5 2.3 21.1 2.7 21.1 3.4V11.4C21.1 16.3 17.6 20 12 21.8ZM18.8 9.8C18 8.6 15.5 8.6 14.7 9.8C15.5 11.3 18 11.3 18.8 9.8ZM12 17.4C14.7 17.4 17 16 17.6 13.7H12Z',
    ),
  ]);

  /// Fingerabdruck: Dunkel & Kriminell.
  static const AppSymbol fingerprint = AppSymbol('fingerprint', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5.4 5.1A11.1 11.1 0 0 1 18.6 5.1', 2.1),
    SymbolPart.line(
      SymbolTone.main,
      'M3.5 17.2C4.1 16.1 4.4 15.1 4.4 14A7.6 7.6 0 0 1 15.6 7.3',
      2.1,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M18.8 10.6C19.3 11.6 19.6 12.8 19.6 14C19.6 15.9 19.4 17.6 18.8 19.2',
      2.1,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M6.4 20.4C7.6 18.6 8.2 16.5 8.2 14.1A3.8 3.8 0 0 1 15.8 14.1C15.8 16.8 15.2 19.2 14.1 21.2',
      2.1,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M12 14.2C12 16.9 11.4 19.2 10.3 21.1',
      2.1,
    ),
  ]);

  /// Kerze im Spitzbogen: Kirche & Glaube.
  static const AppSymbol candle = AppSymbol('candle', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M12.5 2.2C17 4.6 20.3 8 20.3 12.6V20.6C20.3 21.2 19.9 21.6 19.3 21.6H4.7C4.1 21.6 3.7 21.2 3.7 20.6V12.6C3.7 8 7 4.6 11.5 2.2C11.8 2 12.2 2 12.5 2.2ZM12 5C15.6 7.2 17.8 9.7 17.8 12.8V19.1H6.2V12.8C6.2 9.7 8.4 7.2 12 5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M12 6C14.2 8.4 15 9.6 15 10.7A3 3 0 0 1 9 10.7C9 9.6 9.8 8.4 12 6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.9 15.9A0.9 0.9 0 0 1 9.8 15L14.2 15A0.9 0.9 0 0 1 15.1 15.9L15.1 21.6L8.9 21.6Z',
    ),
  ]);

  /// Häuser und Sonne: Stadt heute.
  static const AppSymbol houses = AppSymbol('houses', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M13.8 6.3A3.5 3.5 0 1 1 20.8 6.3A3.5 3.5 0 1 1 13.8 6.3Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.9 5.84A1.1 1.1 0 0 1 3.72 4.78L10.12 3.07A1.1 1.1 0 0 1 11.5 4.13L11.5 21.5A0.1 0.1 0 0 1 11.4 21.6L3.9 21.6A1 1 0 0 1 2.9 20.6ZM5.9 8.9A0.5 0.5 0 0 1 6.4 8.4L8 8.4A0.5 0.5 0 0 1 8.5 8.9L8.5 10.9A0.5 0.5 0 0 1 8 11.4L6.4 11.4A0.5 0.5 0 0 1 5.9 10.9ZM5.9 14.2A0.5 0.5 0 0 1 6.4 13.7L8 13.7A0.5 0.5 0 0 1 8.5 14.2L8.5 16.2A0.5 0.5 0 0 1 8 16.7L6.4 16.7A0.5 0.5 0 0 1 5.9 16.2Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M13 11.8A0.1 0.1 0 0 1 13.1 11.7L20 11.7A1.1 1.1 0 0 1 21.1 12.8L21.1 20.6A1 1 0 0 1 20.1 21.6L13.1 21.6A0.1 0.1 0 0 1 13 21.5ZM15.7 15.1A0.5 0.5 0 0 1 16.2 14.6L17.9 14.6A0.5 0.5 0 0 1 18.4 15.1L18.4 17.1A0.5 0.5 0 0 1 17.9 17.6L16.2 17.6A0.5 0.5 0 0 1 15.7 17.1Z',
    ),
  ]);

  /// Wegweiser: Weitere, auch jede Kategorie, die diese App nicht kennt.
  static const AppSymbol signpost = AppSymbol('signpost', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M10.7 3.2A1.2 1.2 0 0 1 11.9 2L12.1 2A1.2 1.2 0 0 1 13.3 3.2L13.3 20.8A1.2 1.2 0 0 1 12.1 22L11.9 22A1.2 1.2 0 0 1 10.7 20.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4 4.8A1 1 0 0 1 5 3.8L16.44 3.8A1 1 0 0 1 17.08 4.03L19.96 6.41A0.9 0.9 0 0 1 19.96 7.79L17.08 10.17A1 1 0 0 1 16.44 10.4L5 10.4A1 1 0 0 1 4 9.4Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M20 12.9A1 1 0 0 0 19 11.9L7.53 11.9A1 1 0 0 0 6.93 12.1L4.16 14.18A0.9 0.9 0 0 0 4.16 15.62L6.93 17.7A1 1 0 0 0 7.53 17.9L19 17.9A1 1 0 0 0 20 16.9Z',
    ),
  ]);

  /// Vorlesen.
  static const AppSymbol headphones = AppSymbol('headphones', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M4.9 14V12A7.1 7.1 0 0 1 19.1 12V14',
      2.4,
    ),
    SymbolPart(
      SymbolTone.light,
      'M2.6 14.8A2.2 2.2 0 0 1 4.8 12.6L5.8 12.6A2.2 2.2 0 0 1 8 14.8L8 19A2.2 2.2 0 0 1 5.8 21.2L4.8 21.2A2.2 2.2 0 0 1 2.6 19Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M16 14.8A2.2 2.2 0 0 1 18.2 12.6L19.2 12.6A2.2 2.2 0 0 1 21.4 14.8L21.4 19A2.2 2.2 0 0 1 19.2 21.2L18.2 21.2A2.2 2.2 0 0 1 16 19Z',
    ),
  ]);

  /// Rätsel.
  static const AppSymbol puzzlePiece = AppSymbol('puzzlePiece', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4.4 7.6H7.3A2.9 2.9 0 1 1 12.5 7.6H15.3C16.1 7.6 16.7 8.2 16.7 9V11.6A2.9 2.9 0 1 1 16.7 16.8V19.8C16.7 20.6 16.1 21.2 15.3 21.2H12.4A2.5 2.5 0 1 0 7.4 21.2H4.4C3.6 21.2 3 20.6 3 19.8V9C3 8.2 3.6 7.6 4.4 7.6Z',
    ),
  ]);

  /// Tipp.
  static const AppSymbol lightBulb = AppSymbol('lightBulb', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12 2A7.2 7.2 0 0 1 16.5 14.8C15.7 15.5 15.3 16.2 15.2 17H8.8C8.7 16.2 8.3 15.5 7.5 14.8A7.2 7.2 0 0 1 12 2ZM12 4.5A4.7 4.7 0 0 1 14.9 12.9C14 13.6 13.5 14.2 13.2 14.9H10.8C10.5 14.2 10 13.6 9.1 12.9A4.7 4.7 0 0 1 12 4.5Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M12 4.5A4.7 4.7 0 0 1 14.9 12.9C14 13.6 13.5 14.2 13.2 14.9H10.8C10.5 14.2 10 13.6 9.1 12.9A4.7 4.7 0 0 1 12 4.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.8 19A0.6 0.6 0 0 1 9.4 18.4L14.6 18.4A0.6 0.6 0 0 1 15.2 19L15.2 20.2A1.7 1.7 0 0 1 13.5 21.9L10.5 21.9A1.7 1.7 0 0 1 8.8 20.2Z',
    ),
  ]);

  /// Schnitzeljagd.
  static const AppSymbol target = AppSymbol('target', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M14.2 5.2A8.3 8.3 0 1 0 18.8 9.8', 2.5),
    SymbolPart(SymbolTone.main, 'M8 13A3 3 0 1 1 14 13A3 3 0 1 1 8 13Z'),
    SymbolPart.line(SymbolTone.light, 'M11.2 12.8L18 6', 2.2),
    SymbolPart(
      SymbolTone.light,
      'M16.66 4.93A0.4 0.4 0 0 1 16.77 4.53L18.7 2.6A0.5 0.5 0 0 1 19.53 2.82L19.84 3.89A0.4 0.4 0 0 0 20.11 4.16L21.18 4.47A0.5 0.5 0 0 1 21.4 5.3L19.47 7.23A0.4 0.4 0 0 1 19.07 7.34L17.36 6.85A0.3 0.3 0 0 1 17.15 6.64Z',
    ),
  ]);

  /// Münze. Fertig gemalt liefert sie `AppCoin`.
  static const AppSymbol coin = AppSymbol('coin', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M2.2 12A9.8 9.8 0 1 1 21.8 12A9.8 9.8 0 1 1 2.2 12Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.38 7.07A1.2 1.2 0 0 1 11.58 5.8L12.42 5.8A1.2 1.2 0 0 1 13.62 7.07L13.26 12.86A1 1 0 0 1 12.26 13.8L11.74 13.8A1 1 0 0 1 10.74 12.86Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.25 16.9A1.75 1.75 0 1 1 13.75 16.9A1.75 1.75 0 1 1 10.25 16.9Z',
    ),
  ]);

  /// Entfernung.
  static const AppSymbol route = AppSymbol('route', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2 18.6A2.9 2.9 0 1 1 7.8 18.6A2.9 2.9 0 1 1 2 18.6Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M10.2 18.6H13.8A3 3 0 0 0 16.7 16.7',
      2.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M16.8 2A5.1 5.1 0 0 1 21.9 7.1C21.9 10.1 19.4 12.5 17.6 14C17.1 14.4 16.5 14.4 16 14C14.2 12.5 11.7 10.1 11.7 7.1A5.1 5.1 0 0 1 16.8 2ZM14.9 7.1A1.9 1.9 0 1 1 18.7 7.1A1.9 1.9 0 1 1 14.9 7.1Z',
    ),
  ]);

  /// Ort.
  static const AppSymbol pin = AppSymbol('pin', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M5.6 19.7A6.4 2.2 0 1 1 18.4 19.7A6.4 2.2 0 1 1 5.6 19.7Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M12 1.9A7 7 0 0 1 19 8.9C19 13.1 15.3 16.9 12.9 19C12.4 19.5 11.6 19.5 11.1 19C8.7 16.9 5 13.1 5 8.9A7 7 0 0 1 12 1.9ZM9.3 8.9A2.7 2.7 0 1 1 14.7 8.9A2.7 2.7 0 1 1 9.3 8.9Z',
    ),
  ]);

  /// Platz in der Rangliste.
  static const AppSymbol trophy = AppSymbol('trophy', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M6.6 5.6H3.6C3.7 8.8 4.9 10.7 7.4 11.2M17.4 5.6H20.4C20.3 8.8 19.1 10.7 16.6 11.2',
      2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M7.3 2.4H16.7C17.3 2.4 17.7 2.8 17.7 3.4V8.7A5.7 5.7 0 0 1 13.2 14.2V18H10.8V14.2A5.7 5.7 0 0 1 6.3 8.7V3.4C6.3 2.8 6.7 2.4 7.3 2.4ZM8.6 4.6V8.7A3.4 3.4 0 0 0 15.4 8.7V4.6Z',
    ),
    SymbolPart(SymbolTone.light, 'M8.6 4.6V8.7A3.4 3.4 0 0 0 15.4 8.7V4.6Z'),
    SymbolPart(
      SymbolTone.main,
      'M7 19A1 1 0 0 1 8 18L16 18A1 1 0 0 1 17 19L17 20.6A1 1 0 0 1 16 21.6L8 21.6A1 1 0 0 1 7 20.6Z',
    ),
  ]);

  /// Medaille, mit Band im dritten Ton.
  static const AppSymbol medal = AppSymbol('medal', <SymbolPart>[
    SymbolPart(
      SymbolTone.third,
      'M5.28 3.36A0.8 0.8 0 0 1 5.99 2.2L9.3 2.2A0.5 0.5 0 0 1 9.74 2.47L12.43 7.67A0.4 0.4 0 0 1 12.29 8.2L9.17 10.16A0.4 0.4 0 0 1 8.6 10Z',
    ),
    SymbolPart(
      SymbolTone.third,
      'M18.72 3.36A0.8 0.8 0 0 0 18.01 2.2L14.7 2.2A0.5 0.5 0 0 0 14.26 2.47L11.57 7.67A0.4 0.4 0 0 0 11.71 8.2L14.83 10.16A0.4 0.4 0 0 0 15.4 10Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M5.1 15A6.9 6.9 0 1 1 18.9 15A6.9 6.9 0 1 1 5.1 15ZM7.1 15A4.9 4.9 0 1 1 16.9 15A4.9 4.9 0 1 1 7.1 15Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7.1 15A4.9 4.9 0 1 1 16.9 15A4.9 4.9 0 1 1 7.1 15Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.64 12.41A0.4 0.4 0 0 1 12.36 12.41L12.91 13.62A0.4 0.4 0 0 0 13.23 13.85L14.54 13.99A0.4 0.4 0 0 1 14.76 14.69L13.79 15.57A0.4 0.4 0 0 0 13.66 15.95L13.93 17.24A0.4 0.4 0 0 1 13.34 17.67L12.2 17.01A0.4 0.4 0 0 0 11.8 17.01L10.66 17.67A0.4 0.4 0 0 1 10.07 17.24L10.34 15.95A0.4 0.4 0 0 0 10.21 15.57L9.24 14.69A0.4 0.4 0 0 1 9.46 13.99L10.77 13.85A0.4 0.4 0 0 0 11.09 13.62Z',
    ),
  ]);

  /// Tage in Folge.
  static const AppSymbol flame = AppSymbol('flame', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12.9 2.1C13.3 5.9 19.4 8.3 19.4 14.2A7.4 7.4 0 0 1 4.6 14.2C4.6 11.7 5.7 9.8 7.2 8.3C7.6 7.9 8.2 8.1 8.3 8.7C8.5 9.7 8.9 10.4 9.5 10.8C9.8 7.3 10.5 4.3 12 2C12.3 1.6 12.8 1.7 12.9 2.1Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M12.5 13C12.7 14.5 15.3 15.4 15.3 17.9A3.3 3.3 0 0 1 8.7 17.9C8.7 15.7 10.7 14.9 11.7 12.9C11.9 12.5 12.4 12.6 12.5 13Z',
    ),
  ]);

  /// Kiosk.
  static const AppSymbol shop = AppSymbol('shop', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4 11.1A0.1 0.1 0 0 1 4.1 11L19.9 11A0.1 0.1 0 0 1 20 11.1L20 20.6A1 1 0 0 1 19 21.6L5 21.6A1 1 0 0 1 4 20.6ZM6.6 13.1A0.5 0.5 0 0 1 7.1 12.6L16.9 12.6A0.5 0.5 0 0 1 17.4 13.1L17.4 16.5A0.5 0.5 0 0 1 16.9 17L7.1 17A0.5 0.5 0 0 1 6.6 16.5Z',
    ),
    SymbolPart(SymbolTone.main, 'M3.7 2.8H7.2V9.7A2.6 2.6 0 0 1 2 9.7V8.6Z'),
    SymbolPart(SymbolTone.light, 'M7.2 2.8H12V9.7A2.4 2.4 0 0 1 7.2 9.7Z'),
    SymbolPart(SymbolTone.main, 'M12 2.8H16.8V9.7A2.4 2.4 0 0 1 12 9.7Z'),
    SymbolPart(
      SymbolTone.light,
      'M16.8 2.8H20.3L22 8.6V9.7A2.6 2.6 0 0 1 16.8 9.7Z',
    ),
  ]);

  /// Stadt.
  static const AppSymbol city = AppSymbol('city', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M2.2 12.73A0.8 0.8 0 0 1 2.43 12.17L4.63 9.97A0.8 0.8 0 0 1 5.77 9.97L8.11 12.31A0.3 0.3 0 0 1 8.2 12.52L8.2 21.5A0.1 0.1 0 0 1 8.1 21.6L3.2 21.6A1 1 0 0 1 2.2 20.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.2 6.91A0.8 0.8 0 0 1 8.41 6.37L11.33 3.14A0.9 0.9 0 0 1 12.67 3.14L15.59 6.37A0.8 0.8 0 0 1 15.8 6.91L15.8 21.5A0.1 0.1 0 0 1 15.7 21.6L8.3 21.6A0.1 0.1 0 0 1 8.2 21.5ZM10.7 8.7A0.5 0.5 0 0 1 11.2 8.2L12.8 8.2A0.5 0.5 0 0 1 13.3 8.7L13.3 10.5A0.5 0.5 0 0 1 12.8 11L11.2 11A0.5 0.5 0 0 1 10.7 10.5ZM10.7 13.7A0.5 0.5 0 0 1 11.2 13.2L12.8 13.2A0.5 0.5 0 0 1 13.3 13.7L13.3 15.5A0.5 0.5 0 0 1 12.8 16L11.2 16A0.5 0.5 0 0 1 10.7 15.5Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M15.8 10.3A0.1 0.1 0 0 1 15.9 10.2L20.8 10.2A1 1 0 0 1 21.8 11.2L21.8 20.6A1 1 0 0 1 20.8 21.6L15.9 21.6A0.1 0.1 0 0 1 15.8 21.5Z',
    ),
  ]);

  /// Entdecken.
  static const AppSymbol compass = AppSymbol('compass', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.2 12A9.8 9.8 0 1 1 21.8 12A9.8 9.8 0 1 1 2.2 12ZM4.7 12A7.3 7.3 0 1 1 19.3 12A7.3 7.3 0 1 1 4.7 12Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M15.19 8.15A0.5 0.5 0 0 1 15.85 8.81L13.97 13.38A0.3 0.3 0 0 1 13.48 13.48L10.52 10.52A0.3 0.3 0 0 1 10.62 10.03Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8.81 15.85A0.5 0.5 0 0 1 8.15 15.19L10.03 10.62A0.3 0.3 0 0 1 10.52 10.52L13.48 13.48A0.3 0.3 0 0 1 13.38 13.97Z',
    ),
  ]);

  /// Merken.
  static const AppSymbol bookmark = AppSymbol('bookmark', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5.4 4A1.6 1.6 0 0 1 7 2.4L17 2.4A1.6 1.6 0 0 1 18.6 4L18.6 19.73A1 1 0 0 1 17.05 20.56L12.55 17.57A1 1 0 0 0 11.45 17.57L6.95 20.56A1 1 0 0 1 5.4 19.73Z',
    ),
    SymbolPart(SymbolTone.light, 'M5.4 5.6L18.6 5.6L18.6 8L5.4 8Z'),
  ]);

  /// Überspringen.
  static const AppSymbol skip = AppSymbol('skip', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.6 7.3A1.2 1.2 0 0 1 4.6 6.41L9.9 11.18A1.1 1.1 0 0 1 9.9 12.82L4.6 17.59A1.2 1.2 0 0 1 2.6 16.7Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M10.6 7.3A1.2 1.2 0 0 1 12.6 6.41L17.9 11.18A1.1 1.1 0 0 1 17.9 12.82L12.6 17.59A1.2 1.2 0 0 1 10.6 16.7Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M19 5.9A1.1 1.1 0 0 1 20.1 4.8L20.5 4.8A1.1 1.1 0 0 1 21.6 5.9L21.6 18.1A1.1 1.1 0 0 1 20.5 19.2L20.1 19.2A1.1 1.1 0 0 1 19 18.1Z',
    ),
  ]);

  /// Rätsel: Perspektive.
  static const AppSymbol eye = AppSymbol('eye', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12 4.9C16.5 4.9 20 7.6 21.7 11.3C21.9 11.8 21.9 12.2 21.7 12.7C20 16.4 16.5 19.1 12 19.1S4 16.4 2.3 12.7C2.1 12.2 2.1 11.8 2.3 11.3C4 7.6 7.5 4.9 12 4.9ZM7.3 12A4.7 4.7 0 1 1 16.7 12A4.7 4.7 0 1 1 7.3 12Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8.9 12A3.1 3.1 0 1 1 15.1 12A3.1 3.1 0 1 1 8.9 12Z',
    ),
  ]);

  /// Rätsel: Quizfrage.
  static const AppSymbol questionMark = AppSymbol('questionMark', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M7.3 7.6A4.8 4.8 0 1 1 14.3 11.8C12.8 12.7 12 13.4 12 15.1',
      3.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M9.9 20A2.1 2.1 0 1 1 14.1 20A2.1 2.1 0 1 1 9.9 20Z',
    ),
  ]);

  /// Hilfe und Kommentare.
  static const AppSymbol speechBubble = AppSymbol('speechBubble', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5 3.4H19A3 3 0 0 1 22 6.4V14.4A3 3 0 0 1 19 17.4H12.9L8.5 21.2C7.9 21.7 7 21.3 7 20.5V17.4H5A3 3 0 0 1 2 14.4V6.4A3 3 0 0 1 5 3.4ZM6.05 10.4A1.35 1.35 0 1 1 8.75 10.4A1.35 1.35 0 1 1 6.05 10.4ZM10.65 10.4A1.35 1.35 0 1 1 13.35 10.4A1.35 1.35 0 1 1 10.65 10.4ZM15.25 10.4A1.35 1.35 0 1 1 17.95 10.4A1.35 1.35 0 1 1 15.25 10.4Z',
    ),
  ]);

  /// Ausrüstung.
  static const AppSymbol backpack = AppSymbol('backpack', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.light,
      'M9.1 4.8V4.6A2.9 2.9 0 0 1 14.9 4.6V4.8',
      2.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.3 4.6H13.7A6 6 0 0 1 19.7 10.6V19.6A2 2 0 0 1 17.7 21.6H6.3A2 2 0 0 1 4.3 19.6V10.6A6 6 0 0 1 10.3 4.6ZM8.7 9.3A1 1 0 0 1 9.7 8.3L14.3 8.3A1 1 0 0 1 15.3 9.3L15.3 9.5A1 1 0 0 1 14.3 10.5L9.7 10.5A1 1 0 0 1 8.7 9.5Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7.2 14.6A1.2 1.2 0 0 1 8.4 13.4L15.6 13.4A1.2 1.2 0 0 1 16.8 14.6L16.8 17.8A1.2 1.2 0 0 1 15.6 19L8.4 19A1.2 1.2 0 0 1 7.2 17.8Z',
    ),
  ]);

  /// Selbst erstellt.
  static const AppSymbol camera = AppSymbol('camera', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M9.2 3.9H14.8C15.3 3.9 15.7 4.1 16 4.5L17.3 6.3H19.5A2.4 2.4 0 0 1 21.9 8.7V17.7A2.4 2.4 0 0 1 19.5 20.1H4.5A2.4 2.4 0 0 1 2.1 17.7V8.7A2.4 2.4 0 0 1 4.5 6.3H6.7L8 4.5C8.3 4.1 8.7 3.9 9.2 3.9ZM7.3 12.9A4.7 4.7 0 1 1 16.7 12.9A4.7 4.7 0 1 1 7.3 12.9Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8.9 12.9A3.1 3.1 0 1 1 15.1 12.9A3.1 3.1 0 1 1 8.9 12.9Z',
    ),
  ]);

  /// Medaille Geschichtensammler.
  static const AppSymbol book = AppSymbol('book', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M11.3 6V20.3C9 18.9 6.3 18.4 3.3 18.6C2.6 18.6 2.1 18.1 2.1 17.5V5.5C2.1 4.9 2.6 4.4 3.2 4.3C6.3 4.1 9.1 4.6 11.3 6Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M12.7 6V20.3C15 18.9 17.7 18.4 20.7 18.6C21.4 18.6 21.9 18.1 21.9 17.5V5.5C21.9 4.9 21.4 4.4 20.8 4.3C17.7 4.1 14.9 4.6 12.7 6Z',
    ),
  ]);

  /// Medaille Weltenbummler.
  static const AppSymbol suitcase = AppSymbol('suitcase', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.light,
      'M8.7 6.5V4.7A1.3 1.3 0 0 1 10 3.4H14A1.3 1.3 0 0 1 15.3 4.7V6.5',
      2.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.2 8.6A2 2 0 0 1 4.2 6.6L19.8 6.6A2 2 0 0 1 21.8 8.6L21.8 18.6A2 2 0 0 1 19.8 20.6L4.2 20.6A2 2 0 0 1 2.2 18.6Z',
    ),
    SymbolPart(SymbolTone.light, 'M5.6 6.6L8 6.6L8 20.6L5.6 20.6Z'),
    SymbolPart(SymbolTone.light, 'M16 6.6L18.4 6.6L18.4 20.6L16 20.6Z'),
  ]);

  /// Medaille Fußgänger.
  static const AppSymbol shoe = AppSymbol('shoe', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M3.5 6.5C5.2 7.4 7.2 7.4 9 6.5C9.5 6.2 10.1 6.4 10.4 6.9C11.9 9.8 14.5 11.5 18.6 12.1C20.5 12.4 21.8 13.8 21.8 15.6H2.2V7.3C2.2 6.6 2.9 6.2 3.5 6.5Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M2.2 17H21.8V17.7C21.8 18.7 21 19.5 20 19.5H4C3 19.5 2.2 18.7 2.2 17.7Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M10.4 11.7L12.3 9.9M13.3 13.3L15 11.3',
      1.7,
    ),
  ]);

  /// Medaille Teamspieler.
  static const AppSymbol team = AppSymbol('team', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M12.9 7.8A3.7 3.7 0 1 1 20.3 7.8A3.7 3.7 0 1 1 12.9 7.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M15.3 13C19.3 12.7 21.7 14.9 21.9 18.6C21.9 19.3 21.4 19.8 20.7 19.8H17.6C17.6 17 16.9 14.7 15.3 13Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.4 7.2A4.3 4.3 0 1 1 13 7.2A4.3 4.3 0 1 1 4.4 7.2Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.7 12.9C12.9 12.9 15.5 15.2 15.8 18.7C15.9 19.3 15.4 19.8 14.8 19.8H2.6C2 19.8 1.5 19.3 1.6 18.7C1.9 15.2 4.5 12.9 8.7 12.9Z',
    ),
  ]);

  /// Medaille Frühaufsteher.
  static const AppSymbol sunrise = AppSymbol('sunrise', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12 8.6A6.5 6.5 0 0 1 18.5 15.1C18.5 15.6 18.2 15.9 17.7 15.9H6.3C5.8 15.9 5.5 15.6 5.5 15.1A6.5 6.5 0 0 1 12 8.6Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M12 3V5.2M4.5 6.6L6 8.1M19.5 6.6L18 8.1',
      2.2,
    ),
    SymbolPart(
      SymbolTone.light,
      'M2.2 18.5A1.1 1.1 0 0 1 3.3 17.4L20.7 17.4A1.1 1.1 0 0 1 21.8 18.5L21.8 18.6A1.1 1.1 0 0 1 20.7 19.7L3.3 19.7A1.1 1.1 0 0 1 2.2 18.6Z',
    ),
  ]);

  /// Medaille Nachteule.
  static const AppSymbol owl = AppSymbol('owl', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M4.7 2.7C6.7 3.9 9.1 4.5 12 4.5S17.3 3.9 19.3 2.7C19.9 2.3 20.5 2.8 20.4 3.5L19.9 7.1C20.3 8.3 20.5 9.6 20.5 11.2C20.5 17.6 17 21.7 12 21.7S3.5 17.6 3.5 11.2C3.5 9.6 3.7 8.3 4.1 7.1L3.6 3.5C3.5 2.8 4.1 2.3 4.7 2.7Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M3.9 10.5A4.1 4.1 0 1 1 12.1 10.5A4.1 4.1 0 1 1 3.9 10.5ZM6.3 10.5A1.7 1.7 0 1 1 9.7 10.5A1.7 1.7 0 1 1 6.3 10.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.9 10.5A4.1 4.1 0 1 1 20.1 10.5A4.1 4.1 0 1 1 11.9 10.5ZM14.3 10.5A1.7 1.7 0 1 1 17.7 10.5A1.7 1.7 0 1 1 14.3 10.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M10.74 14.31A0.5 0.5 0 0 1 11.19 13.6L12.81 13.6A0.5 0.5 0 0 1 13.26 14.31L12.54 15.85A0.6 0.6 0 0 1 11.46 15.85Z',
    ),
  ]);

  /// Alle, für Tests und Übersichten.
  static const List<AppSymbol> all = <AppSymbol>[
    column,
    dragon,
    laugh,
    foldedMap,
    gate,
    sprout,
    bowl,
    bust,
    mask,
    fingerprint,
    candle,
    houses,
    signpost,
    headphones,
    puzzlePiece,
    lightBulb,
    target,
    coin,
    route,
    pin,
    trophy,
    medal,
    flame,
    shop,
    city,
    compass,
    bookmark,
    skip,
    eye,
    questionMark,
    speechBubble,
    backpack,
    camera,
    book,
    suitcase,
    shoe,
    team,
    sunrise,
    owl,
  ];
}
