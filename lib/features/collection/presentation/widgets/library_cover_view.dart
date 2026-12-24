/// Das Stadt-Cover des Reisebuchs,
/// `02_Frontend/app/screen-wallet.jsx:440-612` (`WltCoverView`), Stand Oktober.
///
/// Der zweite der vier Zustände: ein Buchdeckel mit Illustration, Titelblock,
/// zwei Kennzahlen und dem Knopf „Buch aufschlagen“.
///
/// ## Nur der Knopf führt in die Kapitel
///
/// Bis P123 war der ganze Deckel tippbar, mit der Pille „Tippen zum
/// Aufschlagen“ als Hinweis. Die Quelle hat beides seit Oktober nicht mehr.
///
/// ## Der Deckel läuft bis an alle Ränder
///
/// Oben unter die Statusleiste, unten hinter die Reiter. Der Zurück-Weg hält
/// selbst Abstand (`max(10px, safe-area + 6px)`), der Inhalt endet über den
/// Reitern.
///
/// ## Was anders bleibt
///
/// * Die Kachel **„seit“** zeigt ein Datum aus dem Leseverlauf und fehlt, bis
///   es das gibt (J114, E-335).
/// * Der Stempel sagt „Stadtsiegel“ und nicht „Stadt komplett“ (J54).
/// * Kleine Schrift ist etwas heller als in der Quelle ([smallTextColor], J36).
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_illustrations.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_sticker_badge.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Buchdeckel einer Stadt.
class LibraryCoverView extends ConsumerWidget {
  /// Erzeugt das Cover für [volume].
  const LibraryCoverView({
    required this.volume,
    required this.startedChapters,
    this.onBack,
    this.onOpenChapters,
    this.sealed = false,
    this.onFindOnMap,
    this.onReplayIntro,
    this.readSlot,
    this.continueTitle,
    this.onContinue,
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

  /// Der Titel der zuletzt gelesenen Geschichte, wenn sie in diesem Band
  /// steht (P123, E-80). Ohne ihn fehlt „Weiterlesen“.
  final String? continueTitle;

  /// Schlägt die gemerkte Stelle auf.
  final VoidCallback? onContinue;

  /// Die Kennung von „Weiterlesen“, für Tests.
  static const Key continueKey = Key('library-cover-continue');

  /// Die Kennung des Intro-Knopfes, für Tests.
  static const Key introKey = Key('library-cover-intro');

  /// Die Kennung des Deckels, für Tests.
  static const Key coverKey = Key('library-cover');

  /// Die Kennung des Zurück-Wegs, für Tests.
  static const Key backKey = Key('library-cover-back');

  /// Die Kennung des Knopfes „Buch aufschlagen“, für Tests.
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

  /// Zurück ins Regal.
  final VoidCallback? onBack;

  /// In die Kapitelliste (`onShowChapters`).
  final VoidCallback? onOpenChapters;

  /// Ob die Stadt das Stadtsiegel hat (P62). Dann steht der Stempel auf der
  /// Illustration (`screen-wallet.jsx:479-487`). Die Angabe kommt vom Server
  /// über die Route; das Reisebuch kennt keine Medaillen.
  final bool sealed;

  /// Die Kennung des Stempels, für Tests.
  static const Key sealKey = Key('library-cover-seal');

  /// Die Kennung der Sticker-Reihe (P44d), für Tests.
  static const Key stickersKey = Key('library-cover-stickers');

  /// Wie viel Höhe die Illustration bekommt (`height: '44%'`).
  static const double illustrationHeightFactor = 0.44;

  /// Wie hoch sie mindestens ist (`minHeight: 260`).
  static const double illustrationMinHeight = 260;

  /// Wie hoch der Zurück-Weg mindestens zu treffen ist (`minHeight: 44`).
  static const double backMinHeight = 44;

  /// Die Breite des Buchrückens am linken Rand (`width: 14`, `:504`).
  static const double spineWidth = 14;

  /// Die Höhe des Goldbands am Kopf (`height: 6`, `:510`).
  static const double topBandHeight = 6;

  /// Die Höhe der Goldlinie am Fuß (`height: 3`, `:604`).
  static const double bottomRuleHeight = 3;

  /// Die Deckkraft der Goldlinie am Fuß (`opacity: 0.6`, `:606`).
  static const double bottomRuleOpacity = 0.6;

  /// Wie weit der Textblock in die Illustration hineinragt
  /// (`marginTop: '-24px'`).
  static const double textOverlap = 24;

  /// Die Schrift der kleinen Zeilen: Bandnummer, „Meine Reise“ und die Wörter
  /// unter den Zahlen.
  ///
  /// **Abweichung von der Quelle** (J36, E-128). Die nimmt `colorLt` mit 40 bis
  /// 60 Prozent Deckkraft, bei Göttingen also Lila auf dunklem Lila. Gemessen über
  /// alle Städte 1,4 bis 2,9 zu 1, jetzt mindestens 5,0.
  static const Color smallTextColor = Color(0xD9FFFFFF);

  /// Die Größe dieser Zeilen.
  static const double smallTextSize = 11;

  /// Der Innenabstand des Textblocks, `0 18px 128px 30px`. Unten zählt der
  /// größere Wert aus 128 und den Reitern.
  static const EdgeInsets textPadding = EdgeInsets.fromLTRB(30, 0, 18, 128);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Color dark = _color(volume.palette.colorDk);
    final Color mid = _color(volume.palette.color);
    final Color light = _color(volume.palette.colorLt);
    final List<LibrarySticker> stickers =
        ref.watch(libraryStickersProvider)[volume.cityKey] ??
        const <LibrarySticker>[];

    // Die Statusleiste liegt auf dem Deckel, der immer dunkel ist.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        key: coverKey,
        color: dark,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final EdgeInsets safe = MediaQuery.paddingOf(context);
            final double backTop = math.max(10, safe.top + 6);
            // Wächst der Zurück-Weg mit der Schrift, wächst das Bild mit, sonst
            // lägen Sticker und Stempel auf ihm.
            final double extra = math.max(
              0,
              _backHeight(context, strings) - backMinHeight,
            );
            final double height =
                math.max(
                  box.maxHeight * illustrationHeightFactor,
                  illustrationMinHeight,
                ) +
                extra;
            return Stack(
              children: <Widget>[
                SingleChildScrollView(
                  child: Stack(
                    children: <Widget>[
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: height,
                        child: _illustration(
                          strings,
                          dark,
                          mid,
                          light,
                          stickers,
                          // Rechts neben dem Zurück-Weg, bei großer Schrift
                          // darunter.
                          stickerTop: extra > 8
                              ? backTop + backMinHeight + extra + 8
                              : math.max(62, safe.top + 6),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: box.maxWidth,
                          minHeight: box.maxHeight,
                        ),
                        child: Padding(
                          padding: textPadding.copyWith(
                            top: height - textOverlap,
                            bottom: math.max(
                              textPadding.bottom,
                              safe.bottom + 28,
                            ),
                          ),
                          child: _textBlock(strings, dark, light),
                        ),
                      ),
                      Positioned(
                        top: backTop - libraryTapMargin.top,
                        left: 20,
                        right: 18,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _back(strings),
                        ),
                      ),
                    ],
                  ),
                ),
                _spine(dark, mid),
                _topBand(dark),
                _bottomRule(dark),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Die obere Fläche: Silhouette, Verlauf darüber, Sticker und Stempel.
  Widget _illustration(
    AppStrings strings,
    Color dark,
    Color mid,
    Color light,
    List<LibrarySticker> stickers, {
    required double stickerTop,
  }) => ClipRect(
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
            top: stickerTop,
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
      ],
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
      right: 24,
      bottom: 44,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            label: label,
            image: true,
            excludeSemantics: true,
            child: Transform.rotate(
              key: sealKey,
              angle: -10 * math.pi / 180,
              // Ein Stempel, kein Lesetext: bei großer Schrift füllte er sonst
              // das Bild.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x59000000),
                      borderRadius: const BorderRadius.all(Radius.circular(8)),
                      border: Border.all(
                        color: const Color(0xFFF5C518),
                        width: 3,
                      ),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          symbolSpan(
                            AppSymbols.medal,
                            fontSize: 15,
                            colors: SymbolColors.ink(const Color(0xFFFFE066)),
                          ),
                          TextSpan(text: ' ${label.toUpperCase()}'),
                        ],
                      ),
                      maxLines: 1,
                      style: FactTypography.heading.copyWith(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        letterSpacing: 1.2,
                        color: const Color(0xFFFFE066),
                        shadows: const <Shadow>[
                          Shadow(
                            color: Color(0x80000000),
                            offset: Offset(0, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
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

  static const EdgeInsets _backPadding = EdgeInsets.fromLTRB(10, 8, 14, 8);

  static final TextStyle _backStyle = FactTypography.heading.copyWith(
    fontWeight: FontWeight.w800,
    fontSize: 14,
    letterSpacing: 0.3,
    color: const Color(0xFFFFFFFF),
  );

  /// Wie hoch der Zurück-Weg bei der Schriftgröße des Geräts wird.
  double _backHeight(BuildContext context, AppStrings strings) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: _backLabel(strings), style: _backStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double height = painter.height + _backPadding.vertical + 2;
    painter.dispose();
    return math.max(height, backMinHeight);
  }

  String _backLabel(AppStrings strings) =>
      '‹ ${strings.text('wallet.libraryKicker')}';

  /// Der Weg zurück ins Regal.
  ///
  /// Er blättert mit, wie in der Quelle: dort liegt er im Kasten, der rollt.
  /// Stünde er fest, läge er bei großer Schrift auf dem Text (E-346).
  Widget _back(AppStrings strings) => Semantics(
    button: true,
    container: true,
    label: strings.text('wallet.backToLibrary'),
    excludeSemantics: true,
    onTap: onBack,
    child: TapArea(
      key: backKey,
      behavior: HitTestBehavior.opaque,
      onTap: onBack,
      child: Container(
        margin: libraryTapMargin,
        constraints: const BoxConstraints(minHeight: backMinHeight),
        padding: _backPadding,
        decoration: BoxDecoration(
          color: const Color(0x52000000),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x40FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_backLabel(strings), style: _backStyle),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _textBlock(AppStrings strings, Color dark, Color light) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _bandLine(strings),
      const SizedBox(height: 4),
      LibraryWholeWordText(
        volume.nameIn(strings.language.code),
        style: const TextStyle(
          fontFamily: FactFont.display,
          fontWeight: FontWeight.w900,
          fontSize: 38,
          height: 0.95,
          letterSpacing: -0.5,
          color: Color(0xFFFFFFFF),
          shadows: <Shadow>[
            Shadow(
              color: Color(0x80000000),
              offset: Offset(0, 3),
              blurRadius: 16,
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Text(
        strings.text('wallet.coverSubtitle').toUpperCase(),
        style: _smallLine(letterSpacing: 1),
      ),
      const SizedBox(height: 11),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(width: 28, height: 1.5, color: light.withAlpha(0xCC)),
      ),
      const SizedBox(height: 9),
      _stats(strings),
      const SizedBox(height: 14),
      // Ein noch leerer Band zeigt den Weg zur Karte statt der Kapitel, damit
      // er keine Sackgasse ist. Mit Gesammeltem gehört die Lücke ins
      // Inhaltsverzeichnis.
      _gapRow(strings) ?? _openButton(strings, dark),
      if (continueTitle case final String title) ...<Widget>[
        const SizedBox(height: 8),
        _continueRow(strings, title),
      ],
      if (onReplayIntro case final VoidCallback replay) ...<Widget>[
        const SizedBox(height: 8),
        _introButton(strings, replay),
      ],
      ?readSlot,
    ],
  );

  static TextStyle _smallLine({
    required double letterSpacing,
    FontWeight weight = FontWeight.w600,
  }) => FactTypography.mono.copyWith(
    fontWeight: weight,
    fontSize: smallTextSize,
    letterSpacing: letterSpacing,
    color: smallTextColor,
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

  /// „Buch aufschlagen“, der eine große Knopf.
  Widget _openButton(AppStrings strings, Color dark) {
    const Color paper = Color(0xFFFFF8EE);
    final String label = strings.text('wallet.openBook');
    return Semantics(
      button: true,
      container: true,
      label: label,
      excludeSemantics: true,
      onTap: onOpenChapters,
      child: TapArea(
        key: chaptersKey,
        behavior: HitTestBehavior.opaque,
        onTap: onOpenChapters,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.all(Radius.circular(14)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: Color(0x40000000), offset: Offset(0, 3)),
            ],
          ),
          child: SymbolText(
            label,
            symbol: AppSymbols.book,
            textAlign: TextAlign.center,
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: readableInkOn(dark, grounds: const <Color>[paper]),
            ),
          ),
        ),
      ),
    );
  }

  /// „Weiterlesen“ mit dem Titel der letzten Geschichte (E-80).
  Widget _continueRow(AppStrings strings, String title) {
    final String kicker = strings.text('wallet.continue');
    return Semantics(
      button: true,
      container: true,
      label: '$kicker: $title',
      excludeSemantics: true,
      onTap: onContinue,
      child: TapArea(
        key: continueKey,
        behavior: HitTestBehavior.opaque,
        onTap: onContinue,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0x1AFFFFFF),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LibraryWholeWordText(
                      kicker.toUpperCase(),
                      style: _smallLine(letterSpacing: 1),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FactTypography.heading.copyWith(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '›',
                style: FactTypography.heading.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: const Color(0xB3FFFFFF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// „Willkommens-Intro ansehen“, mit gestricheltem Rand.
  Widget _introButton(AppStrings strings, VoidCallback replay) => CustomPaint(
    painter: const DashedBorderPainter(
      color: Color(0x66FFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(12)),
    ),
    child: TextButton(
      key: introKey,
      onPressed: replay,
      style: TextButton.styleFrom(
        foregroundColor: smallTextColor,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      child: SymbolText(
        strings.text('wallet.replayIntro'),
        symbol: BookSymbols.sparkle,
        textAlign: TextAlign.center,
        style: FactTypography.heading.copyWith(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          letterSpacing: 0.2,
          color: smallTextColor,
        ),
      ),
    ),
  );

  /// „Band 3 · Bayern · Oberpfalz“.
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

    return Text(label.toUpperCase(), style: _smallLine(letterSpacing: 1.5));
  }

  /// Zwei der drei Kennzahlen, siehe den Kopf dieser Datei. Bei
  /// großer Systemschrift brechen sie um.
  Widget _stats(AppStrings strings) => Wrap(
    spacing: 18,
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
          fontSize: 18,
          height: 1,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      const SizedBox(height: 3),
      Text(
        label.toUpperCase(),
        style: _smallLine(letterSpacing: 0.5, weight: FontWeight.w500),
      ),
    ],
  );

  /// Wie in `library_book_spine.dart`: die Palette hält Hexzeichenketten, weil sie
  /// eine Abschrift der Quelle ist.
  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}
