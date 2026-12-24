/// Ein Buchrücken im Bücherregal, `02_Frontend/app/screen-wallet.jsx:958-1010`.
///
/// ## Nicht `WltBookSpine`, und das ist der Punkt
///
/// Dieselbe Datei enthält eine Funktion `WltBookSpine` (`:381-459`), die
/// genau das zu sein scheint: ein Buchrücken als eigene Komponente, mit
/// Papierkorn, einem eingeprägten `FACT`-Stempel und der Bandnummer über
/// `t('wallet.bandLabel')`. **Sie wird nirgends aufgerufen.** Gemessen über
/// alle `*.jsx` der PWA: die einzige Fundstelle ist ihre
/// eigene Definition. `WltLibraryView` zeichnet den Rücken direkt im Gitter,
/// mit anderen Maßen (165 bis 215 statt 178 bis 250), anderem Goldband
/// (6 statt 8 Pixel), weißem statt cremefarbenem Titel und ohne Korn und
/// Stempel.
///
/// Nachgebaut ist die **lebende** Fassung. Registriert als E-76, samt der
/// zweiten Leiche derselben Datei (`WltCityVolumeView_REMOVED`, 330 Zeilen).
///
/// ## Was der ausgebaute Zwilling verrät
///
/// Er hätte die Bandnummer so gebaut:
/// `t('wallet.bandLabel', lang).replace('{n}', …).replace('Band', '№').replace('Vol.', '№')`.
/// Der Schlüssel wird geholt, gefüllt, und dann wird sein einziges Wort durch
/// ein Zeichen ersetzt. Übrig bleibt in jeder Sprache „№ 3". Die lebende
/// Fassung schreibt gleich `№ {volNo}` hin und braucht den Schlüssel nicht;
/// das ist die ehrlichere von beiden, und sie ist die, die hier steht.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_geometry.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/library_spine_ink.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_sticker_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie weit der Rücken mit der Systemschrift wächst.
TextScaler librarySpineScaler(BuildContext context) => MediaQuery.textScalerOf(
  context,
).clamp(maxScaleFactor: librarySpineMaxTextScale);

/// Um wie viel höher Buch und Leerplatz damit werden. Gemessen an der Schrift auf
/// dem Rücken: Android vergrößert kleine Schrift stärker als große Maße.
double librarySpineGrowth(BuildContext context) =>
    librarySpineScaler(context).scale(10) / 10;

/// Ein Band auf dem Regal.
class LibraryBookSpine extends ConsumerWidget {
  /// Erzeugt einen Buchrücken für [volume].
  const LibraryBookSpine({
    required this.volume,
    required this.volumeNumber,
    this.onTap,
    super.key,
  });

  /// Die Kennung eines Buchrückens, für Tests und für das Tutorial.
  static Key spineKey(String cityKey) => Key('library-spine-$cityKey');

  /// Die Kennung der Sticker auf einem Rücken (P44d), für Tests.
  static Key stickersKey(String cityKey) =>
      Key('library-spine-stickers-$cityKey');

  /// Der Band, der hier steht.
  final LibraryVolume volume;

  /// Die Nummer auf dem Rücken, siehe [libraryVolumeNumber].
  final int volumeNumber;

  /// Was beim Antippen passiert.
  ///
  /// `null` ist erlaubt und heißt „noch kein Ziel": das Stadt-Cover ist
  /// Schritt 46, die Kapitelliste Schritt 47. Ein Rücken ohne Ziel bleibt
  /// tippbar aussehend, tut aber nichts, statt in einen halben Bildschirm zu
  /// führen.
  final VoidCallback? onTap;

  /// Der Innenabstand, `10px 0 8px` (`screen-wallet.jsx:971`).
  static const EdgeInsets padding = EdgeInsets.only(top: 10, bottom: 8);

  /// Der Abstand um den Titel, `6px 0 10px` (`screen-wallet.jsx:988`).
  static const EdgeInsets titleMargin = EdgeInsets.only(top: 6, bottom: 10);

  /// Der Innenabstand der Zählerplatte, `3px 0` (`screen-wallet.jsx:994`).
  static const EdgeInsets counterPadding = EdgeInsets.symmetric(vertical: 3);

