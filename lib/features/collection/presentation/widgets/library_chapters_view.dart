/// Das Inhaltsverzeichnis eines Bands,
/// `02_Frontend/app/screen-wallet.jsx:617-780` (`WltChaptersView`).
///
/// Der dritte Bildschirm des Reiseführers: Kopfkarte in den Farben der Stadt,
/// eine Pille „Inhaltsverzeichnis" und sechs Kapitelkarten mit römischen
/// Zahlen.
///
/// ## Ein Kapitel ohne gesammelten Fakt ist verschlossen, aber sichtbar
///
/// Das Kapitel steht mit seinem Namen da, gestrichelt umrandet, und sagt,
/// wie viele Geschichten darin warten. Tippen lässt es sich nicht. Bis P123 war
/// es auf 45 Prozent abgeblendet und hieß „noch nicht entdeckt“.
///
/// **Ein Kapitel, für das die Stadt gar keine Fakten hat, fehlt dagegen ganz**
/// (`.filter(ch => ch.allCatFacts.length > 0)`, `:639`). Der Unterschied ist
/// wichtig: „gibt es hier nicht" und „hast du noch nicht" sehen sonst gleich
/// aus.
///
/// ## Die römische Zahl zählt die sichtbaren Kapitel
///
/// Die Quelle zählt vor dem Filter (`:629`, `:724`), das Verzeichnis sprang
/// dort und bis P121 auch hier von IV auf VI, als fehlte eine Seite (E-516).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/row_arrow.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_chapter_look.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Inhaltsverzeichnis eines Bands.
class LibraryChaptersView extends ConsumerWidget {
  /// Erzeugt die Kapitelliste für [volume].
  const LibraryChaptersView({
    required this.volume,
    required this.chapters,
    this.onBack,
    this.onOpenChapter,
    this.onFindOnMap,
    super.key,
  });

  /// Die Kennung der Kopfkarte, für Tests.
  static const Key headerKey = Key('library-chapters-header');

  /// Die Kennung des Zurück-Wegs, für Tests.
  static const Key backKey = Key('library-chapters-back');

  /// Die Kennung des Fortschrittsbalkens, für Tests.
  static const Key progressKey = Key('library-chapters-progress');

  /// Die Kennung einer Kapitelkarte, für Tests.
  static Key chapterKey(String categoryKey) =>
      Key('library-chapter-$categoryKey');

  /// Der Band, dessen Kapitel das sind.
  final LibraryVolume volume;

  /// Alle sechs Kapitel, in der Reihenfolge der Quelle.
  ///
  /// Immer alle sechs, auch die leeren: welche die Liste zeigt, entscheidet
  /// sie selbst, und die römische Zahl braucht die Position in der ganzen
  /// Folge.
  final List<LibraryChapter> chapters;

  /// Zurück auf den Deckel.
  final VoidCallback? onBack;

  /// Ein Kapitel öffnen (`onOpenFact(firstFact.id, …)`, `:727`).
  ///
  /// Bekommt den Kapitelschlüssel und nicht den Fakt: welcher Fakt der erste
  /// ist, hängt an der Sortierung der gesammelten Fakten, und die gehört zum
  /// Lesemodus. `null` heißt „der Lesemodus fehlt noch".
  final void Function(String categoryKey)? onOpenChapter;

  /// Der Weg zur Karte aus der Lücken-Zeile (P63, `:691-695`). Ohne ihn
  /// steht die Zeile nicht da, wie `if (!onNav) return null` der Quelle.
  final VoidCallback? onFindOnMap;

  /// Der Außenabstand der Kopfkarte, `4px 18px 14px` (`:642`).
  static const EdgeInsets headerPadding = EdgeInsets.fromLTRB(18, 4, 18, 14);

  /// Die Ecken der Kopfkarte (`:645`).
  static const double headerRadius = 22;

  /// Der Innenabstand der Kopfkarte, `12px 20px 14px`. Zwei Pixel oben gehören
  /// zur Tippfläche des Zurück-Wegs ([libraryTapMargin]).
  static const EdgeInsets headerInnerPadding = EdgeInsets.fromLTRB(
    20,
    10,
    20,
    14,
  );

  /// Die Höhe des Fortschrittsbalkens.
  static const double progressHeight = 5;

  /// Der Außenabstand der Kapitelliste, `0 18px 24px` (`:720`).
  static const EdgeInsets listPadding = EdgeInsets.fromLTRB(18, 0, 18, 24);

  /// Die Ecken einer Kapitelkarte.
  static const double cardRadius = 16;

  /// Der Abstand zwischen zwei Kapitelkarten (`:720`).
  static const double cardGap = 10;

  /// Die Seitenlänge des Zahlen-Abzeichens (`:742`).
  static const double badgeSize = 44;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Color cityColor = _color(volume.palette.color);
    final Color cityDark = _color(volume.palette.colorDk);
    final List<int> startPages = libraryChapterStartPages(chapters);

