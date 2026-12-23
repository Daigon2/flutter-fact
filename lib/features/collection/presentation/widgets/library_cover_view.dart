/// Das Stadt-Cover des Reiseführers,
/// `02_Frontend/app/screen-wallet.jsx:460-616` (`WltCoverView`).
///
/// Der zweite der drei Zustände: ein aufgeschlagener Buchdeckel mit
/// Illustration, Titelblock, zwei Kennzahlen und dem Weg in die Kapitel.
///
/// ## Der ganze Deckel ist der Knopf
///
/// `handleCoverClick` (`:473-476`) führt in die Kapitel, **außer** der Tipp
/// traf ein Element mit `data-cover-interactive="1"`. Die Quelle löst das über
/// die DOM-Hierarchie: der Zurück-Pfeil, die Weiterlesen-Pille und der
/// Intro-Knopf tragen das Attribut und rufen zusätzlich `stopPropagation()`.
///
/// **In Flutter ist das umgekehrt und einfacher.** Ein Tipp geht an den
/// innersten Erkenner, der ihn beansprucht; ein `GestureDetector` um alles
/// bekommt ihn nur, wenn kein Kind zugegriffen hat. Das Attribut braucht
/// deshalb keine Entsprechung, und `stopPropagation` auch nicht. Der Knopf
/// „Alle Kapitel" ist in der Quelle bewusst **ohne** das Attribut (`:574`),
/// weil er dasselbe tut wie der Deckel; hier hat er trotzdem seinen eigenen
/// Erkenner, damit die Vorlesehilfe ihn benennen kann.
///
/// ## Zwei Teile fehlen, beide aus dem Grund der Quelle selbst
///
/// * Die **Weiterlesen-Pille** (`:561-573`) hängt an `Storage.getLastRead()`.
///   Einen Leseverlauf gibt es nicht, und die Quelle zeigt die Pille nur bei
///   `{lastFact && …}`. Siehe `collection_page.dart`.
/// * Der **Intro-Knopf** ist seit P63 da ([onReplayIntro]), zusammen mit der
///   Lücken-Zeile eines leeren Bands und „Schon gelesen“ ([readSlot]).
/// * Die Kachel **„seit"** zeigt ein Datum aus dem Leseverlauf und fehlt, bis es
///   das gibt (J114, E-335). Die Quelle zeigt ohne Verlauf `—`; das las sich
///   wie ein Fehler. Ihre beiden Texte bleiben für später im Bestand.
///
/// ## Das Jahr kommt von außen
///
/// `new Date().getFullYear()` (`:548`) steht in der Untertitelzeile. Als
/// Parameter mit `DateTime.now().year` als Vorgabe: `docs/engineering/testing.md`
/// verlangt, Zeit zu kontrollieren, und ein Test, der die Jahreszahl des
/// laufenden Systems erwartet, wird am 1. Januar rot.
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_illustrations.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_sticker_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Buchdeckel einer Stadt.
class LibraryCoverView extends ConsumerWidget {
  /// Erzeugt das Cover für [volume].
  const LibraryCoverView({
    required this.volume,
    required this.startedChapters,
    this.onBack,
    this.onOpenChapters,
    this.year,
    this.sealed = false,
    this.onFindOnMap,
    this.onReplayIntro,
    this.readSlot,
    super.key,
  });

  /// Der Weg zur Karte aus der Lücken-Zeile eines leeren Bands (P63,
  /// `screen-wallet.jsx:543-545`). Ohne ihn steht die Zeile nicht da.
  final VoidCallback? onFindOnMap;

  /// Das Willkommens-Intro der Stadt noch einmal (P63, `:566-582`). `null`
  /// heißt: die Stadt hat keines, der Knopf fehlt.
  final VoidCallback? onReplayIntro;

  /// „Schon gelesen“ (P63, `:583-590`). Gehört `daily`; die App-Komposition
  /// reicht es hinein (Regel 8).
  final Widget? readSlot;

  /// Die Kennung des Intro-Knopfes, für Tests.
  static const Key introKey = Key('library-cover-intro');

  /// Die Kennung des Deckels, für Tests.
  static const Key coverKey = Key('library-cover');

