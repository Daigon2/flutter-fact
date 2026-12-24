/// Zeichen für Reisebuch, Medaillen, Stufen, Profil, Kiosk und Anmelden (P140,
/// Teil 3).
///
/// Gleiche Bauart wie `app_symbols.dart`: nur Daten, Raster 24 mal 24.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';

/// Die Zeichen, benannt nach dem Motiv.
abstract final class BookSymbols {
  /// Mailadresse.
  static const AppSymbol envelope = AppSymbol('envelope', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5.79 7.75A1.8 1.8 0 0 1 6.98 4.6L17.02 4.6A1.8 1.8 0 0 1 18.21 7.75L13.06 12.27A1.6 1.6 0 0 1 10.94 12.27Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M2.2 8.26A0.3 0.3 0 0 1 2.7 8.04L10.68 15.04A2 2 0 0 0 13.32 15.04L21.3 8.04A0.3 0.3 0 0 1 21.8 8.26L21.8 17.2A2.2 2.2 0 0 1 19.6 19.4L4.4 19.4A2.2 2.2 0 0 1 2.2 17.2Z',
    ),
  ]);

  /// Passwort und gesperrte Ware.
  static const AppSymbol lock = AppSymbol('lock', <SymbolPart>[
    SymbolPart.line(SymbolTone.light, 'M8 9.4V7.2A4 4 0 0 1 16 7.2V9.4', 2.5),
    SymbolPart(
      SymbolTone.main,
      'M4.2 12.8A2.8 2.8 0 0 1 7 10L17 10A2.8 2.8 0 0 1 19.8 12.8L19.8 18.8A2.8 2.8 0 0 1 17 21.6L7 21.6A2.8 2.8 0 0 1 4.2 18.8ZM10.3 14.7A1.7 1.7 0 1 1 13.7 14.7A1.7 1.7 0 1 1 10.3 14.7ZM11.1 16.5A0.9 0.9 0 0 1 12 15.6L12 15.6A0.9 0.9 0 0 1 12.9 16.5L12.9 17.7A0.9 0.9 0 0 1 12 18.6L12 18.6A0.9 0.9 0 0 1 11.1 17.7Z',
    ),
  ]);

  /// Freigeschaltet.
  static const AppSymbol lockOpen = AppSymbol('lockOpen', <SymbolPart>[
    SymbolPart.line(SymbolTone.light, 'M8 9.4V6.8A4 4 0 0 1 15.6 5.2', 2.5),
    SymbolPart(
      SymbolTone.main,
      'M4.2 12.8A2.8 2.8 0 0 1 7 10L17 10A2.8 2.8 0 0 1 19.8 12.8L19.8 18.8A2.8 2.8 0 0 1 17 21.6L7 21.6A2.8 2.8 0 0 1 4.2 18.8ZM10.3 14.7A1.7 1.7 0 1 1 13.7 14.7A1.7 1.7 0 1 1 10.3 14.7ZM11.1 16.5A0.9 0.9 0 0 1 12 15.6L12 15.6A0.9 0.9 0 0 1 12.9 16.5L12.9 17.7A0.9 0.9 0 0 1 12 18.6L12 18.6A0.9 0.9 0 0 1 11.1 17.7Z',
    ),
  ]);

  /// Suchen.
  static const AppSymbol magnifier = AppSymbol('magnifier', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M4.6 10.2A5.6 5.6 0 1 1 15.8 10.2A5.6 5.6 0 1 1 4.6 10.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M3.4 10.2A6.8 6.8 0 1 1 17 10.2A6.8 6.8 0 1 1 3.4 10.2Z',
      2.6,
    ),
    SymbolPart.line(SymbolTone.main, 'M16 16L20 20', 3.4),
  ]);

  /// Funkeln und Intro.
  static const AppSymbol sparkle = AppSymbol('sparkle', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M9.8 5.2C11.08 10.38 12.62 11.92 17.8 13.2C12.62 14.48 11.08 16.02 9.8 21.2C8.52 16.02 6.98 14.48 1.8 13.2C6.98 11.92 8.52 10.38 9.8 5.2Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M18.4 1.9C19.02 4.43 19.77 5.18 22.3 5.8C19.77 6.42 19.02 7.17 18.4 9.7C17.78 7.17 17.03 6.42 14.5 5.8C17.03 5.18 17.78 4.43 18.4 1.9Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M19 15.9C19.43 17.65 19.95 18.17 21.7 18.6C19.95 19.03 19.43 19.55 19 21.3C18.57 19.55 18.05 19.03 16.3 18.6C18.05 18.17 18.57 17.65 19 15.9Z',
    ),
  ]);

  /// Sprache.
  static const AppSymbol globe = AppSymbol('globe', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M3.3 12A8.7 8.7 0 1 1 20.7 12A8.7 8.7 0 1 1 3.3 12Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M3.3 12A8.7 8.7 0 1 1 20.7 12A8.7 8.7 0 1 1 3.3 12Z',
      2.1,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M8.1 12A3.9 8.7 0 1 1 15.9 12A3.9 8.7 0 1 1 8.1 12Z',
      1.8,
    ),
    SymbolPart.line(SymbolTone.main, 'M3.6 12H20.4', 1.8),
  ]);

  /// Schriftgröße.
  static const AppSymbol letterSizes = AppSymbol('letterSizes', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M2.8 19.2L7.9 5L13 19.2M4.7 14.6H11.1',
      2.6,
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M15.6 19.2L18.5 11.4L21.4 19.2M16.6 16.8H20.4',
      2.2,
    ),
  ]);

  /// Name und Titel.
  static const AppSymbol nameTag = AppSymbol('nameTag', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.42 4.8A1.4 1.4 0 0 1 2.82 3.78L3.78 2.82A1.4 1.4 0 0 1 4.8 2.42L11.44 2.59A1.4 1.4 0 0 1 12.4 3L18.06 8.66A0.2 0.2 0 0 1 18.06 8.94L8.94 18.06A0.2 0.2 0 0 1 8.66 18.06L3 12.4A1.4 1.4 0 0 1 2.59 11.44ZM5.5 7.3A1.8 1.8 0 1 1 9.1 7.3A1.8 1.8 0 1 1 5.5 7.3Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M19.26 10.14A0.2 0.2 0 0 1 19.54 10.14L21.25 11.85A1.2 1.2 0 0 1 21.6 12.7L21.6 13.5A1.2 1.2 0 0 1 21.25 14.35L14.35 21.25A1.2 1.2 0 0 1 13.5 21.6L12.7 21.6A1.2 1.2 0 0 1 11.85 21.25L10.14 19.54A0.2 0.2 0 0 1 10.14 19.26Z',
    ),
  ]);

  /// Dunkles Design.
  static const AppSymbol moon = AppSymbol('moon', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M11.4 3.1C12.1 2.9 12.6 3.6 12.2 4.2A7.6 7.6 0 0 0 19.6 15.6C20.4 15.5 20.9 16.3 20.4 16.9A9.4 9.4 0 1 1 11.4 3.1Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M18 3.1C18.62 5.63 19.37 6.38 21.9 7C19.37 7.62 18.62 8.37 18 10.9C17.38 8.37 16.63 7.62 14.1 7C16.63 6.38 17.38 5.63 18 3.1Z',
    ),
  ]);

  /// Helles Design.
  static const AppSymbol sun = AppSymbol('sun', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M7.1 12A4.9 4.9 0 1 1 16.9 12A4.9 4.9 0 1 1 7.1 12Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M19.9 12L21.5 12M17.59 17.59L18.72 18.72M12 19.9L12 21.5M6.41 17.59L5.28 18.72M4.1 12L2.5 12M6.41 6.41L5.28 5.28M12 4.1L12 2.5M17.59 6.41L18.72 5.28',
      2.3,
    ),
  ]);

  /// Ton und Lautstärke.
  static const AppSymbol speaker = AppSymbol('speaker', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.4 9.7A1.3 1.3 0 0 1 3.7 8.4L6.19 8.4A0.6 0.6 0 0 0 6.56 8.27L10.83 4.97A1.1 1.1 0 0 1 12.6 5.84L12.6 18.16A1.1 1.1 0 0 1 10.83 19.03L6.56 15.73A0.6 0.6 0 0 0 6.19 15.6L3.7 15.6A1.3 1.3 0 0 1 2.4 14.3Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M16 8.8A4.6 4.6 0 0 1 16 15.2M18.6 5.6A9 9 0 0 1 18.6 18.4',
      2.3,
    ),
  ]);

  /// Stimme.
  static const AppSymbol microphone = AppSymbol('microphone', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M8.2 6A3.8 3.8 0 0 1 12 2.2L12 2.2A3.8 3.8 0 0 1 15.8 6L15.8 10.8A3.8 3.8 0 0 1 12 14.6L12 14.6A3.8 3.8 0 0 1 8.2 10.8Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M5 11.2A7 7 0 0 0 19 11.2M12 18.4V20.8M8.6 20.8H15.4',
      2.2,
    ),
  ]);

  /// Tempo.
  static const AppSymbol speedometer = AppSymbol('speedometer', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5.4 18.6A9 9 0 1 1 18.6 18.6', 2.6),
    SymbolPart.line(SymbolTone.light, 'M12.4 12.2L15.8 8.6', 2.5),
    SymbolPart(
      SymbolTone.main,
      'M9.7 12.8A2.3 2.3 0 1 1 14.3 12.8A2.3 2.3 0 1 1 9.7 12.8Z',
    ),
  ]);

  /// Selbst geschrieben.
  static const AppSymbol pencil = AppSymbol('pencil', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M16.01 4.61A0.3 0.3 0 0 1 16.01 4.19L16.85 3.35A1.2 1.2 0 0 1 18.55 3.35L20.65 5.45A1.2 1.2 0 0 1 20.65 7.15L19.81 7.99A0.3 0.3 0 0 1 19.39 7.99Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M14.49 5.71A0.3 0.3 0 0 1 14.91 5.71L18.29 9.09A0.3 0.3 0 0 1 18.29 9.51L8.61 19.19A0.3 0.3 0 0 1 8.19 19.19L4.81 15.81A0.3 0.3 0 0 1 4.81 15.39Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M3.75 17.17A0.3 0.3 0 0 1 4.25 17.05L6.95 19.75A0.3 0.3 0 0 1 6.83 20.25L3.96 21.17A0.9 0.9 0 0 1 2.83 20.04Z',
    ),
    SymbolPart.line(SymbolTone.light, 'M13.4 20.7H20.6', 2),
  ]);

  /// Rechtliches.
  static const AppSymbol document = AppSymbol('document', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4.2 4.8A2.6 2.6 0 0 1 6.8 2.2L17.2 2.2A2.6 2.6 0 0 1 19.8 4.8L19.8 19.2A2.6 2.6 0 0 1 17.2 21.8L6.8 21.8A2.6 2.6 0 0 1 4.2 19.2ZM7.6 7.4A1 1 0 0 1 8.6 6.4L15.4 6.4A1 1 0 0 1 16.4 7.4L16.4 7.4A1 1 0 0 1 15.4 8.4L8.6 8.4A1 1 0 0 1 7.6 7.4ZM7.6 12A1 1 0 0 1 8.6 11L15.4 11A1 1 0 0 1 16.4 12L16.4 12A1 1 0 0 1 15.4 13L8.6 13A1 1 0 0 1 7.6 12ZM7.6 16.6A1 1 0 0 1 8.6 15.6L11.8 15.6A1 1 0 0 1 12.8 16.6L12.8 16.6A1 1 0 0 1 11.8 17.6L8.6 17.6A1 1 0 0 1 7.6 16.6Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7.6 7.4A1 1 0 0 1 8.6 6.4L15.4 6.4A1 1 0 0 1 16.4 7.4L16.4 7.4A1 1 0 0 1 15.4 8.4L8.6 8.4A1 1 0 0 1 7.6 7.4ZM7.6 12A1 1 0 0 1 8.6 11L15.4 11A1 1 0 0 1 16.4 12L16.4 12A1 1 0 0 1 15.4 13L8.6 13A1 1 0 0 1 7.6 12ZM7.6 16.6A1 1 0 0 1 8.6 15.6L11.8 15.6A1 1 0 0 1 12.8 16.6L12.8 16.6A1 1 0 0 1 11.8 17.6L8.6 17.6A1 1 0 0 1 7.6 16.6Z',
    ),
  ]);

  /// Noch einmal ansehen.
  static const AppSymbol replay = AppSymbol('replay', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M18.4 6.6A8.4 8.4 0 1 0 20.4 12.6', 2.6),
    SymbolPart(
      SymbolTone.main,
      'M19.57 3.79A0.8 0.8 0 0 1 20.9 4.39L20.9 8.3A0.8 0.8 0 0 1 20 9.09L16.15 8.62A0.8 0.8 0 0 1 15.72 7.22Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.8 10.22A0.9 0.9 0 0 1 11.17 9.45L14.37 11.44A0.9 0.9 0 0 1 14.37 12.96L11.17 14.95A0.9 0.9 0 0 1 9.8 14.18Z',
    ),
  ]);

  /// Geschichte des Tages.
  static const AppSymbol calendar = AppSymbol('calendar', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.8 6.8A2.2 2.2 0 0 1 5 4.6L19 4.6A2.2 2.2 0 0 1 21.2 6.8L21.2 8.9A0.1 0.1 0 0 1 21.1 9L2.9 9A0.1 0.1 0 0 1 2.8 8.9Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M7.4 3.4V5.4M16.6 3.4V5.4', 2.3),
    SymbolPart(
      SymbolTone.light,
      'M2.8 10.5A0.1 0.1 0 0 1 2.9 10.4L21.1 10.4A0.1 0.1 0 0 1 21.2 10.5L21.2 19A2.4 2.4 0 0 1 18.8 21.4L5.2 21.4A2.4 2.4 0 0 1 2.8 19ZM11.63 13.15A0.4 0.4 0 0 1 12.37 13.15L12.91 14.41A0.4 0.4 0 0 0 13.24 14.65L14.59 14.77A0.4 0.4 0 0 1 14.82 15.47L13.8 16.37A0.4 0.4 0 0 0 13.67 16.76L13.97 18.09A0.4 0.4 0 0 1 13.37 18.52L12.2 17.82A0.4 0.4 0 0 0 11.8 17.82L10.63 18.52A0.4 0.4 0 0 1 10.03 18.09L10.33 16.76A0.4 0.4 0 0 0 10.2 16.37L9.18 15.47A0.4 0.4 0 0 1 9.41 14.77L10.76 14.65A0.4 0.4 0 0 0 11.09 14.41Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.63 13.15A0.4 0.4 0 0 1 12.37 13.15L12.91 14.41A0.4 0.4 0 0 0 13.24 14.65L14.59 14.77A0.4 0.4 0 0 1 14.82 15.47L13.8 16.37A0.4 0.4 0 0 0 13.67 16.76L13.97 18.09A0.4 0.4 0 0 1 13.37 18.52L12.2 17.82A0.4 0.4 0 0 0 11.8 17.82L10.63 18.52A0.4 0.4 0 0 1 10.03 18.09L10.33 16.76A0.4 0.4 0 0 0 10.2 16.37L9.18 15.47A0.4 0.4 0 0 1 9.41 14.77L10.76 14.65A0.4 0.4 0 0 0 11.09 14.41Z',
    ),
  ]);

  /// Ein Titel.
  static const AppSymbol ribbon = AppSymbol('ribbon', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M2.07 10.29A0.5 0.5 0 0 1 2.54 9.6L5.5 9.6A0.5 0.5 0 0 1 6 10.1L6 18.1A0.5 0.5 0 0 1 5.5 18.6L2.54 18.6A0.5 0.5 0 0 1 2.07 17.91L3.53 14.29A0.5 0.5 0 0 0 3.53 13.91Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M21.93 10.29A0.5 0.5 0 0 0 21.46 9.6L18.5 9.6A0.5 0.5 0 0 0 18 10.1L18 18.1A0.5 0.5 0 0 0 18.5 18.6L21.46 18.6A0.5 0.5 0 0 0 21.93 17.91L20.47 14.29A0.5 0.5 0 0 1 20.47 13.91Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.4 7.2A1.6 1.6 0 0 1 6 5.6L18 5.6A1.6 1.6 0 0 1 19.6 7.2L19.6 14.4A1.6 1.6 0 0 1 18 16L6 16A1.6 1.6 0 0 1 4.4 14.4ZM11.63 8.16A0.4 0.4 0 0 1 12.37 8.16L12.85 9.29A0.4 0.4 0 0 0 13.18 9.53L14.39 9.64A0.4 0.4 0 0 1 14.62 10.34L13.7 11.14A0.4 0.4 0 0 0 13.58 11.53L13.85 12.72A0.4 0.4 0 0 1 13.25 13.15L12.21 12.52A0.4 0.4 0 0 0 11.79 12.52L10.75 13.15A0.4 0.4 0 0 1 10.15 12.72L10.42 11.53A0.4 0.4 0 0 0 10.3 11.14L9.38 10.34A0.4 0.4 0 0 1 9.61 9.64L10.82 9.53A0.4 0.4 0 0 0 11.15 9.29Z',
    ),
  ]);

  /// Kopf der männlichen Figur: Haar, Gesicht und Hut.
  static const AppSymbol figureMale = AppSymbol('figureMale', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5.4 9H18.6V13.6C18.6 14.6 18.2 15.2 17.4 15.4H6.6C5.8 15.2 5.4 14.6 5.4 13.6Z',
    ),
    SymbolPart(SymbolTone.light, 'M6.7 9.6H17.3V14.6A5.3 5.8 0 0 1 6.7 14.6Z'),
    SymbolPart(
      SymbolTone.main,
      'M8.75 14.2A0.95 0.95 0 1 1 10.65 14.2A0.95 0.95 0 1 1 8.75 14.2ZM13.35 14.2A0.95 0.95 0 1 1 15.25 14.2A0.95 0.95 0 1 1 13.35 14.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M10.3 17.3C11.3 18.2 12.7 18.2 13.7 17.3',
      1,
    ),
    SymbolPart(
      SymbolTone.main,
      'M6.7 8.6H17.3V10.4C15.4 12.2 13.4 11.4 12 10.6C10.4 12 8.4 12 6.7 10.8Z',
    ),
    SymbolPart(
      SymbolTone.third,
      'M7.4 6.9L7.9 4.1C8.1 3 8.9 2.4 10 2.4H14C15.1 2.4 15.9 3 16.1 4.1L16.6 6.9Z',
    ),
    SymbolPart(SymbolTone.main, 'M7.4 6.4H16.6L16.9 8.2H7.1Z'),
    SymbolPart(
      SymbolTone.third,
      'M3.2 8.85A1.25 1.25 0 0 1 4.45 7.6L19.55 7.6A1.25 1.25 0 0 1 20.8 8.85L20.8 8.85A1.25 1.25 0 0 1 19.55 10.1L4.45 10.1A1.25 1.25 0 0 1 3.2 8.85Z',
    ),
  ]);

  /// Kopf der weiblichen Figur: Haar, Gesicht und Hut.
  static const AppSymbol figureFemale = AppSymbol('figureFemale', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5 9H19C19.4 12.8 19.6 16 20.6 19.2C20.9 20.2 20.2 21 19.2 21H4.8C3.8 21 3.1 20.2 3.4 19.2C4.4 16 4.6 12.8 5 9Z',
    ),
    SymbolPart(SymbolTone.light, 'M6.7 9.6H17.3V14.6A5.3 5.8 0 0 1 6.7 14.6Z'),
    SymbolPart(
      SymbolTone.main,
      'M8.75 14.2A0.95 0.95 0 1 1 10.65 14.2A0.95 0.95 0 1 1 8.75 14.2ZM13.35 14.2A0.95 0.95 0 1 1 15.25 14.2A0.95 0.95 0 1 1 13.35 14.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M10.3 17.3C11.3 18.2 12.7 18.2 13.7 17.3',
      1,
    ),
    SymbolPart(
      SymbolTone.main,
      'M6.7 8.6H17.3V10.4C15.4 12.2 13.4 11.4 12 10.6C10.4 12 8.4 12 6.7 10.8Z',
    ),
    SymbolPart(
      SymbolTone.third,
      'M7.4 6.9L7.9 4.1C8.1 3 8.9 2.4 10 2.4H14C15.1 2.4 15.9 3 16.1 4.1L16.6 6.9Z',
    ),
    SymbolPart(SymbolTone.main, 'M7.4 6.4H16.6L16.9 8.2H7.1Z'),
    SymbolPart(
      SymbolTone.third,
      'M3.2 8.85A1.25 1.25 0 0 1 4.45 7.6L19.55 7.6A1.25 1.25 0 0 1 20.8 8.85L20.8 8.85A1.25 1.25 0 0 1 19.55 10.1L4.45 10.1A1.25 1.25 0 0 1 3.2 8.85Z',
    ),
  ]);

  /// Großes Ziel.
  static const AppSymbol star = AppSymbol('star', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M11 4.44A1.1 1.1 0 0 1 13 4.44L14.68 8.18A1.1 1.1 0 0 0 15.57 8.82L19.64 9.26A1.1 1.1 0 0 1 20.26 11.17L17.22 13.92A1.1 1.1 0 0 0 16.88 14.96L17.73 18.97A1.1 1.1 0 0 1 16.1 20.15L12.55 18.11A1.1 1.1 0 0 0 11.45 18.11L7.9 20.15A1.1 1.1 0 0 1 6.27 18.97L7.12 14.96A1.1 1.1 0 0 0 6.78 13.92L3.74 11.17A1.1 1.1 0 0 1 4.36 9.26L8.43 8.82A1.1 1.1 0 0 0 9.32 8.18Z',
    ),
  ]);

  /// T-Shirt.
  static const AppSymbol shirt = AppSymbol('shirt', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M7.84 3.11A0.6 0.6 0 0 1 8.19 3L15.81 3A0.6 0.6 0 0 1 16.16 3.11L21.32 6.77A1.2 1.2 0 0 1 21.67 8.34L20.15 11.03A1.18 1.18 0 0 1 18.6 11.5L18.18 11.29A0.4 0.4 0 0 0 17.6 11.65L17.6 19.6A1.6 1.6 0 0 1 16 21.2L8 21.2A1.6 1.6 0 0 1 6.4 19.6L6.4 11.65A0.4 0.4 0 0 0 5.82 11.29L5.4 11.5A1.18 1.18 0 0 1 3.85 11.03L2.33 8.34A1.2 1.2 0 0 1 2.68 6.77Z',
    ),
    SymbolPart(SymbolTone.light, 'M8.2 3H15.8A3.8 3.8 0 0 1 8.2 3Z'),
  ]);

  /// Schirmmütze.
  static const AppSymbol cap = AppSymbol('cap', <SymbolPart>[
    SymbolPart(SymbolTone.main, 'M2.6 15.6V13.4A8 8 0 0 1 18.6 13.4V15.6Z'),
    SymbolPart(SymbolTone.light, 'M10.6 5.4V15.6H2.6V13.4A8 8 0 0 1 10.6 5.4Z'),
    SymbolPart(
      SymbolTone.main,
      'M9.1 5.2A1.5 1.5 0 1 1 12.1 5.2A1.5 1.5 0 1 1 9.1 5.2Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.6 17.4A0.8 0.8 0 0 1 3.4 16.6L18.07 16.6A1.4 1.4 0 0 1 18.7 16.75L21.4 18.1A0.67 0.67 0 0 1 21.7 19L21.62 19.16A0.8 0.8 0 0 1 20.91 19.6L3.8 19.6A1.2 1.2 0 0 1 2.6 18.4Z',
    ),
  ]);

  /// Strickmütze.
  static const AppSymbol beanie = AppSymbol('beanie', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M9.4 4.5A2.6 2.6 0 1 1 14.6 4.5A2.6 2.6 0 1 1 9.4 4.5Z',
    ),
    SymbolPart(SymbolTone.main, 'M4.2 14.6V13.2A7.8 7.8 0 0 1 19.8 13.2V14.6Z'),
    SymbolPart(
      SymbolTone.light,
      'M2.8 17.8A2.2 2.2 0 0 1 5 15.6L19 15.6A2.2 2.2 0 0 1 21.2 17.8L21.2 18.8A2.2 2.2 0 0 1 19 21L5 21A2.2 2.2 0 0 1 2.8 18.8Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M7.6 17.2V19.4M12 17.2V19.4M16.4 17.2V19.4',
      1.7,
    ),
  ]);

  /// Hut mit breiter Krempe.
  static const AppSymbol sunHat = AppSymbol('sunHat', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M6.4 12.8C6.4 7.6 8 4.8 12 4.8S17.6 7.6 17.6 12.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M6.18 13.17A0.2 0.2 0 0 1 6.38 13L17.62 13A0.2 0.2 0 0 1 17.82 13.17L18.17 15.77A0.2 0.2 0 0 1 17.97 16L6.03 16A0.2 0.2 0 0 1 5.83 15.77Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M6 16.2C4.4 15.8 3.2 15 2.4 14.6C1.8 14.3 1.2 14.9 1.5 15.5C2.8 18.2 7 19.8 12 19.8S21.2 18.2 22.5 15.5C22.8 14.9 22.2 14.3 21.6 14.6C20.8 15 19.6 15.8 18 16.2Z',
    ),
  ]);

  /// Trachtenhut mit Feder.
  static const AppSymbol featherHat = AppSymbol('featherHat', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M15.8 11C15.4 6.8 17 3.4 20.8 1.8C21.4 1.6 22 2 21.9 2.7C21.6 6.8 19.8 9.8 16.8 11.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M5.4 12.6L7 6.8C7.4 5.2 9 4.8 10.4 5.8L11 6.2L11.8 5.8C13.4 4.8 15 5.4 15.4 7L16.8 12.6Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M5.17 13.36A0.2 0.2 0 0 1 5.36 13.2L16.84 13.2A0.2 0.2 0 0 1 17.03 13.36L17.55 15.76A0.2 0.2 0 0 1 17.35 16L4.85 16A0.2 0.2 0 0 1 4.65 15.76Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M4.6 16.4C3.6 16.4 2.6 16 2 15.6C1.5 15.3 .9 15.8 1.1 16.4C1.8 18.8 5.8 20.2 11.4 20.2C17.6 20.2 21.6 18.6 22.6 15.8C22.8 15.2 22.2 14.7 21.6 15C20.4 15.8 19 16.4 17.6 16.4Z',
    ),
  ]);

  /// Lorbeerkranz.
  static const AppSymbol laurel = AppSymbol('laurel', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12.12 21.23C9 22.06 6.8 20.46 6.62 17.24C9.74 16.41 11.94 18.01 12.12 21.23ZM2.95 14.38C1.31 11.33 2.43 8.68 5.76 7.75C7.41 10.79 6.28 13.44 2.95 14.38ZM11.88 21.23C12.06 18.01 14.26 16.41 17.38 17.24C17.2 20.46 15 22.06 11.88 21.23ZM21.05 14.38C17.72 13.44 16.59 10.79 18.24 7.75C21.57 8.68 22.69 11.33 21.05 14.38Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M6.46 19.54C3.27 18.21 2.48 15.44 4.48 12.62C7.67 13.95 8.46 16.72 6.46 19.54ZM3.58 8.2C4.15 5.03 6.53 3.71 9.53 4.91C8.96 8.08 6.58 9.4 3.58 8.2ZM17.54 19.54C15.54 16.72 16.33 13.95 19.52 12.62C21.52 15.44 20.73 18.21 17.54 19.54ZM20.42 8.2C17.42 9.4 15.04 8.08 14.47 4.91C17.47 3.71 19.85 5.03 20.42 8.2Z',
    ),
  ]);

  /// Kapitänsmütze.
  static const AppSymbol captainHat = AppSymbol('captainHat', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M12 3.4C15.6 3.4 21.6 5.4 22.2 8.6C22.5 10.2 19.8 11.8 18.4 12.8H5.6C4.2 11.8 1.5 10.2 1.8 8.6C2.4 5.4 8.4 3.4 12 3.4Z',
    ),
    SymbolPart(SymbolTone.light, 'M10 8.4A2 2 0 1 1 14 8.4A2 2 0 1 1 10 8.4Z'),
    SymbolPart(
      SymbolTone.light,
      'M5.4 13.9A0.5 0.5 0 0 1 5.9 13.4L18.1 13.4A0.5 0.5 0 0 1 18.6 13.9L18.6 15.6A0.5 0.5 0 0 1 18.1 16.1L5.9 16.1A0.5 0.5 0 0 1 5.4 15.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M5 16.7H19C19 19.4 15.8 20.8 12 20.8S5 19.4 5 16.7Z',
    ),
  ]);

  /// Dreispitz.
  static const AppSymbol tricorn = AppSymbol('tricorn', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M1.6 12.4C5.2 12 7.6 9.4 8.5 6.2C9.1 4.2 10.4 3.6 12 3.6S14.9 4.2 15.5 6.2C16.4 9.4 18.8 12 22.4 12.4C23.2 12.5 23.6 13.4 23 14C20.2 17.4 16.4 19 12 19S3.8 17.4 1 14C.4 13.4 .8 12.5 1.6 12.4Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M4.4 14.2C6.6 15.8 9.2 16.5 12 16.5S17.4 15.8 19.6 14.2',
      1.6,
    ),
    SymbolPart(
      SymbolTone.light,
      'M10.3 9.8A1.7 1.7 0 1 1 13.7 9.8A1.7 1.7 0 1 1 10.3 9.8Z',
    ),
  ]);

  /// Sonnenbrille.
  static const AppSymbol sunglasses = AppSymbol('sunglasses', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M2.6 9.4L4.4 7.8H19.6L21.4 9.4', 2.2),
    SymbolPart(
      SymbolTone.main,
      'M2.8 9.77A1 1 0 0 1 3.79 8.6L9.68 8.6A1.2 1.2 0 0 1 10.87 9.92L10.48 13.91A3.2 3.2 0 0 1 7.3 16.8L6.7 16.8A3.2 3.2 0 0 1 3.55 14.14Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M13.13 9.92A1.2 1.2 0 0 1 14.32 8.6L20.21 8.6A1 1 0 0 1 21.2 9.77L20.45 14.14A3.2 3.2 0 0 1 17.3 16.8L16.7 16.8A3.2 3.2 0 0 1 13.52 13.91Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M5.4 13.4L7.8 10.8M15.8 13.4L18.2 10.8',
      1.5,
    ),
  ]);

  /// Schal.
  static const AppSymbol scarf = AppSymbol('scarf', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M8.7 8.33A0.4 0.4 0 0 1 9.14 8.05L12.58 8.54A0.4 0.4 0 0 1 12.91 9.02L10.59 20.26A0.9 0.9 0 0 1 9.48 20.95L6.1 20.04A0.9 0.9 0 0 1 5.47 18.91Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.7 9.02A0.4 0.4 0 0 1 12.03 8.54L15.27 8.05A0.4 0.4 0 0 1 15.71 8.31L18.91 17.57A0.9 0.9 0 0 1 18.38 18.71L15.35 19.84A0.9 0.9 0 0 1 14.16 19.21Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7.07 14.29A0.1 0.1 0 0 1 7.19 14.22L11.61 15.38A0.1 0.1 0 0 1 11.68 15.49L11.22 17.6A0.1 0.1 0 0 1 11.1 17.67L6.5 16.43A0.1 0.1 0 0 1 6.43 16.3Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M13.32 14.69A0.1 0.1 0 0 1 13.39 14.57L17.11 13.23A0.1 0.1 0 0 1 17.23 13.29L17.97 15.31A0.1 0.1 0 0 1 17.91 15.43L14 16.86A0.1 0.1 0 0 1 13.87 16.79Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M3.8 5.9A3.1 3.1 0 0 1 6.9 2.8L17.1 2.8A3.1 3.1 0 0 1 20.2 5.9L20.2 5.9A3.1 3.1 0 0 1 17.1 9L6.9 9A3.1 3.1 0 0 1 3.8 5.9Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M6.58 2.88A0.1 0.1 0 0 1 6.68 2.8L9.08 2.8A0.1 0.1 0 0 1 9.18 2.92L8.02 8.92A0.1 0.1 0 0 1 7.92 9L5.52 9A0.1 0.1 0 0 1 5.42 8.88Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M17.42 2.88A0.1 0.1 0 0 0 17.32 2.8L14.92 2.8A0.1 0.1 0 0 0 14.82 2.92L15.98 8.92A0.1 0.1 0 0 0 16.08 9L18.48 9A0.1 0.1 0 0 0 18.58 8.88Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.8 7.9A1.5 1.5 0 0 1 11.3 6.4L12.9 6.4A1.5 1.5 0 0 1 14.4 7.9L14.4 9.3A1.5 1.5 0 0 1 12.9 10.8L11.3 10.8A1.5 1.5 0 0 1 9.8 9.3Z',
    ),
  ]);

  /// Mantel.
  static const AppSymbol coat = AppSymbol('coat', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M8.06 2.49A0.6 0.6 0 0 1 8.37 2.4L15.63 2.4A0.6 0.6 0 0 1 15.94 2.49L19.78 4.82A1.6 1.6 0 0 1 20.52 5.92L21.82 13.39A1.1 1.1 0 0 1 21.01 14.65L19.98 14.9A1.1 1.1 0 0 1 18.63 13.99L18.6 13.8A0.05 0.05 0 0 0 18.49 13.81L18.92 20.32A1.2 1.2 0 0 1 17.72 21.6L6.28 21.6A1.2 1.2 0 0 1 5.08 20.32L5.51 13.81A0.05 0.05 0 0 0 5.4 13.8L5.37 13.99A1.1 1.1 0 0 1 4.02 14.9L2.99 14.65A1.1 1.1 0 0 1 2.18 13.39L3.48 5.92A1.6 1.6 0 0 1 4.22 4.82Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8.81 2.83A0.3 0.3 0 0 1 9.08 2.4L14.92 2.4A0.3 0.3 0 0 1 15.19 2.83L12.27 8.84A0.3 0.3 0 0 1 11.73 8.84Z',
    ),
    SymbolPart.line(SymbolTone.light, 'M12 9.4V21', 1.5),
    SymbolPart(
      SymbolTone.light,
      'M13.6 13A1 1 0 1 1 15.6 13A1 1 0 1 1 13.6 13ZM13.6 16.8A1 1 0 1 1 15.6 16.8A1 1 0 1 1 13.6 16.8Z',
    ),
  ]);

  /// Fußspur.
  static const AppSymbol footprints = AppSymbol('footprints', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M4.1 15.84C3.66 12.54 4.81 8.66 7.58 9.05C10.35 9.44 10.39 13.49 9.05 16.53ZM4.1 17.25L8.66 17.89L8.24 19.45C7.69 21.19 4.13 20.69 4.08 18.86Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M14.5 10.24C14.06 6.94 15.21 3.06 17.98 3.45C20.75 3.84 20.79 7.89 19.45 10.93ZM14.5 11.65L19.06 12.29L18.64 13.85C18.09 15.59 14.53 15.09 14.48 13.26Z',
    ),
  ]);

  /// Durchgehende Spur.
  static const AppSymbol trail = AppSymbol('trail', <SymbolPart>[
    SymbolPart(SymbolTone.light, 'M2.2 19A3 3 0 1 1 8.2 19A3 3 0 1 1 2.2 19Z'),
    SymbolPart.line(
      SymbolTone.main,
      'M5.2 19C13.6 19.4 6.4 12.2 12 11.4C15.6 10.9 16.4 10 16.8 8.6',
      2.8,
    ),
    SymbolPart(
      SymbolTone.light,
      'M17.4 1.6C18.14 4.58 19.02 5.46 22 6.2C19.02 6.94 18.14 7.82 17.4 10.8C16.66 7.82 15.78 6.94 12.8 6.2C15.78 5.46 16.66 4.58 17.4 1.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M17.4 3.2C17.88 5.14 18.46 5.72 20.4 6.2C18.46 6.68 17.88 7.26 17.4 9.2C16.92 7.26 16.34 6.68 14.4 6.2C16.34 5.72 16.92 5.14 17.4 3.2Z',
    ),
  ]);

  /// Einband.
  static const AppSymbol closedBook = AppSymbol('closedBook', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4.4 5A2.6 2.6 0 0 1 7 2.4L18.2 2.4A1.4 1.4 0 0 1 19.6 3.8L19.6 16.6A0.4 0.4 0 0 1 19.2 17L4.8 17A0.4 0.4 0 0 1 4.4 16.6Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8 6.8A0.8 0.8 0 0 1 8.8 6L15.6 6A0.8 0.8 0 0 1 16.4 6.8L16.4 8.8A0.8 0.8 0 0 1 15.6 9.6L8.8 9.6A0.8 0.8 0 0 1 8 8.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M5.4 18.2A0.2 0.2 0 0 1 5.6 18L18.4 18A0.2 0.2 0 0 1 18.6 18.2L18.6 20.2A0.2 0.2 0 0 1 18.4 20.4L5.6 20.4A0.2 0.2 0 0 1 5.4 20.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M5.4 17.4A1.9 1.9 0 0 0 5.4 21.2H19',
      1.7,
    ),
  ]);

  /// Profilrahmen.
  static const AppSymbol
  portraitFrame = AppSymbol('portraitFrame', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.2 7.6A5.4 5.4 0 0 1 7.6 2.2L16.4 2.2A5.4 5.4 0 0 1 21.8 7.6L21.8 16.4A5.4 5.4 0 0 1 16.4 21.8L7.6 21.8A5.4 5.4 0 0 1 2.2 16.4ZM5 8A3 3 0 0 1 8 5L16 5A3 3 0 0 1 19 8L19 16A3 3 0 0 1 16 19L8 19A3 3 0 0 1 5 16Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.3 9.8A2.7 2.7 0 1 1 14.7 9.8A2.7 2.7 0 1 1 9.3 9.8ZM7.2 17.2C7.4 14.8 9.4 13.6 12 13.6S16.6 14.8 16.8 17.2Z',
    ),
  ]);

  /// Stufe 1, Tagestourist: ein Zelt.
  static const AppSymbol level1 = AppSymbol('level1', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M10.99 7.55A1.2 1.2 0 0 1 13.01 7.55L20.3 18.79A1.3 1.3 0 0 1 19.21 20.8L4.79 20.8A1.3 1.3 0 0 1 3.7 18.79ZM11.45 14.59A0.6 0.6 0 0 1 12.55 14.59L15.4 20.8L8.6 20.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M11.45 14.59A0.6 0.6 0 0 1 12.55 14.59L15.27 20.52A0.2 0.2 0 0 1 15.09 20.8L8.91 20.8A0.2 0.2 0 0 1 8.73 20.52Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M12 6.6L10.4 4.2M12 6.6L13.6 4.2', 1.8),
  ]);

  /// Stufe 2, Neugieriger: eine Hütte.
  static const AppSymbol level2 = AppSymbol('level2', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M11.25 5.2A1.2 1.2 0 0 1 12.75 5.2L21.26 12.01A0.9 0.9 0 0 1 21.37 13.31L20.95 13.78A0.9 0.9 0 0 1 19.74 13.89L12.48 8.37A0.8 0.8 0 0 0 11.52 8.37L4.26 13.89A0.9 0.9 0 0 1 3.05 13.78L2.63 13.31A0.9 0.9 0 0 1 2.74 12.01Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M11.76 9.59A0.4 0.4 0 0 1 12.24 9.59L18.72 14.54A0.2 0.2 0 0 1 18.8 14.7L18.8 19.9A0.9 0.9 0 0 1 17.9 20.8L6.1 20.8A0.9 0.9 0 0 1 5.2 19.9L5.2 14.7A0.2 0.2 0 0 1 5.28 14.54ZM10 20.8V16.4A2 2 0 0 1 14 16.4V20.8Z',
    ),
  ]);

  /// Stufe 3, Entdecker: ein Haus mit Stockwerk und Schornstein.
  static const AppSymbol level3 = AppSymbol('level3', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M15.6 3.9A0.5 0.5 0 0 1 16.1 3.4L18.1 3.4A0.5 0.5 0 0 1 18.6 3.9L18.6 8.9A0.5 0.5 0 0 1 18.1 9.4L16.1 9.4A0.5 0.5 0 0 1 15.6 8.9Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.34 3.29A1.1 1.1 0 0 1 12.66 3.29L20.87 9.45A0.9 0.9 0 0 1 21.04 10.72L20.74 11.11A0.9 0.9 0 0 1 19.49 11.28L12.47 6.15A0.8 0.8 0 0 0 11.53 6.15L4.51 11.28A0.9 0.9 0 0 1 3.26 11.11L2.96 10.72A0.9 0.9 0 0 1 3.13 9.45Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M11.77 7.37A0.4 0.4 0 0 1 12.23 7.37L18.92 12.14A0.2 0.2 0 0 1 19 12.3L19 19.9A0.9 0.9 0 0 1 18.1 20.8L5.9 20.8A0.9 0.9 0 0 1 5 19.9L5 12.3A0.2 0.2 0 0 1 5.08 12.14ZM7.4 12.9A0.5 0.5 0 0 1 7.9 12.4L9.7 12.4A0.5 0.5 0 0 1 10.2 12.9L10.2 14.7A0.5 0.5 0 0 1 9.7 15.2L7.9 15.2A0.5 0.5 0 0 1 7.4 14.7ZM13.8 12.9A0.5 0.5 0 0 1 14.3 12.4L16.1 12.4A0.5 0.5 0 0 1 16.6 12.9L16.6 14.7A0.5 0.5 0 0 1 16.1 15.2L14.3 15.2A0.5 0.5 0 0 1 13.8 14.7ZM10.4 20.8V17.8A1.6 1.6 0 0 1 13.6 17.8V20.8Z',
    ),
  ]);

  /// Stufe 4, Stadtspürer: ein Haus mit Baum.
  static const AppSymbol level4 = AppSymbol('level4', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M14.4 11.8A3.8 3.8 0 1 1 22 11.8A3.8 3.8 0 1 1 14.4 11.8Z',
    ),
    SymbolPart.line(SymbolTone.light, 'M18.2 13V19.8', 2),
    SymbolPart(
      SymbolTone.main,
      'M10.2 4.5A0.5 0.5 0 0 1 10.7 4L12.3 4A0.5 0.5 0 0 1 12.8 4.5L12.8 8.5A0.5 0.5 0 0 1 12.3 9L10.7 9A0.5 0.5 0 0 1 10.2 8.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M7.79 3.53A0.7 0.7 0 0 1 8.81 3.53L14.23 9.23A0.6 0.6 0 0 1 14.4 9.64L14.4 20.1A0.7 0.7 0 0 1 13.7 20.8L2.9 20.8A0.7 0.7 0 0 1 2.2 20.1L2.2 9.64A0.6 0.6 0 0 1 2.37 9.23ZM6.9 20.8V17.6A1.4 1.4 0 0 1 9.7 17.6V20.8ZM5 11.6A0.4 0.4 0 0 1 5.4 11.2L7 11.2A0.4 0.4 0 0 1 7.4 11.6L7.4 13.2A0.4 0.4 0 0 1 7 13.6L5.4 13.6A0.4 0.4 0 0 1 5 13.2ZM9.2 11.6A0.4 0.4 0 0 1 9.6 11.2L11.2 11.2A0.4 0.4 0 0 1 11.6 11.6L11.6 13.2A0.4 0.4 0 0 1 11.2 13.6L9.6 13.6A0.4 0.4 0 0 1 9.2 13.2Z',
    ),
  ]);

  /// Stufe 5, Einheimischer: zwei Häuser.
  static const AppSymbol level5 = AppSymbol('level5', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M16.91 7.89A0.7 0.7 0 0 1 17.89 7.89L21.82 11.82A0.6 0.6 0 0 1 22 12.25L22 20.1A0.7 0.7 0 0 1 21.3 20.8L13.5 20.8A0.7 0.7 0 0 1 12.8 20.1L12.8 12.25A0.6 0.6 0 0 1 12.98 11.82ZM16.2 20.8V18.2A1.2 1.2 0 0 1 18.6 18.2V20.8ZM16.2 13A0.4 0.4 0 0 1 16.6 12.6L18.2 12.6A0.4 0.4 0 0 1 18.6 13L18.6 14.4A0.4 0.4 0 0 1 18.2 14.8L16.6 14.8A0.4 0.4 0 0 1 16.2 14.4Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M6.56 3.46A0.7 0.7 0 0 1 7.64 3.46L12.06 8.83A0.6 0.6 0 0 1 12.2 9.22L12.2 20.1A0.7 0.7 0 0 1 11.5 20.8L2.7 20.8A0.7 0.7 0 0 1 2 20.1L2 9.22A0.6 0.6 0 0 1 2.14 8.83ZM5.8 20.8V17.5A1.3 1.3 0 0 1 8.4 17.5V20.8ZM4.4 11A0.4 0.4 0 0 1 4.8 10.6L6 10.6A0.4 0.4 0 0 1 6.4 11L6.4 12.6A0.4 0.4 0 0 1 6 13L4.8 13A0.4 0.4 0 0 1 4.4 12.6ZM7.8 11A0.4 0.4 0 0 1 8.2 10.6L9.4 10.6A0.4 0.4 0 0 1 9.8 11L9.8 12.6A0.4 0.4 0 0 1 9.4 13L8.2 13A0.4 0.4 0 0 1 7.8 12.6Z',
    ),
  ]);

  /// Stufe 6, Insider: eine Häuserzeile.
  static const AppSymbol level6 = AppSymbol('level6', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M4.25 9.3A0.7 0.7 0 0 1 5.35 9.3L7.67 12.24A0.6 0.6 0 0 1 7.8 12.61L7.8 20.1A0.7 0.7 0 0 1 7.1 20.8L2.5 20.8A0.7 0.7 0 0 1 1.8 20.1L1.8 12.61A0.6 0.6 0 0 1 1.93 12.24ZM3.8 13.8A0.4 0.4 0 0 1 4.2 13.4L5.4 13.4A0.4 0.4 0 0 1 5.8 13.8L5.8 15.2A0.4 0.4 0 0 1 5.4 15.6L4.2 15.6A0.4 0.4 0 0 1 3.8 15.2ZM3.8 17.4A0.4 0.4 0 0 1 4.2 17L5.4 17A0.4 0.4 0 0 1 5.8 17.4L5.8 18.8A0.4 0.4 0 0 1 5.4 19.2L4.2 19.2A0.4 0.4 0 0 1 3.8 18.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M18.65 9.3A0.7 0.7 0 0 1 19.75 9.3L22.07 12.24A0.6 0.6 0 0 1 22.2 12.61L22.2 20.1A0.7 0.7 0 0 1 21.5 20.8L16.9 20.8A0.7 0.7 0 0 1 16.2 20.1L16.2 12.61A0.6 0.6 0 0 1 16.33 12.24ZM18.2 13.8A0.4 0.4 0 0 1 18.6 13.4L19.8 13.4A0.4 0.4 0 0 1 20.2 13.8L20.2 15.2A0.4 0.4 0 0 1 19.8 15.6L18.6 15.6A0.4 0.4 0 0 1 18.2 15.2ZM18.2 17.4A0.4 0.4 0 0 1 18.6 17L19.8 17A0.4 0.4 0 0 1 20.2 17.4L20.2 18.8A0.4 0.4 0 0 1 19.8 19.2L18.6 19.2A0.4 0.4 0 0 1 18.2 18.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.41 3.72A0.7 0.7 0 0 1 12.59 3.72L15.5 8.25A0.6 0.6 0 0 1 15.6 8.58L15.6 20.1A0.7 0.7 0 0 1 14.9 20.8L9.1 20.8A0.7 0.7 0 0 1 8.4 20.1L8.4 8.58A0.6 0.6 0 0 1 8.5 8.25ZM10.7 20.8V18.1A1.3 1.3 0 0 1 13.3 18.1V20.8ZM10.7 9.4A0.4 0.4 0 0 1 11.1 9L12.9 9A0.4 0.4 0 0 1 13.3 9.4L13.3 10.8A0.4 0.4 0 0 1 12.9 11.2L11.1 11.2A0.4 0.4 0 0 1 10.7 10.8ZM10.7 13.2A0.4 0.4 0 0 1 11.1 12.8L12.9 12.8A0.4 0.4 0 0 1 13.3 13.2L13.3 14.6A0.4 0.4 0 0 1 12.9 15L11.1 15A0.4 0.4 0 0 1 10.7 14.6Z',
    ),
  ]);

  /// Stufe 7, Stadtkenner: Häuser mit Kirchturm.
  static const AppSymbol level7 = AppSymbol('level7', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M4.49 11.54A0.7 0.7 0 0 1 5.51 11.54L8.04 14.23A0.6 0.6 0 0 1 8.2 14.64L8.2 20.1A0.7 0.7 0 0 1 7.5 20.8L2.5 20.8A0.7 0.7 0 0 1 1.8 20.1L1.8 14.64A0.6 0.6 0 0 1 1.96 14.23ZM4 16A0.4 0.4 0 0 1 4.4 15.6L5.6 15.6A0.4 0.4 0 0 1 6 16L6 17.6A0.4 0.4 0 0 1 5.6 18L4.4 18A0.4 0.4 0 0 1 4 17.6Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M18.49 11.54A0.7 0.7 0 0 1 19.51 11.54L22.04 14.23A0.6 0.6 0 0 1 22.2 14.64L22.2 20.1A0.7 0.7 0 0 1 21.5 20.8L16.5 20.8A0.7 0.7 0 0 1 15.8 20.1L15.8 14.64A0.6 0.6 0 0 1 15.96 14.23ZM18 16A0.4 0.4 0 0 1 18.4 15.6L19.6 15.6A0.4 0.4 0 0 1 20 16L20 17.6A0.4 0.4 0 0 1 19.6 18L18.4 18A0.4 0.4 0 0 1 18 17.6Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.54 3.45A0.5 0.5 0 0 1 12.46 3.45L15.03 9.36A0.6 0.6 0 0 1 14.48 10.2L9.52 10.2A0.6 0.6 0 0 1 8.97 9.36Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.8 11A0.2 0.2 0 0 1 9 10.8L15 10.8A0.2 0.2 0 0 1 15.2 11L15.2 20.1A0.7 0.7 0 0 1 14.5 20.8L9.5 20.8A0.7 0.7 0 0 1 8.8 20.1ZM10.7 13.4A1.3 1.3 0 1 1 13.3 13.4A1.3 1.3 0 1 1 10.7 13.4ZM10.7 20.8V18A1.3 1.3 0 0 1 13.3 18V20.8Z',
    ),
  ]);

  /// Stufe 8, Chronist: Rathaus mit Uhrturm.
  static const AppSymbol level8 = AppSymbol('level8', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M1.8 13A0.8 0.8 0 0 1 2.6 12.2L7.4 12.2A0.2 0.2 0 0 1 7.6 12.4L7.6 20.6A0.2 0.2 0 0 1 7.4 20.8L2.5 20.8A0.7 0.7 0 0 1 1.8 20.1ZM3.7 14.8A0.4 0.4 0 0 1 4.1 14.4L5.3 14.4A0.4 0.4 0 0 1 5.7 14.8L5.7 16.2A0.4 0.4 0 0 1 5.3 16.6L4.1 16.6A0.4 0.4 0 0 1 3.7 16.2ZM3.7 18.2A0.4 0.4 0 0 1 4.1 17.8L5.3 17.8A0.4 0.4 0 0 1 5.7 18.2L5.7 19.2A0.4 0.4 0 0 1 5.3 19.6L4.1 19.6A0.4 0.4 0 0 1 3.7 19.2Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M16.4 12.4A0.2 0.2 0 0 1 16.6 12.2L21.4 12.2A0.8 0.8 0 0 1 22.2 13L22.2 20.1A0.7 0.7 0 0 1 21.5 20.8L16.6 20.8A0.2 0.2 0 0 1 16.4 20.6ZM18.3 14.8A0.4 0.4 0 0 1 18.7 14.4L19.9 14.4A0.4 0.4 0 0 1 20.3 14.8L20.3 16.2A0.4 0.4 0 0 1 19.9 16.6L18.7 16.6A0.4 0.4 0 0 1 18.3 16.2ZM18.3 18.2A0.4 0.4 0 0 1 18.7 17.8L19.9 17.8A0.4 0.4 0 0 1 20.3 18.2L20.3 19.2A0.4 0.4 0 0 1 19.9 19.6L18.7 19.6A0.4 0.4 0 0 1 18.3 19.2Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M11.63 2.21A0.5 0.5 0 0 1 12.37 2.21L15.09 5.2A0.6 0.6 0 0 1 14.64 6.2L9.36 6.2A0.6 0.6 0 0 1 8.91 5.2Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M8.2 7A0.2 0.2 0 0 1 8.4 6.8L15.6 6.8A0.2 0.2 0 0 1 15.8 7L15.8 20.1A0.7 0.7 0 0 1 15.1 20.8L8.9 20.8A0.7 0.7 0 0 1 8.2 20.1ZM9.5 10.6A2.5 2.5 0 1 1 14.5 10.6A2.5 2.5 0 1 1 9.5 10.6ZM10.4 20.8V17.2A1.6 1.6 0 0 1 13.6 17.2V20.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.5 10.6A2.5 2.5 0 1 1 14.5 10.6A2.5 2.5 0 1 1 9.5 10.6Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M12 9.4V10.7L13 11.2', 1),
  ]);

  /// Stufe 9, Botschafter: Stadttor mit zwei Türmen und Fahnen.
  static const AppSymbol level9 = AppSymbol('level9', <SymbolPart>[
    SymbolPart(
      SymbolTone.third,
      'M5.2 2.42A0.3 0.3 0 0 1 5.59 2.13L8.55 3.12A0.3 0.3 0 0 1 8.55 3.68L5.59 4.67A0.3 0.3 0 0 1 5.2 4.38Z',
    ),
    SymbolPart(
      SymbolTone.third,
      'M18.8 2.42A0.3 0.3 0 0 1 19.19 2.13L22.15 3.12A0.3 0.3 0 0 1 22.15 3.68L19.19 4.67A0.3 0.3 0 0 1 18.8 4.38Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M4.8 2.4V9M18.4 2.4V9', 1.2),
    SymbolPart(
      SymbolTone.light,
      'M8.2 12.5A0.1 0.1 0 0 1 8.3 12.4L15.7 12.4A0.1 0.1 0 0 1 15.8 12.5L15.8 20.7A0.1 0.1 0 0 1 15.7 20.8L8.3 20.8A0.1 0.1 0 0 1 8.2 20.7ZM9.6 20.8V17.2A2.4 2.4 0 0 1 14.4 17.2V20.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M1.8 8.25A0.25 0.25 0 0 1 2.05 8L3.55 8A0.25 0.25 0 0 1 3.8 8.25L3.8 9.55A0.25 0.25 0 0 0 4.05 9.8L5.55 9.8A0.25 0.25 0 0 0 5.8 9.55L5.8 8.25A0.25 0.25 0 0 1 6.05 8L7.55 8A0.25 0.25 0 0 1 7.8 8.25L7.8 20.55A0.25 0.25 0 0 1 7.55 20.8L2.05 20.8A0.25 0.25 0 0 1 1.8 20.55ZM3.9 13.3A0.9 0.9 0 0 1 4.8 12.4L4.8 12.4A0.9 0.9 0 0 1 5.7 13.3L5.7 14.3A0.9 0.9 0 0 1 4.8 15.2L4.8 15.2A0.9 0.9 0 0 1 3.9 14.3Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M16.2 8.25A0.25 0.25 0 0 1 16.45 8L17.95 8A0.25 0.25 0 0 1 18.2 8.25L18.2 9.55A0.25 0.25 0 0 0 18.45 9.8L19.95 9.8A0.25 0.25 0 0 0 20.2 9.55L20.2 8.25A0.25 0.25 0 0 1 20.45 8L21.95 8A0.25 0.25 0 0 1 22.2 8.25L22.2 20.55A0.25 0.25 0 0 1 21.95 20.8L16.45 20.8A0.25 0.25 0 0 1 16.2 20.55ZM18.3 13.3A0.9 0.9 0 0 1 19.2 12.4L19.2 12.4A0.9 0.9 0 0 1 20.1 13.3L20.1 14.3A0.9 0.9 0 0 1 19.2 15.2L19.2 15.2A0.9 0.9 0 0 1 18.3 14.3Z',
    ),
  ]);

  /// Stufe 10, Legende: eine Burg mit Fahnen und Stern.
  static const AppSymbol level10 = AppSymbol('level10', <SymbolPart>[
    SymbolPart(
      SymbolTone.third,
      'M4.4 6.02A0.3 0.3 0 0 1 4.8 5.74L6.77 6.42A0.3 0.3 0 0 1 6.77 6.98L4.8 7.66A0.3 0.3 0 0 1 4.4 7.38Z',
    ),
    SymbolPart(
      SymbolTone.third,
      'M20.4 6.02A0.3 0.3 0 0 1 20.8 5.74L22.77 6.42A0.3 0.3 0 0 1 22.77 6.98L20.8 7.66A0.3 0.3 0 0 1 20.4 7.38Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M4 6V11.6M20 6V11.6', 1.2),
    SymbolPart(
      SymbolTone.third,
      'M11.73 1.01A0.3 0.3 0 0 1 12.27 1.01L12.87 2.35A0.3 0.3 0 0 0 13.11 2.52L14.57 2.68A0.3 0.3 0 0 1 14.73 3.2L13.65 4.18A0.3 0.3 0 0 0 13.56 4.46L13.86 5.89A0.3 0.3 0 0 1 13.42 6.22L12.15 5.49A0.3 0.3 0 0 0 11.85 5.49L10.58 6.22A0.3 0.3 0 0 1 10.14 5.89L10.44 4.46A0.3 0.3 0 0 0 10.35 4.18L9.27 3.2A0.3 0.3 0 0 1 9.43 2.68L10.89 2.52A0.3 0.3 0 0 0 11.13 2.35Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M1.2 11.45A0.25 0.25 0 0 1 1.45 11.2L2.88 11.2A0.25 0.25 0 0 1 3.13 11.45L3.13 12.75A0.25 0.25 0 0 0 3.38 13L4.82 13A0.25 0.25 0 0 0 5.07 12.75L5.07 11.45A0.25 0.25 0 0 1 5.32 11.2L6.75 11.2A0.25 0.25 0 0 1 7 11.45L7 20.55A0.25 0.25 0 0 1 6.75 20.8L1.45 20.8A0.25 0.25 0 0 1 1.2 20.55ZM3.2 15.7A0.9 0.9 0 0 1 4.1 14.8L4.1 14.8A0.9 0.9 0 0 1 5 15.7L5 16.5A0.9 0.9 0 0 1 4.1 17.4L4.1 17.4A0.9 0.9 0 0 1 3.2 16.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M17 11.45A0.25 0.25 0 0 1 17.25 11.2L18.68 11.2A0.25 0.25 0 0 1 18.93 11.45L18.93 12.75A0.25 0.25 0 0 0 19.18 13L20.62 13A0.25 0.25 0 0 0 20.87 12.75L20.87 11.45A0.25 0.25 0 0 1 21.12 11.2L22.55 11.2A0.25 0.25 0 0 1 22.8 11.45L22.8 20.55A0.25 0.25 0 0 1 22.55 20.8L17.25 20.8A0.25 0.25 0 0 1 17 20.55ZM19 15.7A0.9 0.9 0 0 1 19.9 14.8L19.9 14.8A0.9 0.9 0 0 1 20.8 15.7L20.8 16.5A0.9 0.9 0 0 1 19.9 17.4L19.9 17.4A0.9 0.9 0 0 1 19 16.5Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M7.6 8.45A0.25 0.25 0 0 1 7.85 8.2L9.11 8.2A0.25 0.25 0 0 1 9.36 8.45L9.36 9.75A0.25 0.25 0 0 0 9.61 10L10.87 10A0.25 0.25 0 0 0 11.12 9.75L11.12 8.45A0.25 0.25 0 0 1 11.37 8.2L12.63 8.2A0.25 0.25 0 0 1 12.88 8.45L12.88 9.75A0.25 0.25 0 0 0 13.13 10L14.39 10A0.25 0.25 0 0 0 14.64 9.75L14.64 8.45A0.25 0.25 0 0 1 14.89 8.2L16.15 8.2A0.25 0.25 0 0 1 16.4 8.45L16.4 20.55A0.25 0.25 0 0 1 16.15 20.8L7.85 20.8A0.25 0.25 0 0 1 7.6 20.55ZM9 12.9A0.9 0.9 0 0 1 9.9 12L9.9 12A0.9 0.9 0 0 1 10.8 12.9L10.8 13.7A0.9 0.9 0 0 1 9.9 14.6L9.9 14.6A0.9 0.9 0 0 1 9 13.7ZM13.2 12.9A0.9 0.9 0 0 1 14.1 12L14.1 12A0.9 0.9 0 0 1 15 12.9L15 13.7A0.9 0.9 0 0 1 14.1 14.6L14.1 14.6A0.9 0.9 0 0 1 13.2 13.7ZM10 20.8V17.8A2 2 0 0 1 14 17.8V20.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M10 20.8V17.8A2 2 0 0 1 14 17.8V20.8ZM9 12.9A0.9 0.9 0 0 1 9.9 12L9.9 12A0.9 0.9 0 0 1 10.8 12.9L10.8 13.7A0.9 0.9 0 0 1 9.9 14.6L9.9 14.6A0.9 0.9 0 0 1 9 13.7ZM13.2 12.9A0.9 0.9 0 0 1 14.1 12L14.1 12A0.9 0.9 0 0 1 15 12.9L15 13.7A0.9 0.9 0 0 1 14.1 14.6L14.1 14.6A0.9 0.9 0 0 1 13.2 13.7Z',
    ),
  ]);

  /// Die zehn Stufen in ihrer Reihenfolge: aus einem Zelt wird eine Burg.
  static const List<AppSymbol> levels = <AppSymbol>[
    level1,
    level2,
    level3,
    level4,
    level5,
    level6,
    level7,
    level8,
    level9,
    level10,
  ];

  /// Alle, für Tests und Übersichten.
  static const List<AppSymbol> all = <AppSymbol>[
    envelope,
    lock,
    lockOpen,
    magnifier,
    sparkle,
    globe,
    letterSizes,
    nameTag,
    moon,
    sun,
    speaker,
    microphone,
    speedometer,
    pencil,
    document,
    replay,
    calendar,
    ribbon,
    figureMale,
    figureFemale,
    star,
    shirt,
    cap,
    beanie,
    sunHat,
    featherHat,
    laurel,
    captainHat,
    tricorn,
    sunglasses,
    scarf,
    coat,
    footprints,
    trail,
    closedBook,
    portraitFrame,
    ...levels,
  ];
}