    return ColoredBox(
      color: colors.bg,
      child: SingleChildScrollView(
        // Die Liste läuft unter den Reitern durch und endet über ihnen.
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(strings, cityColor, cityDark),
            if (_gapRow(strings) case final Widget gap)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                child: gap,
              ),
            _tocPill(context, strings, cityColor, cityDark),
            Padding(
              padding: listPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < chapters.length; i++)
                    if (chapters[i].total > 0)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: i < chapters.length - 1 ? cardGap : 0,
                        ),
                        child: _chapterCard(
                          strings,
                          colors,
                          chapters[i],
                          number: chapters
                              .take(i + 1)
                              .where((LibraryChapter c) => c.total > 0)
                              .length,
                          startPage: startPages[i],
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Die Sammlergeist-Lücke (`:691-695`), solange in der Stadt etwas fehlt.
  Widget? _gapRow(AppStrings strings) {
    final VoidCallback? find = onFindOnMap;
    final int missing = volume.total - volume.collected;
    if (find == null || missing <= 0) {
      return null;
    }
    return LibraryGapRow(
      missing: missing,
      cityName: volume.nameIn(strings.language.code),
      onFindOnMap: find,
    );
  }

  /// Die Kopfkarte im Verlauf der Stadt (`:641-706`).
  Widget _header(AppStrings strings, Color cityColor, Color cityDark) {
    final int collected = chapters.fold(
      0,
      (int sum, LibraryChapter c) => sum + c.collected,
    );
    final int total = chapters.fold(
      0,
      (int sum, LibraryChapter c) => sum + c.total,
    );
    final int started = chapters
        .where((LibraryChapter c) => c.isStarted)
        .length;
    // `Math.round(collected / total * 100)` (`:625`).
    final int percent = total > 0 ? (collected / total * 100).round() : 0;

    return Padding(
      padding: headerPadding,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(headerRadius)),
          boxShadow: <BoxShadow>[
            // `0 10px 26px ${city.colorDk}55` (`:646`): der Schatten trägt die
            // Farbe der Stadt und nicht Schwarz.
            BoxShadow(
              color: cityDark.withAlpha(0x55),
              offset: const Offset(0, 10),
              blurRadius: 26,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(headerRadius)),
          child: Container(
            key: headerKey,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[cityColor, cityDark],
              ),
            ),
            child: Stack(
              children: <Widget>[
                const Positioned(
                  right: -30,
                  top: -38,
                  child: _DecoCircle(size: 130, color: Color(0x12FFFFFF)),
                ),
                const Positioned(
                  right: 28,
                  bottom: -18,
                  child: _DecoCircle(size: 56, color: Color(0x0DFFFFFF)),
                ),
                Padding(
                  padding: headerInnerPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _backPill(strings),
                      const SizedBox(height: 6),
                      LibraryWholeWordText(
                        volume.nameIn(strings.language.code),
                        style: const TextStyle(
                          fontFamily: FactFont.display,
                          fontWeight: FontWeight.w900,
                          fontSize: 26,
                          height: 1,
                          letterSpacing: -0.5,
                          color: Color(0xFFFFFFFF),
                          shadows: <Shadow>[
                            Shadow(
                              color: Color(0x2E000000),
                              offset: Offset(0, 2),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _HeaderChip(
                            value: '$collected',
                            label: strings.plural(
                              'wallet.storiesWord',
                              collected,
                            ),
                          ),
                          _HeaderChip(
                            value: '$started',
                            label: strings.plural(
                              'wallet.chaptersWord',
                              started,
                            ),
                          ),
                          // „N in der Stadt“ (`:679`, P63): alle Geschichten
                          // der Stadt, `cityFacts.length`. Vorher
                          // `~{total} gesamt` aus einem älteren Stand, mit
                          // einer Tilde vor einer genauen Zahl.
                          _HeaderChip(
                            label: strings.text(
                              'wallet.totalInCity',
                              params: <String, String>{'n': '${volume.total}'},
                            ),
                          ),
                        ],
                      ),
                      // `{pct > 0 && …}` (`:700`): ohne einen gesammelten
                      // Fakt gibt es keinen Balken, nicht einen leeren.
                      if (percent > 0) ...<Widget>[
                        const SizedBox(height: 12),
                        _progressBar(percent),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _progressBar(int percent) => ClipRRect(
    borderRadius: BorderRadius.circular(progressHeight / 2),
    child: SizedBox(
      key: progressKey,
      height: progressHeight,
      child: Stack(
        children: <Widget>[
          const ColoredBox(color: Color(0x29FFFFFF), child: SizedBox.expand()),
          FractionallySizedBox(
            widthFactor: percent / 100,
            child: const ColoredBox(
              color: Color(0xFFFFE066),
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  );

  /// Der Zurück-Weg als Pille in der Kopfkarte. Er nennt die Stadt, weil er
  /// auf ihren Deckel führt.
  Widget _backPill(AppStrings strings) => Semantics(
    button: true,
    container: true,
    label: strings.text('common.back'),
    excludeSemantics: true,
    onTap: onBack,
    child: TapArea(
      key: backKey,
      behavior: HitTestBehavior.opaque,
      onTap: onBack,
      child: Container(
        margin: libraryTapMargin,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: BoxDecoration(
          color: libraryChipColor,
          border: Border.all(color: libraryChipBorderColor),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: LibraryWholeWordText(
                '‹ ${volume.nameIn(strings.language.code)}',
                style: FactTypography.heading.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 0.3,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Die mittige Pille „Inhaltsverzeichnis“.
  ///
  /// `${city.color}15` und `${city.color}40` sind Hex-Alphawerte, also 0x15
  /// und 0x40 unverändert. Im dunklen Theme steht die Schrift in der Farbe des
  /// Textes: das Dunkel der Stadt maß dort 1,0 bis 2,4 zu 1.
  Widget _tocPill(
    BuildContext context,
    AppStrings strings,
    Color cityColor,
    Color cityDark,
  ) {
    final FactColors colors = context.factColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fill = cityColor.withAlpha(0x15);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: cityColor.withAlpha(0x40)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: SymbolText(
            strings.text('wallet.chaptersToc').toUpperCase(),
            symbol: AppSymbols.book,
            textAlign: TextAlign.center,
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 1.2,
              color: dark
                  ? colors.ink
                  : readableInkOn(
                      cityDark,
                      grounds: <Color>[Color.alphaBlend(fill, colors.bg)],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Eine Kapitelkarte (`:721-777`).
  Widget _chapterCard(
    AppStrings strings,
    FactColors colors,
    LibraryChapter chapter, {
    required int number,
    required int startPage,
  }) {
    final bool locked = chapter.collected == 0;
    final LibraryChapterLook look = libraryChapterLookOf(chapter.categoryKey);
    final Color accent = locked ? colors.ink3Text : look.color;
    final void Function(String)? open = onOpenChapter;

    final Widget card = Container(
      key: locked ? null : chapterKey(chapter.categoryKey),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        // Eine verschlossene Karte hat **keinen** Grund, nur den Rahmen
        // (`background: locked ? 'transparent' : tok.s1`, `:734`).
        color: locked ? null : colors.surface,
        border: Border.all(
          color: locked ? const Color(0x00000000) : colors.border,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: badgeSize,
            height: badgeSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: locked ? colors.surface2 : accent.withAlpha(0x1A),
              border: Border.all(
                color: locked ? colors.border2 : accent.withAlpha(0x55),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: WholeWordText(
              libraryRomanNumeral(number),
              style: FactTypography.heading.copyWith(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                height: 1,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LibraryWholeWordText(
                  strings.text(FactCategory.ofId(chapter.categoryKey).nameKey),
                  style: TextStyle(
                    fontFamily: FactFont.display,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    height: 1.15,
                    letterSpacing: -0.2,
                    color: locked ? colors.ink2 : colors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                LibraryWholeWordText(
                  locked
                      ? strings.plural('wallet.chapterLockedN', chapter.total)
                      : '${strings.plural('wallet.storiesN', chapter.collected)}'
                            ' · '
                            '${strings.text('wallet.pageShort', params: <String, String>{'n': '$startPage'})}',
                  style: FactTypography.bodyText.copyWith(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    letterSpacing: 0.2,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
          if (!locked)
            RowArrow(
              style: FactTypography.heading.copyWith(
                fontWeight: FontWeight.w900,
                fontSize: 22,
                color: accent,
              ),
            ),
        ],
      ),
    );

    if (locked) {
      // Kein Erkenner, also auch kein Tipp, der ins Leere geht.
      return CustomPaint(
        key: chapterKey(chapter.categoryKey),
        painter: DashedBorderPainter(
          color: colors.border2,
          borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
        ),
        child: card,
      );
    }
    return Semantics(
      container: true,
      button: true,
      child: TapArea(
        onTap: open == null ? null : () => open(chapter.categoryKey),
        child: card,
      ),
    );
  }

  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}

/// Einer der beiden Deko-Kreise der Kopfkarte (`:652-661`).
class _DecoCircle extends StatelessWidget {
  const _DecoCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

/// Ein Chip in der Kopfkarte (`:679-781`).
///
/// [value] ist die Zahl davor und fehlt beim dritten Chip, der die
/// Gesamtzahl im Text trägt.
class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.label, this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final String? number = value;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: libraryChipColor,
        border: Border.all(color: libraryChipBorderColor),
        borderRadius: BorderRadius.circular(999),
      ),
      // Zahl und Wort in einem Weiß, wie in der Kopfkarte im Regal (J47): das
      // Gold der Quelle misst auf dem Münchner Verlauf 3,7 bis 4,2 : 1.
      child: LibraryWholeWordText(
        number == null ? label : '$number $label',
        style: FactTypography.heading.copyWith(
          fontWeight: FontWeight.w900,
          fontSize: 12,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    );
  }
}