  /// Die Kennung des Zurück-Wegs, für Tests.
  static const Key backKey = Key('library-cover-back');

  /// Die Kennung des Knopfes „Alle Kapitel", für Tests.
  static const Key chaptersKey = Key('library-cover-chapters');

  /// Die Kennung einer Kennzahl-Kachel, für Tests.
  static Key statKey(String name) => Key('library-cover-stat-$name');

  /// Der Band, dessen Deckel das ist.
  final LibraryVolume volume;

  /// Wie viele der sechs Kapitel angefangen sind.
  ///
  /// `chaptersCount = cats.filter(c => c.collected > 0).length` (`:467`).
  /// Kommt als Zahl herein und nicht als Kapitelliste: der Deckel zeigt nur
  /// sie, und die Liste selbst gehört Schritt 47.
  final int startedChapters;

  /// Zurück ins Regal (`onBack`, `:513`).
  final VoidCallback? onBack;

  /// In die Kapitelliste (`onShowChapters`, `:475` und `:574`).
  ///
  /// `null` heißt „keine Kapitelliste angeschlossen": der Deckel bleibt dann
  /// still statt
  /// in einen halben Bildschirm zu führen.
  final VoidCallback? onOpenChapters;

  /// Das Jahr in der Untertitelzeile, siehe den Kopf dieser Datei.
  final int? year;

  /// Ob die Stadt das Stadtsiegel hat (P62). Dann steht der Stempel auf der
  /// Illustration (`screen-wallet.jsx:479-487`). Die Angabe kommt vom Server
  /// über die Route; das Reisebuch kennt keine Medaillen.
  final bool sealed;

  /// Die Kennung des Stempels, für Tests.
  static const Key sealKey = Key('library-cover-seal');

  /// Die Kennung der Sticker-Reihe (P44d), für Tests.
  static const Key stickersKey = Key('library-cover-stickers');

  /// Wie viel Höhe die Illustration bekommt (`height: '58%'`, `:481`).
  static const double illustrationHeightFactor = 0.58;

  /// Die Breite des Buchrückens am linken Rand (`width: 14`, `:504`).
  static const double spineWidth = 14;

  /// Die Höhe des Goldbands am Kopf (`height: 6`, `:510`).
  static const double topBandHeight = 6;

  /// Die Höhe der Goldlinie am Fuß (`height: 3`, `:604`).
  static const double bottomRuleHeight = 3;

  /// Die Deckkraft der Goldlinie am Fuß (`opacity: 0.6`, `:606`).
  static const double bottomRuleOpacity = 0.6;

  /// Wie weit der Textblock in die Illustration hineinragt
  /// (`marginTop: '-24px'`, `:519`).
  static const double textOverlap = 24;

  /// Die Schrift der kleinen Zeilen: Bandnummer, „Meine Reise“ und die Wörter
  /// unter den Zahlen.
  ///
  /// **Abweichung von der Quelle** (J36, E-128). Die nimmt `colorLt` mit 40 bis
  /// 60 Prozent Deckkraft, bei Göttingen also Lila auf dunklem Lila. Gemessen über
  /// alle Städte 1,4 bis 2,9 zu 1, jetzt mindestens 5,0.
  static const Color smallTextColor = Color(0xD9FFFFFF);

  /// Die Größe dieser Zeilen. Die Quelle hat 7.5, 8.5 und 6.5.
  static const double smallTextSize = 8.5;

  /// Der Innenabstand des Textblocks, `0 18px 28px 22px` (`:519`).
  static const EdgeInsets textPadding = EdgeInsets.fromLTRB(22, 0, 18, 28);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Color dark = _color(volume.palette.colorDk);
    final Color mid = _color(volume.palette.color);
    final Color light = _color(volume.palette.colorLt);
    final List<LibrarySticker> stickers =
        ref.watch(libraryStickersProvider)[volume.cityKey] ??
        const <LibrarySticker>[];

