/// Die Farben und Maße der Buchseite,
/// `02_Frontend/app/screen-wallet.jsx:1413-1824` (`WltBookPageView`).
///
/// ## Buchpapier ist ein eigener Satz Farben
///
/// `wltUseTok` (`:232-236`) definiert vier Werte, die es nur im Lesemodus
/// gibt: `bookBg`, `bookFooter`, `bookInk`, `bookInk2`. Sie stehen in keiner
/// CSS-Variable, weil sie kein anderer Bildschirm benutzt: es ist die Farbe
/// von altem Papier, und die soll nirgends sonst auftauchen. Dieselbe
/// Aufteilung wie in `library_look.dart`, deren Kopf sie begründet.
///
/// ## Ein rotes Dunkel, das aus dem Prototyp stammt
///
/// Der Lesemodus setzt sich drei eigene Marken-Konstanten (`:1562`):
///
/// ```js
/// const BRAND = '#E8380D', BRAND_LT = '#FF6B3D', BRAND_DK = '#B82707';
/// ```
///
/// Die ersten zwei sind `FactColors.red` und `FactColors.redLight`. Die dritte
/// **nicht**: `FactColors.redDark` ist `#A82508`. Nachgesehen, woher der
/// Unterschied kommt, und die Antwort ist eindeutig: `#B82707` ist
/// `--brand-dk` in den Entwurfsdateien des Reiseführers (`variants.html:15`,
/// `wallet-final.html:12`, `wallet-variants.html:12`), `#A82508` ist es in
/// `styles.css`, und jeder andere Bildschirm nimmt die CSS-Variable. Der
/// Reiseführer trägt also den Wert seines Prototyps weiter, während der Rest
/// der App umgestellt hat.
///
/// **Genommen wird trotzdem `#B82707`**, und der Grund ist nicht Parität um
/// ihrer selbst willen: derselbe Wert ist in der Quelle die dritte
/// Stützstelle im Verlauf der Kopfkarte (hier abgedunkelt, P58, J47). Zwei
/// verschiedene Rot-Dunkel innerhalb eines Bildschirms wären der schlechtere
/// Zustand als eines, das um vier Prozent von der Variable abweicht.
/// Aufgenommen als Fund an der Quelle.
///
/// ## Deckkraft nach Ganzzahl
///
/// Wie in `library_look.dart`: CSS rechnet `rgba(…, 0.30)` als Bruch, Flutter
/// als Byte. `0.30 * 255 = 76,5 → 77 = 0x4D`.
library;

import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:flutter/material.dart';

/// Das Rot des Lesemodus, `BRAND` (`screen-wallet.jsx:1562`).
///
/// Gleich `FactColors.red`. Steht hier als Name, damit die drei Marken-Werte
/// des Bildschirms beieinander liegen und der abweichende dritte nicht wie ein
/// Versehen aussieht.
const Color libraryReaderBrand = Color(0xFFE8380D);

/// Das helle Rot, `BRAND_LT` (`screen-wallet.jsx:1562`).
const Color libraryReaderBrandLight = Color(0xFFFF6B3D);

/// Das dunkle Rot, `BRAND_DK` (`screen-wallet.jsx:1562`).
///
/// Weicht von `FactColors.redDark` ab. Warum, steht im Kopf dieser Datei.
const Color libraryReaderBrandDark = Color(0xFFB82707);

/// Der Verlauf unter weißer Schrift: Zurück und die beiden Blätter-Knöpfe
/// (P67, E-190).
///
/// Die Quelle nimmt [libraryReaderBrandLight] nach [libraryReaderBrand]
/// (`:1601`, `:1768`). Weiß darauf misst 3,2 : 1 am hellen Ende, 3,7 in der
/// Mitte. J45 hat für rote Flächen mit weißer Schrift `FactColors.redFill`
/// entschieden (`#DC360D`, Weiß 4,6); der Verlauf läuft deshalb von dort
/// nach [libraryReaderBrandDark], dem dunklen Rand der Knöpfe (Weiß 6,0).
/// Der Rand bleibt, wie er war.
const List<Color> libraryReaderButtonColors = <Color>[
  Color(0xFFDC360D),
  libraryReaderBrandDark,
];

/// Die rote Pille mit [libraryReaderButtonColors]: Zurück, Blättern und „Auf der
/// Karte suchen“.
BoxDecoration libraryRedPillDecoration({
  List<BoxShadow> shadows = const <BoxShadow>[],
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(999),
  border: Border.all(color: libraryReaderBrandDark),
  gradient: const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: libraryReaderButtonColors,
  ),
  boxShadow: shadows,
);

