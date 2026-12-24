/// Die Zeichen von Rundgang und Rallye (P140, Teil 4).
///
/// Bauart und Stil wie in `app_symbols.dart`, beschrieben in
/// `docs/rebuild/p140-symbole.md`.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';

/// Die Zeichen, benannt nach dem Motiv.
abstract final class PlaySymbols {
  /// Highlights und Gastgeber.
  static const AppSymbol star = AppSymbol('star', <SymbolPart>[
    SymbolPart(SymbolTone.light, _star),
    SymbolPart.line(SymbolTone.main, _star, 2.2),
  ]);
  static const String _star =
      'M12 3.6L14.65 8.96L20.56 9.82L16.28 13.99L17.29 19.88L12 17.1L6.71 19.88L7.72 13.99L3.44 9.82L9.35 8.96Z';

  /// Suchen und nicht gefunden.
  static const AppSymbol magnifier = AppSymbol('magnifier', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M3.7 10.2A6.5 6.5 0 1 1 16.7 10.2A6.5 6.5 0 1 1 3.7 10.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M3.7 10.2A6.5 6.5 0 1 1 16.7 10.2A6.5 6.5 0 1 1 3.7 10.2Z',
      2.4,
    ),
    SymbolPart.line(SymbolTone.main, 'M15.7 15.7L20.2 20.2', 3),
  ]);

  /// Der eigene Standort.
  static const AppSymbol position = AppSymbol('position', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M5.6 12A6.4 6.4 0 1 1 18.4 12A6.4 6.4 0 1 1 5.6 12Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M5.6 12A6.4 6.4 0 1 1 18.4 12A6.4 6.4 0 1 1 5.6 12ZM12 2.9V5.4M12 18.6V21.1M2.9 12H5.4M18.6 12H21.1',
      2.2,
    ),
    SymbolPart(
      SymbolTone.main,
      'M9.3 12A2.7 2.7 0 1 1 14.7 12A2.7 2.7 0 1 1 9.3 12Z',
    ),
  ]);

  /// Eine Adresse.
  static const AppSymbol house = AppSymbol('house', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M10.9 3.1A1.7 1.7 0 0 1 13.1 3.1L21.2 9.9C22.2 10.8 21.6 12.4 20.3 12.4H19.6V19.4A1.8 1.8 0 0 1 17.8 21.2H6.2A1.8 1.8 0 0 1 4.4 19.4V12.4H3.7C2.4 12.4 1.8 10.8 2.8 9.9ZM9.3 21.2V15.2A1.2 1.2 0 0 1 10.5 14H13.5A1.2 1.2 0 0 1 14.7 15.2V21.2Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M9.3 21.2V15.2A1.2 1.2 0 0 1 10.5 14H13.5A1.2 1.2 0 0 1 14.7 15.2V21.2Z',
    ),
  ]);

  /// Gruß, Abschied und selbst wählen.
  static const AppSymbol hand = AppSymbol('hand', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M8.3 12.5V6.1M11.3 12V3.6M14.3 12V4.3M17.3 13V7.2',
      2.3,
    ),
    SymbolPart.line(SymbolTone.main, 'M8.9 17.2L4.2 12.6', 2.5),
    SymbolPart(
      SymbolTone.main,
      'M7.15 11.6H18.45V14.1C18.45 17 16.4 18.9 13.4 18.9H11.6C9.6 18.9 8.2 18 7.15 16.4Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M8.7 21A0.9 0.9 0 0 1 9.6 20.1H15.6A0.9 0.9 0 0 1 16.5 21V21.6A0.9 0.9 0 0 1 15.6 22.5H9.6A0.9 0.9 0 0 1 8.7 21.6Z',
    ),
  ]);

  /// Kein Netz.
  static const AppSymbol offline = AppSymbol('offline', <SymbolPart>[
    SymbolPart.line(SymbolTone.main, 'M2.6 9.4A13.4 13.4 0 0 1 21.4 9.4', 2.5),
    SymbolPart.line(SymbolTone.main, 'M6.2 13.6A8.2 8.2 0 0 1 14.6 11.7', 2.5),
    SymbolPart(
      SymbolTone.main,
      'M9.6 18.2A2.2 2.2 0 1 1 14 18.2A2.2 2.2 0 1 1 9.6 18.2Z',
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M16.8 15.2L21 19.4M21 15.2L16.8 19.4',
      2.4,
    ),
  ]);

  /// Etwas geht gerade nicht.
  static const AppSymbol warning = AppSymbol('warning', <SymbolPart>[
    SymbolPart(SymbolTone.light, 'M12 4.2L20.6 19.2H3.4Z'),
    SymbolPart.line(SymbolTone.main, 'M12 4.2L20.6 19.2H3.4Z', 2.4),
    SymbolPart.line(SymbolTone.main, 'M12 9.9V13.2', 2.3),
    SymbolPart(
      SymbolTone.main,
      'M10.7 16.4A1.3 1.3 0 1 1 13.3 16.4A1.3 1.3 0 1 1 10.7 16.4Z',
    ),
  ]);

  /// Zugang: Code und Konto.
  static const AppSymbol key = AppSymbol('key', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M3.7 8.2A4.5 4.5 0 1 1 12.7 8.2A4.5 4.5 0 1 1 3.7 8.2Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M3.7 8.2A4.5 4.5 0 1 1 12.7 8.2A4.5 4.5 0 1 1 3.7 8.2ZM11.5 11.5L20.2 20.2M16.2 16.2L18.9 13.5',
      2.6,
    ),
  ]);

  /// Warten.
  static const AppSymbol hourglass = AppSymbol('hourglass', <SymbolPart>[
    SymbolPart(
      SymbolTone.light,
      'M8.6 8H15.4C14.6 9.6 13 10.6 12 11.6C11 10.6 9.4 9.6 8.6 8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M7.4 19.6C7.4 17.6 9.8 16.2 12 15.6C14.2 16.2 16.6 17.6 16.6 19.6Z',
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M7.2 3.8V6.2C7.2 9.2 10.7 10 10.7 12S7.2 14.8 7.2 17.8V20.2M16.8 3.8V6.2C16.8 9.2 13.3 10 13.3 12S16.8 14.8 16.8 17.8V20.2',
      2,
    ),
    SymbolPart.line(SymbolTone.main, 'M5.2 3.4H18.8M5.2 20.6H18.8', 2.5),
  ]);

  /// Ungleiche Teams: Die Waage hängt schief.
  static const AppSymbol scales = AppSymbol('scales', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M12 3.4V20.4M8 20.6H16M4.9 8.8L19.1 5.2',
      2.3,
    ),
    SymbolPart.line(
      SymbolTone.main,
      'M2.6 15L4.9 8.8L7.2 15M16.8 11.4L19.1 5.2L21.4 11.4',
      1.3,
    ),
    SymbolPart(
      SymbolTone.light,
      'M1.4 14.6H8.4A3.5 3.5 0 0 1 1.4 14.6ZM15.6 11H22.6A3.5 3.5 0 0 1 15.6 11Z',
    ),
  ]);

  /// Zwei Teams und was mit ihnen zu tun hat.
  static const AppSymbol flags = AppSymbol('flags', <SymbolPart>[
    // Stange und Tuch in einem: Der helle Ton ist oft durchscheinend.
    SymbolPart(
      SymbolTone.light,
      'M13.5 9.9A1.1 1.1 0 0 1 14.9 8.8C17.1 8.4 18.7 10.2 21.2 9.5C21.7 9.4 22.1 9.7 22.1 10.2V15.2C22.1 15.6 21.9 15.9 21.5 16C19 16.7 17.6 15.4 15.7 15.7V20.9A1.1 1.1 0 0 1 13.5 20.9Z',
    ),
    SymbolPart(
      SymbolTone.main,
      'M3.4 3.8C6.4 2.6 8.6 4.8 11.9 3.9C12.5 3.7 13 4.1 13 4.7V11.4C13 11.9 12.7 12.2 12.3 12.3C8.9 13.3 6.6 11.1 3.4 12.3Z',
    ),
    SymbolPart.line(SymbolTone.main, 'M3.4 3.7V20.9', 2.4),
  ]);

  /// Termin.
  static const AppSymbol calendar = AppSymbol('calendar', <SymbolPart>[
    _sheet,
    _page,
    _rings,
    SymbolPart(
      SymbolTone.main,
      'M12.4 14.5A0.9 0.9 0 0 1 13.3 13.6H15.3A0.9 0.9 0 0 1 16.2 14.5V16.3A0.9 0.9 0 0 1 15.3 17.2H13.3A0.9 0.9 0 0 1 12.4 16.3Z',
    ),
  ]);

  /// Termin vorbei oder abgesagt.
  static const AppSymbol calendarOver = AppSymbol('calendarOver', <SymbolPart>[
    _sheet,
    _page,
    _rings,
    SymbolPart.line(
      SymbolTone.main,
      'M9.9 12.3L14.1 16.5M14.1 12.3L9.9 16.5',
      2.1,
    ),
  ]);
  static const SymbolPart _sheet = SymbolPart(
    SymbolTone.main,
    'M5.4 4.2H18.6A2.4 2.4 0 0 1 21 6.6V19A2.4 2.4 0 0 1 18.6 21.4H5.4A2.4 2.4 0 0 1 3 19V6.6A2.4 2.4 0 0 1 5.4 4.2ZM5.2 9.6H18.8V18.3A0.9 0.9 0 0 1 17.9 19.2H6.1A0.9 0.9 0 0 1 5.2 18.3Z',
  );
  static const SymbolPart _page = SymbolPart(
    SymbolTone.light,
    'M5.2 9.6H18.8V18.3A0.9 0.9 0 0 1 17.9 19.2H6.1A0.9 0.9 0 0 1 5.2 18.3Z',
  );
  static const SymbolPart _rings = SymbolPart.line(
    SymbolTone.main,
    'M8 2.9V5M16 2.9V5',
    2.2,
  );

  /// Gästeliste.
  static const AppSymbol guestList = AppSymbol('guestList', <SymbolPart>[
    SymbolPart.line(
      SymbolTone.main,
      'M12.2 5.8H20.6M12.2 12H20.6M12.2 18.2H20.6',
      2.6,
    ),
    SymbolPart.line(
      SymbolTone.light,
      'M3.1 5.6L5 7.5L8.4 3.9M3.1 11.8L5 13.7L8.4 10.1M3.1 18L5 19.9L8.4 16.3',
      2.2,
    ),
  ]);

  /// Das Handy.
  static const AppSymbol phone = AppSymbol('phone', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M8.4 1.9H15.6A2.6 2.6 0 0 1 18.2 4.5V19.5A2.6 2.6 0 0 1 15.6 22.1H8.4A2.6 2.6 0 0 1 5.8 19.5V4.5A2.6 2.6 0 0 1 8.4 1.9ZM8 5.2H16V16.8H8Z',
    ),
    SymbolPart(SymbolTone.light, 'M8 5.2H16V16.8H8Z'),
    SymbolPart(
      SymbolTone.light,
      'M10.8 19.4A1.2 1.2 0 1 1 13.2 19.4A1.2 1.2 0 1 1 10.8 19.4Z',
    ),
  ]);

  /// Das Los.
  static const AppSymbol dice = AppSymbol('dice', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M6.4 3H17.6A3.4 3.4 0 0 1 21 6.4V17.6A3.4 3.4 0 0 1 17.6 21H6.4A3.4 3.4 0 0 1 3 17.6V6.4A3.4 3.4 0 0 1 6.4 3Z$_pips',
    ),
    SymbolPart(SymbolTone.light, _pips),
  ]);
  static const String _pips =
      'M6 7.9A1.9 1.9 0 1 1 9.8 7.9A1.9 1.9 0 1 1 6 7.9ZM14.2 7.9A1.9 1.9 0 1 1 18 7.9A1.9 1.9 0 1 1 14.2 7.9ZM10.1 12A1.9 1.9 0 1 1 13.9 12A1.9 1.9 0 1 1 10.1 12ZM6 16.1A1.9 1.9 0 1 1 9.8 16.1A1.9 1.9 0 1 1 6 16.1ZM14.2 16.1A1.9 1.9 0 1 1 18 16.1A1.9 1.9 0 1 1 14.2 16.1Z';

  /// Selbst einteilen.
  static const AppSymbol pencil = AppSymbol('pencil', <SymbolPart>[
    SymbolPart(
      SymbolTone.main,
      'M13.6 5.6L18.4 10.4L9.2 19.6C9 19.8 8.7 20 8.4 20.1L4.2 21.3C3.3 21.6 2.4 20.7 2.7 19.8L3.9 15.6C4 15.3 4.2 15 4.4 14.8Z',
    ),
    SymbolPart(
      SymbolTone.light,
      'M14.9 4.3L16.2 3A2 2 0 0 1 19 3L21 5A2 2 0 0 1 21 7.8L19.7 9.1Z',
    ),
  ]);

  /// Alle, für Tests und Übersichten.
  static const List<AppSymbol> all = <AppSymbol>[
    star,
    magnifier,
    position,
    house,
    hand,
    offline,
    warning,
    key,
    hourglass,
    scales,
    flags,
    calendar,
    calendarOver,
    guestList,
    phone,
    dice,
    pencil,
  ];
}
