/// Die Zeichen für Rätsel, Schnitzeljagd und Geschichte (P140, Teil 2).
///
/// Bauart, Raster und Regeln wie in `app_symbols.dart`.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';

/// Die Zeichen, benannt nach dem Motiv.
abstract final class PlaySymbols {
  /// Strichliste: Rätsel Detektiv-Zählen.
  static const AppSymbol tally = AppSymbol('tally', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M4.6 4.6V19.4M9.5 4.6V19.4M14.4 4.6V19.4M19.3 4.6V19.4',
      2.4,
    ),
    SymbolPart.line(SymbolTone.light, 'M2.6 16.4L21.4 7.6', 2.4),
  ]);

  /// Steintafel mit römischer Zahl: Rätsel Inschrift.
  static const AppSymbol plaque = AppSymbol('plaque', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M1.9 6.8A2.4 2.4 0 0 1 4.3 4.4L19.7 4.4A2.4 2.4 0 0 1 22.1 6.8L22.1 17.2A2.4 2.4 0 0 1 19.7 19.6L4.3 19.6A2.4 2.4 0 0 1 1.9 17.2Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M5.6 8.6L10.4 15.4M10.4 8.6L5.6 15.4M14.2 8.6V15.4M18.2 8.6V15.4',
      2,
    ),
  ]);

  /// Rechenrahmen: Kombinations-Rätsel.
  static const AppSymbol abacus = AppSymbol('abacus', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.light,
      'M3.6 7.2H20.4M3.6 12H20.4M3.6 16.8H20.4',
      1.3,
    ),
    SymbolPart.line(SymbolTone.main, 'M3.6 3.4V20.6M20.4 3.4V20.6', 2.4),
    SymbolPart(
      SymbolTone.main,
      'M6.2 6.3A1.4 1.4 0 0 1 7.6 4.9L7.7 4.9A1.4 1.4 0 0 1 9.1 6.3L9.1 8.1A1.4 1.4 0 0 1 7.7 9.5L7.6 9.5A1.4 1.4 0 0 1 6.2 8.1ZM9.7 6.3A1.4 1.4 0 0 1 11.1 4.9L11.2 4.9A1.4 1.4 0 0 1 12.6 6.3L12.6 8.1A1.4 1.4 0 0 1 11.2 9.5L11.1 9.5A1.4 1.4 0 0 1 9.7 8.1ZM14.9 11.1A1.4 1.4 0 0 1 16.3 9.7L16.4 9.7A1.4 1.4 0 0 1 17.8 11.1L17.8 12.9A1.4 1.4 0 0 1 16.4 14.3L16.3 14.3A1.4 1.4 0 0 1 14.9 12.9ZM6.2 15.9A1.4 1.4 0 0 1 7.6 14.5L7.7 14.5A1.4 1.4 0 0 1 9.1 15.9L9.1 17.7A1.4 1.4 0 0 1 7.7 19.1L7.6 19.1A1.4 1.4 0 0 1 6.2 17.7ZM11.4 15.9A1.4 1.4 0 0 1 12.8 14.5L12.9 14.5A1.4 1.4 0 0 1 14.3 15.9L14.3 17.7A1.4 1.4 0 0 1 12.9 19.1L12.8 19.1A1.4 1.4 0 0 1 11.4 17.7ZM14.9 15.9A1.4 1.4 0 0 1 16.3 14.5L16.4 14.5A1.4 1.4 0 0 1 17.8 15.9L17.8 17.7A1.4 1.4 0 0 1 16.4 19.1L16.3 19.1A1.4 1.4 0 0 1 14.9 17.7Z',
    ),
  ]);

  /// Lupe mit Funkeln: Rätsel Verstecktes Detail.
  static const AppSymbol magnifier = AppSymbol('magnifier', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M16.4 16.4L20.4 20.4', 3.2),
    SymbolPart(
      SymbolTone.main,
      'M2.2 10.4A8.2 8.2 0 1 1 18.6 10.4A8.2 8.2 0 1 1 2.2 10.4ZM4.5 10.4A5.9 5.9 0 1 1 16.3 10.4A5.9 5.9 0 1 1 4.5 10.4Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M10.07 7.05A0.35 0.35 0 0 1 10.73 7.05L11.41 9.17A0.35 0.35 0 0 0 11.63 9.39L13.75 10.07A0.35 0.35 0 0 1 13.75 10.73L11.63 11.41A0.35 0.35 0 0 0 11.41 11.63L10.73 13.75A0.35 0.35 0 0 1 10.07 13.75L9.39 11.63A0.35 0.35 0 0 0 9.17 11.41L7.05 10.73A0.35 0.35 0 0 1 7.05 10.07L9.17 9.39A0.35 0.35 0 0 0 9.39 9.17Z',
    ),
  ]);

  /// Ohr: Sinnes-Check.
  static const AppSymbol ear = AppSymbol('ear', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M6.2 10.4V9.2A6 6 0 0 1 18.2 9.2C18.2 12.6 15.4 13.4 14.8 16C14.2 18.6 13.2 20.8 10.7 20.8C8.8 20.8 7.4 19.6 7 17.8',
      2.5,
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M10 9.6A2.4 2.4 0 0 1 14.6 9.6C14.6 11.6 11.9 11.9 11.4 14.4',
      2.3,
    ),
  ]);

  /// Tippender Finger: Tap-Counter.
  static const AppSymbol tapFinger = AppSymbol('tapFinger', <SymbolPart>[
    SymbolPart.line(SymbolTone.light, 'M5.9 8.9A5.4 5.4 0 1 1 15.9 8.9', 2.1),
    SymbolPart(
      SymbolTone.main,
      'M9 6.9A1.95 1.95 0 0 1 12.9 6.9V11.2L18 12.3A2.5 2.5 0 0 1 19.9 15.2L19.2 18.9A3.3 3.3 0 0 1 16 21.6H12.3A4.2 4.2 0 0 1 9.1 20.1L5.4 15.8A1.6 1.6 0 0 1 7.6 13.5L9 14.6Z',
    ),
  ]);

  /// Uhr, die zurückläuft: Zeitreise.
  static const AppSymbol clockBack = AppSymbol('clockBack', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M5.2 7.4A8.6 8.6 0 1 1 3.7 13.6', 2.4),
    SymbolPart(
      SymbolTone.main,
      'M4.06 4.1A0.8 0.8 0 0 0 2.85 4.9L3.45 8.95A0.8 0.8 0 0 0 4.56 9.57L8.02 8.02A0.8 0.8 0 0 0 8.12 6.61Z',
    ),
    SymbolPart.line(SymbolTone.light, 'M12.2 7.6V12.4L15.4 14.4', 2.4),
  ]);

  /// Markierte Stelle im Bild: Finde die Stelle.
  static const AppSymbol spot = AppSymbol('spot', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M3.6 8.2V5.6A2 2 0 0 1 5.6 3.6H8.2M15.8 3.6H18.4A2 2 0 0 1 20.4 5.6V8.2M20.4 15.8V18.4A2 2 0 0 1 18.4 20.4H15.8M8.2 20.4H5.6A2 2 0 0 1 3.6 18.4V15.8',
      2.4,
    ),
    SymbolPart(SymbolTone.light, 'M7 12A5 5 0 1 1 17 12A5 5 0 1 1 7 12Z'),
    SymbolPart(
      SymbolTone.main,
      'M9.8 12A2.2 2.2 0 1 1 14.2 12A2.2 2.2 0 1 1 9.8 12Z',
    ),
  ]);

  /// Zielflagge: Jagd geschafft.
  static const AppSymbol finishFlag = AppSymbol('finishFlag', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M5.6 6.7L9.5 7.2L9.5 10.9L5.6 10.4ZM9.5 3.5L13.4 3.5L13.4 7.2L9.5 7.2ZM9.5 10.9L13.4 10.9L13.4 14.6L9.5 14.6ZM13.4 7.2L17.3 6.7L17.3 10.4L13.4 10.9ZM17.3 3L21.2 2.7L21.2 6.4L17.3 6.7ZM17.3 10.4L21.2 10.1L21.2 13.8L17.3 14.1Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M5.6 3L9.5 3.5L9.5 7.2L5.6 6.7ZM5.6 10.4L9.5 10.9L9.5 14.6L5.6 14.1ZM9.5 7.2L13.4 7.2L13.4 10.9L9.5 10.9ZM13.4 3.5L17.3 3L17.3 6.7L13.4 7.2ZM13.4 10.9L17.3 10.4L17.3 14.1L13.4 14.6ZM17.3 6.7L21.2 6.4L21.2 10.1L17.3 10.4Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M4.6 3.2V20.8', 2.4),
  ]);

  /// Sanfter Hügel mit Sonne: Stufe Leicht.
  static const AppSymbol hill = AppSymbol('hill', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M13.2 7A3.4 3.4 0 1 1 20 7A3.4 3.4 0 1 1 13.2 7Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.2 18.6C2.2 14.6 5.4 11.4 9.4 11.4C13 11.4 14.6 14.2 17.4 14.8C20 15.4 21.8 16.4 21.8 18.6A1.2 1.2 0 0 1 20.6 19.8H3.4A1.2 1.2 0 0 1 2.2 18.6Z',
    ),
  ]);

  /// Zwei Berge: Stufe Mittel.
  static const AppSymbol mountains = AppSymbol('mountains', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M11.49 19.8A1.2 1.2 0 0 1 10.46 17.99L15.12 10.05A1.2 1.2 0 0 1 17.21 10.09L21.46 18.03A1.2 1.2 0 0 1 20.4 19.8Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M3.74 19.8A1.3 1.3 0 0 1 2.59 17.9L8.06 7.39A1.3 1.3 0 0 1 10.36 7.37L15.98 17.89A1.3 1.3 0 0 1 14.83 19.8Z',
    ),
  ]);

  /// Steiler Gipfel mit Fahne: Stufe Schwer.
  static const AppSymbol summit = AppSymbol('summit', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4.37 21.4A1.1 1.1 0 0 1 3.43 19.72L10.7 7.87A1.1 1.1 0 0 1 12.55 7.83L20.46 19.69A1.1 1.1 0 0 1 19.54 21.4Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.03 12.87A0.3 0.3 0 0 1 8.68 12.42L11.19 8.33A0.5 0.5 0 0 1 12.03 8.31L15.12 12.95A0.3 0.3 0 0 1 14.73 13.38L13.6 12.8A0.3 0.3 0 0 0 13.25 12.86L11.83 14.36A0.3 0.3 0 0 1 11.38 14.35L10.03 12.75A0.3 0.3 0 0 0 9.71 12.66Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M11.7 8V2.9', 1.8),
    SymbolPart(
      SymbolTone.main,
      'M11.7 2.62A0.5 0.5 0 0 1 12.37 2.15L16.16 3.54A0.5 0.5 0 0 1 16.16 4.48L12.38 5.94A0.5 0.5 0 0 1 11.7 5.47Z',
    ),
  ]);

  /// Zwei Würfel: Überrasch mich.
  static const AppSymbol dice = AppSymbol('dice', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M11.11 3.61A2.2 2.2 0 0 1 13.77 2.01L19.79 3.51A2.2 2.2 0 0 1 21.39 6.17L19.89 12.19A2.2 2.2 0 0 1 17.23 13.79L11.21 12.29A2.2 2.2 0 0 1 9.61 9.63Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M2.21 11.21A2.6 2.6 0 0 1 4.31 8.19L12.19 6.81A2.6 2.6 0 0 1 15.21 8.91L16.59 16.79A2.6 2.6 0 0 1 14.49 19.81L6.61 21.19A2.6 2.6 0 0 1 3.59 19.09ZM4.36 11.49A1.45 1.45 0 1 1 7.26 11.49A1.45 1.45 0 1 1 4.36 11.49ZM7.95 14A1.45 1.45 0 1 1 10.85 14A1.45 1.45 0 1 1 7.95 14ZM11.54 16.51A1.45 1.45 0 1 1 14.44 16.51A1.45 1.45 0 1 1 11.54 16.51Z',
    ),
  ]);

  /// Konfetti: Ergebnis mit gelösten Rätseln.
  static const AppSymbol partyPopper = AppSymbol('partyPopper', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M4.94 20.71A1.3 1.3 0 0 1 3.29 19.06L6.32 10.36A1.3 1.3 0 0 1 8.47 9.87L14.13 15.53A1.3 1.3 0 0 1 13.64 17.68Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M5.17 13.65A0.3 0.3 0 0 1 5.67 13.54L10.46 18.33A0.3 0.3 0 0 1 10.35 18.83L7.88 19.69A0.3 0.3 0 0 1 7.57 19.62L4.38 16.43A0.3 0.3 0 0 1 4.31 16.12Z',
    ),
    SymbolPart.line(
      SymbolTone.third,
      'M11.4 8.6C13.6 7.2 12 5.2 13.8 3.2M15.4 12.6C16.8 10.4 18.8 12 20.8 10.2',
      2.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M16.6 5.2A1.6 1.6 0 1 1 19.8 5.2A1.6 1.6 0 1 1 16.6 5.2Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7 4A1.4 1.4 0 1 1 9.8 4A1.4 1.4 0 1 1 7 4ZM18.8 15.8A1.4 1.4 0 1 1 21.6 15.8A1.4 1.4 0 1 1 18.8 15.8Z',
    ),
  ]);

  /// Pause.
  static const AppSymbol pause = AppSymbol('pause', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M5.6 5.6A1.8 1.8 0 0 1 7.4 3.8L8.6 3.8A1.8 1.8 0 0 1 10.4 5.6L10.4 18.4A1.8 1.8 0 0 1 8.6 20.2L7.4 20.2A1.8 1.8 0 0 1 5.6 18.4ZM13.6 5.6A1.8 1.8 0 0 1 15.4 3.8L16.6 3.8A1.8 1.8 0 0 1 18.4 5.6L18.4 18.4A1.8 1.8 0 0 1 16.6 20.2L15.4 20.2A1.8 1.8 0 0 1 13.6 18.4Z',
    ),
  ]);

  /// Stern: Erfahrungspunkte.
  static const AppSymbol star = AppSymbol('star', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M10.83 4.55A1.3 1.3 0 0 1 13.17 4.55L14.75 7.86A1.3 1.3 0 0 0 15.75 8.59L19.39 9.07A1.3 1.3 0 0 1 20.11 11.3L17.46 13.82A1.3 1.3 0 0 0 17.07 15L17.74 18.6A1.3 1.3 0 0 1 15.84 19.98L12.62 18.24A1.3 1.3 0 0 0 11.38 18.24L8.16 19.98A1.3 1.3 0 0 1 6.26 18.6L6.93 15A1.3 1.3 0 0 0 6.54 13.82L3.89 11.3A1.3 1.3 0 0 1 4.61 9.07L8.25 8.59A1.3 1.3 0 0 0 9.25 7.86Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M11.28 7.15A0.8 0.8 0 0 1 12.72 7.15L13.87 9.49A0.8 0.8 0 0 0 14.47 9.93L17.05 10.3A0.8 0.8 0 0 1 17.5 11.67L15.63 13.49A0.8 0.8 0 0 0 15.4 14.2L15.84 16.77A0.8 0.8 0 0 1 14.68 17.61L12.37 16.4A0.8 0.8 0 0 0 11.63 16.4L9.32 17.61A0.8 0.8 0 0 1 8.16 16.77L8.6 14.2A0.8 0.8 0 0 0 8.37 13.49L6.5 11.67A0.8 0.8 0 0 1 6.95 10.3L9.53 9.93A0.8 0.8 0 0 0 10.13 9.49Z',
    ),
  ]);

  /// Fußspuren: Versteckte Spuren.
  static const AppSymbol footprints = AppSymbol('footprints', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M2.77 12.32C2.46 9.44 4.04 7.66 6.73 7.38C9.55 7.08 10.55 8.89 10.39 11.22C10.27 12.64 9.96 13.58 9.95 14.78L4.04 15.41C3.65 14.24 2.9 13.61 2.77 12.32ZM4.36 17.18L10 16.59C10.38 18.86 9.7 20.14 7.55 20.37C5.4 20.59 4.47 19.48 4.36 17.18Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M21.2 8.07C21.6 5.2 20.09 3.37 17.41 2.99C14.6 2.6 13.54 4.37 13.62 6.7C13.69 8.12 13.97 9.07 13.93 10.28L19.82 11.1C20.25 9.95 21.02 9.35 21.2 8.07ZM19.43 12.87L13.82 12.08C13.36 14.34 14 15.64 16.14 15.94C18.28 16.24 19.25 15.16 19.43 12.87Z',
    ),
  ]);

  /// Geteiltes Bild: Damals und heute.
  static const AppSymbol thenAndNow = AppSymbol('thenAndNow', <SymbolPart>[
    SymbolPart(SymbolTone.light, 'M3.6 6H12V18H3.6Z'),
    SymbolPart(SymbolTone.third, 'M12 6H20.4V18H12Z'),
    SymbolPart.line(
      SymbolTone.main,
      'M5.6 4.8H18.4A2.2 2.2 0 0 1 20.6 7V17A2.2 2.2 0 0 1 18.4 19.2H5.6A2.2 2.2 0 0 1 3.4 17V7A2.2 2.2 0 0 1 5.6 4.8Z',
      2.3,
    ),
    SymbolPart.line(SymbolTone.main, 'M12 2.4V21.6', 2.1),
    SymbolPart(
      SymbolTone.main,
      'M9.1 12A2.9 2.9 0 1 1 14.9 12A2.9 2.9 0 1 1 9.1 12Z',
    ),
  ]);

  /// Alle, für Tests und Übersichten.
  static const List<AppSymbol> all = <AppSymbol>[
    tally,
    plaque,
    abacus,
    magnifier,
    ear,
    tapFinger,
    clockBack,
    spot,
    finishFlag,
    hill,
    mountains,
    summit,
    dice,
    partyPopper,
    pause,
    star,
    footprints,
    thenAndNow,
  ];
}