/// Die Farben der Buchseite, hell und dunkel.
@immutable
final class LibraryReaderPalette {
  /// Erzeugt eine Palette.
  const LibraryReaderPalette({
    required this.page,
    required this.footer,
    required this.ink,
    required this.ink2,
    required this.metaInk,
    required this.imageFrame,
    required this.imageGround,
  });

  /// Die hellen Werte (`screen-wallet.jsx:232-236`, `isLight`).
  static const LibraryReaderPalette light = LibraryReaderPalette(
    page: Color(0xFFF7F1E6),
    footer: Color(0xFFEDE4CC),
    ink: Color(0xFF1A1208),
    ink2: Color(0xFF2A1E10),
    metaInk: Color(0xFF5C4A30),
    imageFrame: Color(0xFFFFFFFF),
    imageGround: Color(0xFFEFE6D6),
  );

  /// Die dunklen Werte (`screen-wallet.jsx:232-236`).
  static const LibraryReaderPalette dark = LibraryReaderPalette(
    page: Color(0xFF1C1712),
    footer: Color(0xFF141008),
    ink: Color(0xFFF0EAD8),
    ink2: Color(0xFFC8B898),
    metaInk: Color(0xFFC8B898),
    imageFrame: Color(0xFF2A231C),
    imageGround: Color(0xFF2A231C),
  );

  /// Die Fläche der Seite, `bookBg`.
  final Color page;

  /// Die Fläche der Fußleiste, `bookFooter`.
  final Color footer;

  /// Die kräftige Textfarbe, `bookInk`.
  final Color ink;

  /// Die Textfarbe des Fließtexts, `bookInk2`.
  final Color ink2;

  /// Die Seitenzahl und ihr Balken in der Fußleiste, `metaInk`.
  final Color metaInk;

  /// Der Rand um das Bild zur Geschichte.
  final Color imageFrame;

  /// Die Fläche hinter dem Bild, solange es lädt.
  final Color imageGround;

  /// Die Palette zu [brightness].
  ///
  /// Dieselbe Bauform wie `FactDetailPalette.of`: die Helligkeit kommt aus dem
  /// Theme und nicht aus einem eigenen Schalter.
  static LibraryReaderPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Eine Stadtfarbe als Schrift auf [ground] (P67, E-190, J64).
  ///
  /// Die Quelle setzt Kategorie, Titel und Initiale in Stadtfarbe auf das
  /// Papier, im dunklen Theme also Dunkelblau auf Dunkelbraun (bis 1,05 : 1
  /// im Einband Tinte). Die Stadtfarbe bleibt, wo sie reicht, und bekommt
  /// sonst gerade so viel Weiß beigemischt (auf hellem Papier Schwarz), bis
  /// sie [minimum] erreicht. [ground] ist [page], außer unter einer getönten
  /// Pille.
  Color cityInk(
    Color city, {
    Color? ground,
    double minimum = readableTextContrast,
  }) => readableInkOn(city, grounds: <Color>[ground ?? page], minimum: minimum);
}

/// Die Breite des Buchrückens am linken Rand (`screen-wallet.jsx:1576`).
const double libraryReaderSpineWidth = 11;

/// Die Stützstellen des Buchrücken-Verlaufs (`screen-wallet.jsx:1577`).
///
/// `90deg` mit der mittleren Farbe bei 55 Prozent, also von links nach rechts:
/// Stadt-Dunkel, Stadt, Stadt-Dunkel.
const List<double> libraryReaderSpineStops = <double>[0, 0.55, 1];

/// Die Breite des Seitenschattens am rechten Rand
/// (`screen-wallet.jsx:1582`).
const double libraryReaderCurlWidth = 18;

/// Die Farben des Seitenschattens (`screen-wallet.jsx:1583`).
///
/// `transparent`, dann zwei Schwarztöne: `0.04 * 255 = 10,2 → 10 = 0x0A` und
/// `0.09 * 255 = 22,95 → 23 = 0x17`.
const List<Color> libraryReaderCurlColors = <Color>[
  Color(0x00000000),
  Color(0x0A000000),
  Color(0x17000000),
];

/// Die Stützstellen zu [libraryReaderCurlColors] (`screen-wallet.jsx:1583`).
const List<double> libraryReaderCurlStops = <double>[0, 0.55, 1];