  /// Der Abstand über der Bandnummer (`screen-wallet.jsx:1004`).
  static const double volumeNumberSpacing = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Das Buch wächst mit der Schrift darauf, sonst bliebe dem Titel bei der
    // größten weniger Platz als bei der kleinsten.
    final double height =
        librarySpineGrowth(context) *
        libraryBookHeight(collected: volume.collected, total: volume.total);
    final AppStrings strings = ref.watch(appStringsProvider);
    final String name = volume.nameIn(strings.language.code);
    final String label = strings.text(
      'wallet.shelfVolumeLabel',
      params: <String, String>{
        'city': name,
        'collected': '${volume.collected}',
        'total': '${volume.total}',
      },
    );
    final LibrarySpineInk ink = librarySpineInkOn(_color(volume.palette.color));
    final List<LibrarySticker> stickers =
        ref.watch(libraryStickersProvider)[volume.cityKey] ??
        const <LibrarySticker>[];

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: librarySpineMaxTextScale,
      child: _spine(name, label, ink, stickers, height),
    );
  }

  Widget _spine(
    String name,
    String label,
    LibrarySpineInk ink,
    List<LibrarySticker> stickers,
    double height,
  ) => Semantics(
    container: true,
    onTap: onTap,
    button: true,
    label: label,
    // **`excludeSemantics` ist die Entsprechung von `aria-label`.** In HTML
    // *ersetzt* das Attribut den Inhalt für Hilfstechnik, es ergänzt ihn
    // nicht. Ohne diese Zeile lägen Titel, Zähler und Bandnummer als eigene
    // Knoten darunter, und ein Screenreader läse den Satz und danach die
    // Bruchteile noch einmal einzeln vor.
    excludeSemantics: true,
    child: TapArea(
      onTap: onTap,
      child: Container(
        key: spineKey(volume.cityKey),
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: libraryBookRadius,
          boxShadow: const <BoxShadow>[libraryBookShadow],
          gradient: LinearGradient(
            // `90deg` in CSS zeigt nach rechts.
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: libraryBookGradientStops,
            colors: <Color>[
              _color(volume.palette.colorDk),
              _color(volume.palette.color),
              _color(volume.palette.color),
              _color(volume.palette.colorLt),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            _ribbon(),
            // P44d: höchstens zwei gekaufte Sticker unter dem Goldband
            // (`spineStickers.slice(0, 2)`, `screen-wallet.jsx:1018`).
            if (stickers.isNotEmpty)
              Padding(
                key: stickersKey(volume.cityKey),
                padding: const EdgeInsets.only(top: 5),
                child: Column(
                  spacing: 3,
                  children: <Widget>[
                    for (final LibrarySticker sticker in stickers.take(2))
                      LibraryStickerBadge.spine(sticker),
                  ],
                ),
              ),
            Expanded(child: _title(name, ink)),
            _counterPlate(ink),
            const SizedBox(height: volumeNumberSpacing),
            _volumeNumber(ink),
          ],
        ),
      ),
    ),
  );

  Widget _ribbon() => Container(
    height: libraryBookRibbonHeight,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        stops: libraryBookRibbonStops,
        colors: libraryBookRibbonColors,
      ),
    ),
  );

  Widget _title(String name, LibrarySpineInk ink) => Padding(
    padding: titleMargin,
    child: Center(
      // `writing-mode: vertical-rl` plus `rotate(180deg)`
      // (`screen-wallet.jsx:984-985`) liest von unten nach oben. Drei
      // Vierteldrehungen sind genau das; `quarterTurns: 1` liefe von oben
      // nach unten und wäre auf einem Buchrücken die andere Leserichtung.
      child: RotatedBox(
        quarterTurns: 3,
        // Ein langer Name wird kleiner statt gekürzt: „GÖTTING…“ ist kein Ort.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name.toUpperCase(),
            maxLines: 1,
            style: TextStyle(
              fontFamily: FactFont.display,
              fontWeight: FontWeight.w900,
              fontSize: 13,
              letterSpacing: 1,
              color: ink.text,
              shadows: ink.shadows,
            ),
          ),
        ),
      ),
    ),
  );

  /// Der Zähler. In der Quelle ist `/gesamt` mit Deckkraft 0,55 blasser
  /// (`screen-wallet.jsx:999`, 2,7 : 1); seit J47 deckend, ein Text.
  Widget _counterPlate(LibrarySpineInk ink) => FractionallySizedBox(
    widthFactor: libraryCounterPlateWidthFactor,
    child: Container(
      padding: counterPadding,
      decoration: BoxDecoration(
        color: ink.plate,
        border: Border.symmetric(horizontal: BorderSide(color: ink.plateLine)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${volume.collected}/${volume.total}',
          maxLines: 1,
          style: TextStyle(
            fontFamily: FactFont.mono,
            fontWeight: FontWeight.w600,
            fontSize: 11,
            letterSpacing: 0.3,
            height: 1,
            color: ink.text,
          ),
        ),
      ),
    ),
  );

  /// Die Bandnummer, in der Quelle Weiß mit Deckkraft 0,55 (`:1006`).
  ///
  /// Das № gibt es nur in Nunito SemiBold (E-841).
  Widget _volumeNumber(LibrarySpineInk ink) => Text.rich(
    TextSpan(
      children: <InlineSpan>[
        const TextSpan(
          text: '№',
          style: TextStyle(fontFamily: FactFont.display),
        ),
        TextSpan(text: ' $volumeNumber'),
      ],
    ),
    style: TextStyle(
      fontFamily: FactFont.mono,
      fontWeight: FontWeight.w600,
      // Die Quelle hat 9.
      fontSize: 11,
      letterSpacing: 0.2,
      color: ink.text,
    ),
  );

  /// Wandelt ein `#RRGGBB` aus der erzeugten Palette in eine Farbe.
  ///
  /// Die Palette hält die Werte als Zeichenkette, weil sie eine wörtliche
  /// Abschrift der Quelle ist und `dart:ui` in `application` nichts zu suchen
  /// hätte. Die Umwandlung gehört deshalb hierher.
  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}