    return Semantics(
      button: true,
      label: strings.text('wallet.openChapters'),
      child: GestureDetector(
        onTap: onOpenChapters,
        child: ColoredBox(
          key: coverKey,
          color: dark,
          child: Stack(
            children: <Widget>[
              SingleChildScrollView(
                child: Stack(
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _illustration(
                          context,
                          strings,
                          dark,
                          mid,
                          light,
                          stickers,
                        ),
                        Transform.translate(
                          offset: const Offset(0, -textOverlap),
                          child: _textBlock(strings, light),
                        ),
                      ],
                    ),
                    _back(strings),
                  ],
                ),
              ),
              _spine(dark, mid),
              _topBand(dark),
              _bottomRule(dark),
            ],
          ),
        ),
      ),
    );
  }

  /// Die obere Fläche: Silhouette, Verlauf darüber, Tipp-Hinweis.
  Widget _illustration(
    BuildContext context,
    AppStrings strings,
    Color dark,
    Color mid,
    Color light,
    List<LibrarySticker> stickers,
  ) => SizedBox(
    // `height: '58%'` bezieht sich in der Quelle auf die Höhe des
    // Bildschirms, nicht auf den Inhalt. Genommen wird deshalb die Höhe des
    // Kastens, in dem das Cover steht.
    height: MediaQuery.sizeOf(context).height * illustrationHeightFactor,
    child: ClipRect(
      child: Stack(
        children: <Widget>[
          LibraryCityIllustration(
            cityKey: volume.cityKey,
            dark: dark,
            mid: mid,
            light: light,
          ),
          // `linear-gradient(to bottom, transparent 25%, colorDk 100%)`
          // (`:485`): erst ab einem Viertel Höhe fängt der Verlauf an, das
          // obere Viertel bleibt unangetastet.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const <double>[0.25, 1],
                colors: <Color>[const Color(0x00000000), dark],
              ),
            ),
            child: const SizedBox.expand(),
          ),
          if (sealed) _sealStamp(strings),
          if (stickers.isNotEmpty)
            Positioned(
              key: stickersKey,
              top: 62,
              right: 16,
              child: IgnorePointer(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: <Widget>[
                    for (int i = 0; i < stickers.length; i++)
                      LibraryStickerBadge.cover(stickers[i], index: i),
                  ],
                ),
              ),
            ),
          Positioned(
            bottom: 12,
            right: 16,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x73000000),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '📖 ${strings.text('wallet.tapToOpen')}',
                  style: FactTypography.heading.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    color: const Color(0xE6FFFFFF),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// Der Stempel (P62), `screen-wallet.jsx:479-487`: schräg, doppelter
  /// goldener Rand, gelbe Schrift auf dunklem Schleier.
  ///
  /// Der Text ist „Stadtsiegel“ und nicht `wallet.sealStamp` „Stadt
  /// komplett“ der Quelle: das Siegel kommt ab 80 Prozent, und „komplett“
  /// stünde neben noch fehlenden Geschichten (E-162, J54).
  Widget _sealStamp(AppStrings strings) {
    final String label = strings.text('medal.seal');
    return Positioned(
      left: 30,
      bottom: 44,
      child: IgnorePointer(
        child: Semantics(
          label: label,
          image: true,
          excludeSemantics: true,
          child: Transform.rotate(
            key: sealKey,
            angle: -10 * math.pi / 180,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x8C000000),
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                border: Border.all(color: const Color(0xFFF5C518), width: 3),
              ),
              child: Text(
                '\u{1F3C5} ${label.toUpperCase()}',
                style: FactTypography.heading.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  letterSpacing: 1.2,
                  color: const Color(0xFFFFE066),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Der Buchrücken am linken Rand (`:503-508`).
  Widget _spine(Color dark, Color mid) => Positioned(
    left: 0,
    top: 0,
    bottom: 0,
    width: spineWidth,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          // `colorDk 0%, colorDk 40%, color 100%`: die erste Zweifünftel
          // bleiben flach dunkel, danach hellt es auf.
          stops: const <double>[0, 0.4, 1],
          colors: <Color>[dark, dark, mid],
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x80000000),
            offset: Offset(3, 0),
            blurRadius: 12,
          ),
        ],
      ),
      child: const SizedBox.expand(),
    ),
  );

  /// Das Goldband am Kopf (`:509-513`).
  Widget _topBand(Color dark) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: topBandHeight,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: const <double>[0, 0.2, 0.5, 0.8, 1],
          colors: <Color>[
            dark,
            const Color(0xFFF5C518),
            const Color(0xFFFFE066),
            const Color(0xFFF5C518),
            dark,
          ],
        ),
      ),
      child: const SizedBox.expand(),
    ),
  );

  /// Die Goldlinie am Fuß (`:602-607`).
  ///
  /// Beginnt bei `left: 14`, also **hinter** dem Buchrücken: die Linie
  /// gehört zur Seite und nicht zum Rücken.
  Widget _bottomRule(Color dark) => Positioned(
    bottom: 0,
    left: spineWidth,
    right: 0,
    height: bottomRuleHeight,
    child: Opacity(
      opacity: bottomRuleOpacity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: const <double>[0, 0.3, 1],
            colors: <Color>[dark, const Color(0xFFF5C518), dark],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );

  /// Der Weg zurück ins Regal (`:512-518`).
  ///
  /// Er blättert mit, wie in der Quelle: dort liegt er im Kasten, der rollt.
  /// Stünde er fest, läge er bei großer Schrift auf dem Text (E-346).
  ///
  /// In [smallTextColor] statt Weiß mit 60 Prozent der Quelle (E-188): im
  /// Einband Leinen (P44d) liegt der Link auf hellem Grund und erreichte
  /// 3,6 zu 1, gemessen mit `expectMeetsGuidelines`.
  Widget _back(AppStrings strings) => Positioned(
    top: 14,
    left: 22,
    child: GestureDetector(
      key: backKey,
      onTap: onBack,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Text(
          '‹ ${strings.text('wallet.libraryKicker')}',
          style: FactTypography.heading.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 12,
            letterSpacing: 0.5,
            color: smallTextColor,
          ),
        ),
      ),
    ),
  );

  Widget _textBlock(AppStrings strings, Color light) => Padding(
    padding: textPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _brandBadge(strings),
        const SizedBox(height: 8),
        _bandLine(strings),
        const SizedBox(height: 3),
        Text(
          volume.nameIn(strings.language.code),
          style: TextStyle(
            fontFamily: FactFont.display,
            fontWeight: FontWeight.w900,
            fontSize: 38,
            height: 0.9,
            letterSpacing: -0.5,
            color: const Color(0xFFFFFFFF),
            shadows: const <Shadow>[
              Shadow(
                color: Color(0x80000000),
                offset: Offset(0, 3),
                blurRadius: 16,
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${strings.text('wallet.coverSubtitle')} · '
                  '${year ?? DateTime.now().year}'
              .toUpperCase(),
          style: FactTypography.mono.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: smallTextSize,
            letterSpacing: 1.5,
            color: smallTextColor,
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Container(
            width: 28,
            height: 1.5,
            color: light.withAlpha(0xCC),
          ),
        ),
        _stats(strings),
        const SizedBox(height: 14),
        // Ein noch leerer Band zeigt den Weg zur Karte statt der Kapitel,
        // damit er keine Sackgasse ist (`:543-545`). Mit Gesammeltem gehört
        // die Lücke ins Inhaltsverzeichnis.
        if (_gapRow(strings) case final Widget gap)
          gap
        else
          _chaptersButton(strings),
        if (onReplayIntro case final VoidCallback replay) ...<Widget>[
          const SizedBox(height: 8),
          _introButton(strings, replay),
        ],
        ?readSlot,
      ],
    ),
  );

  Widget? _gapRow(AppStrings strings) {
    final VoidCallback? find = onFindOnMap;
    final int missing = volume.total - volume.collected;
    if (find == null || volume.collected > 0 || missing <= 0) {
      return null;
    }
    return LibraryGapRow(
      missing: missing,
      cityName: volume.nameIn(strings.language.code),
      onFindOnMap: find,
      onDark: true,
    );
  }

  /// „Willkommens-Intro ansehen“ (`:566-582`).
  ///
  /// Rand durchgezogen statt gestrichelt (Flutter kennt keinen gestrichelten
  /// Rand). Schrift in [smallTextColor] statt Weiß mit 85 Prozent: dieselbe
  /// Farbe wie die kleinen Zeilen, über alle Städte gemessen (J36).
  Widget _introButton(AppStrings strings, VoidCallback replay) =>
      OutlinedButton(
        key: introKey,
        onPressed: replay,
        style: OutlinedButton.styleFrom(
          foregroundColor: smallTextColor,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: Color(0x66FFFFFF)),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        child: Text(
          '✨ ${strings.text('wallet.replayIntro')}',
          style: FactTypography.heading.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            letterSpacing: 0.2,
            color: smallTextColor,
          ),
        ),
      );

  /// Das rote Abzeichen (`:521-531`).
  ///
  /// Der Text `FACT Reiseführer` steht in der Quelle hartcodiert im JSX, ohne
  /// `t()`. Siehe `wallet.coverBrand`.
  Widget _brandBadge(AppStrings strings) => Container(
    padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
    decoration: BoxDecoration(
      color: const Color(0xE0E8380D),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: Color(0xCCFFFFFF),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          strings.text('wallet.coverBrand').toUpperCase(),
          style: FactTypography.heading.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 7.5,
            letterSpacing: 0.5,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ],
    ),
  );

  /// „Band 3 · Bayern · Oberpfalz" (`:532-537`).
  ///
  /// **Ohne Bandnummer bleibt die Zeile beim Gebiet**, und ohne beides ist sie
  /// leer. Die Quelle setzt hier `wltSimpleFormat(t('wallet.bandLabel'), { n:
  /// city.bandNo })`, und `bandNo` ist bei einer Stadt ohne Palette `0`: dort
  /// steht dann „Band 0 · " mit leerem Gebiet. Eine Bandnummer null gibt es
  /// nicht, siehe `LibraryVolume.bandNumber`.
  Widget _bandLine(AppStrings strings) {
    final int? number = volume.bandNumber;
    final String region = volume.regionIn(strings.language.code);
    final String label = number == null
        ? region
        : <String>[
            strings.text(
              'wallet.bandLabel',
              params: <String, String>{'n': '$number'},
            ),
            if (region.isNotEmpty) region,
          ].join(' · ');

    return Text(
      label.toUpperCase(),
      style: FactTypography.mono.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: smallTextSize,
        letterSpacing: 2.5,
        color: smallTextColor,
      ),
    );
  }

  /// Zwei der drei Kennzahlen (`:546-559`), siehe den Kopf dieser Datei. Bei
  /// großer Systemschrift brechen sie um.
  Widget _stats(AppStrings strings) => Wrap(
    spacing: 28,
    runSpacing: 8,
    children: <Widget>[
      _stat(
        'stories',
        '${volume.collected}',
        strings.plural('wallet.storiesWord', volume.collected),
      ),
      _stat(
        'chapters',
        '$startedChapters',
        strings.plural('wallet.chaptersWord', startedChapters),
      ),
    ],
  );

  Widget _stat(String name, String value, String label) => Column(
    key: statKey(name),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        value,
        style: FactTypography.heading.copyWith(
          fontWeight: FontWeight.w900,
          fontSize: 22,
          height: 1,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label.toUpperCase(),
        style: FactTypography.mono.copyWith(
          fontWeight: FontWeight.w500,
          fontSize: smallTextSize,
          letterSpacing: 0.5,
          color: smallTextColor,
        ),
      ),
    ],
  );

  /// „Alle Kapitel ↓" (`:574-581`).
  Widget _chaptersButton(AppStrings strings) => GestureDetector(
    key: chaptersKey,
    onTap: onOpenChapters,
    child: Container(
      // Mindestens 48 hoch (P63, E-166): mit 11er Schrift und 10 Pixeln Rand
      // maß der Knopf 47, unter der Tippfläche aus J46.
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x0FFFFFFF),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            strings.text('wallet.coverAllChapters'),
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 11,
              color: const Color(0xCCFFFFFF),
            ),
          ),
          Text(
            '↓',
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: const Color(0x80FFFFFF),
            ),
          ),
        ],
      ),
    ),
  );

  /// Wie in `library_book_spine.dart`: die Palette hält Hexzeichenketten, weil sie
  /// eine Abschrift der Quelle ist.
  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}