/// Der Innenabstand der Seite, `22px` rechts und `26px` links.
///
/// Oben rechnet die Quelle mit der Statusleiste (`48px`). Hier kommt sie vom
/// Gerät dazu, wie beim Buchdeckel mit etwas Luft.
const EdgeInsets libraryReaderPagePadding = EdgeInsets.fromLTRB(26, 4, 22, 16);

/// Der Abstand unter der Kopfreihe, `22px`. Zwei davon gehören zu den
/// Tippflächen (`libraryTapMargin`).
const double libraryReaderHeaderGap = 20;

/// Die Seitenlänge des Kopfhörer-Knopfs (`screen-wallet.jsx:1626`).
const double libraryReaderListenSize = 44;

/// Die Schriftgröße des Titels (`screen-wallet.jsx:1637`).
const double libraryReaderTitleSize = 27;

/// Die Drehung des Titels in Grad (`screen-wallet.jsx:1640`).
///
/// `rotate(-0.4deg)`, umgerechnet in Bogenmaß beim Gebrauch.
const double libraryReaderTitleTiltDegrees = -0.4;

/// Der Abstand unter dem Titel (`screen-wallet.jsx:1636`).
const double libraryReaderTitleGap = 22;

/// Die Schriftgröße aller vier Absätze.
const double libraryReaderBodySize = 16;

/// Die Zeilenhöhe des Fließtexts (`screen-wallet.jsx:1645`).
const double libraryReaderBodyHeight = 1.65;

/// Der Abstand zwischen zwei Absätzen (`screen-wallet.jsx:1655`).
const double libraryReaderParagraphGap = 14;

/// Die Breite des Balkens links am vierten Absatz
/// (`screen-wallet.jsx:1665`).
const double libraryReaderQuoteBarWidth = 3;

/// Der Abstand zwischen Balken und Text am vierten Absatz
/// (`screen-wallet.jsx:1665`).
const double libraryReaderQuoteGap = 14;

/// Die Schriftgröße der Initiale. Die Quelle hat 64 (`screen-wallet.jsx:1649`)
/// und ragt damit über die erste Zeile hinaus. 52 geht genau von der Oberkante
/// der ersten bis zur Grundlinie der zweiten (P121, E-517).
const double libraryReaderDropCapSize = 52;

/// Die Zeilenhöhe der Initiale. Klein, damit ihr Kasten in die zwei Zeilen
/// passt; gemalt wird der Buchstabe nach oben darüber hinaus.
const double libraryReaderDropCapHeight = 0.45;

/// Der Abstand zwischen Initiale und Text. Die Quelle hat 8
/// (`screen-wallet.jsx:1649`), das liest sich als „D ie“.
const double libraryReaderDropCapGap = 4;

/// Um diesen Anteil ihrer Größe rückt die Initiale nach links. Ein großer
/// Buchstabe bringt so viel Luft an der Seite mit und stünde sonst eingerückt.
const double libraryReaderDropCapInset = 0.045;

/// Die Mindesthöhe der Fußleiste (`screen-wallet.jsx:1762`).
const double libraryReaderFooterHeight = 78;

/// Der Innenabstand der Fußleiste, `10px 16px 14px`. Unten gilt der Rand des
/// Geräts, wenn er größer ist.
const EdgeInsets libraryReaderFooterPadding = EdgeInsets.fromLTRB(
  16,
  10,
  16,
  14,
);

/// Die Breite des Fortschrittsbalkens in der Fußleiste
/// (`screen-wallet.jsx:1782`).
const double libraryReaderProgressWidth = 64;

/// Die Höhe des Fortschrittsbalkens (`screen-wallet.jsx:1782`).
const double libraryReaderProgressHeight = 3;

/// Die Rinne des Fortschrittsbalkens (`screen-wallet.jsx:1782`).
///
/// `rgba(140,100,40,0.18)`, also `0.18 * 255 = 45,9 → 46 = 0x2E`.
const Color libraryReaderProgressTrackColor = Color(0x2E8C6428);

/// Die Deckkraft eines Blätter-Knopfs am Ende der Folge
/// (`screen-wallet.jsx:1772`).
const double libraryReaderDisabledOpacity = 0.3;

/// Ab welcher Strecke ein Wischen als Blättern gilt
/// (`screen-wallet.jsx:1537`).
const double libraryReaderSwipeThreshold = 50;

/// Der linke Anteil der Seite, der zurückblättert
/// (`screen-wallet.jsx:1547`).
const double libraryReaderTapZoneStart = 0.28;

/// Ab welchem Anteil nach rechts weitergeblättert wird
/// (`screen-wallet.jsx:1548`).
const double libraryReaderTapZoneEnd = 0.72;
