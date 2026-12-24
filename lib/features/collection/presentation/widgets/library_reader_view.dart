/// Die Buchseite, `02_Frontend/app/screen-wallet.jsx:1413-1824`
/// (`WltBookPageView`). Der vierte und letzte Zustand des Reiseführers.
///
/// ## Drei Wege zu blättern, und alle drei sind derselbe Aufruf
///
/// Die Quelle nimmt Wischen (`:1532-1540`), Tippen auf das linke oder rechte
/// Seitendrittel (`:1543-1549`) und die Knöpfe in der Fußleiste. Alle drei
/// rufen `onOpenFact(nachbar.id, ctx)` und ändern nichts am Zustand: eine
/// Buchseite kennt ihre Nachbarn, und Blättern heißt, den Nachbarn zu öffnen.
///
/// Die Tastaturbedienung (`:1438-1447`, Pfeiltasten und `Escape`) fehlt hier
/// und ist die einzige der vier, die nichts hinzufügt: die Quelle läuft im
/// Browser, diese App auf einem Telefon.
///
/// ## Was fehlt, und aus welchem Grund jeweils
///
/// **Die Frage-Leiste an Claude** (`:1685-1755`). Sie schickt den Fakt und
/// eine Frage an die Anthropic-Schnittstelle, führt ein Kontingent von zehn
/// Fragen und braucht einen Schlüssel. Laufende Kosten, ein Geheimnis und
/// ausgehende Nutzerdaten sind zusammen genau die Art Entscheidung, die
/// `docs/ai/escalation.md` dem Eigentümer vorbehält. Der mitgelieferte
/// Schlüssel der PWA ist außerdem deaktiviert. Aufgenommen als offene
/// Entscheidung.
///
/// **Der Link „Hier mehr erfahren“** (`reader.moreLabel`). Die Akte öffnet
/// ihre Quellen auch nicht. Öffnen könnte die App sie seit P72 (`LinkOpener`),
/// aber die Datenbank liefert in `facts.quelle` einen Anzeigetext, keine
/// Adresse.
///
/// ## Der Lesemodus füllt den Bildschirm (P123, E-82)
///
/// Die Reiter blendet die App aus, solange eine Seite offen ist, siehe
/// `CollectionPage.onReadingChanged`. Eine Route außerhalb der Shell braucht es
/// dafür nicht. Wo zuletzt gelesen wurde, merkt sich `lastReadProvider`.
///
/// ## Die Initiale geht über zwei Zeilen
///
/// Flutters Textsatz kennt kein `float: left` (`:1648`). [_DropCapBody] misst
/// deshalb, welche Wörter in zwei Zeilen neben den Buchstaben passen, und setzt
/// den Rest darunter. Bis P121 stand der Buchstabe in der ersten Zeile und
/// schob sie weit vom Titel weg (E-517).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/presentation/library_chapter_look.dart';
import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_footer.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_story_image.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/fact_prose.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Lesemodus: ein Fakt als Seite eines Buchs.
class LibraryReaderView extends ConsumerWidget {
  /// Erzeugt die Buchseite für [page].
  const LibraryReaderView({
    required this.volume,
    required this.page,
    required this.onOpenFact,
    this.onBack,
    this.placeQuestions,
    this.moderation,
    this.initialOffset = 0,
    this.onScrolled,
    super.key,
  });

  /// Die Kennung der Bildlaufliste, für Tests.
  static const Key scrollKey = Key('library-reader-scroll');

  /// Die Kennung des Zurück-Wegs, für Tests.
  static const Key backKey = Key('library-reader-back');

  /// Die Kennung des Vorlese-Knopfs, für Tests.
  static const Key listenKey = Key('library-reader-listen');

  /// Die Kennung der Kategorie-Pille, für Tests.
  static const Key categoryKey = Key('library-reader-category');

  /// Die Kennung des Titels, für Tests.
  static const Key titleKey = Key('library-reader-title');

  /// „Erzählt von …“, wenn der Server einen Namen nennt (P111).
  static const Key authorKey = Key('library-reader-author');

  /// Die Kennung des ersten Absatzes samt Initiale, für Tests.
  static const Key bodyKey = Key('library-reader-body');

  /// Die große Initiale, für Tests.
  static const Key initialKey = Key('library-reader-initial');

  /// Die Zeilen neben der Initiale, für Tests.
  static const Key besideInitialKey = Key('library-reader-beside-initial');

  /// Der Rest des ersten Absatzes darunter, für Tests.
  static const Key belowInitialKey = Key('library-reader-below-initial');

  /// Die Kennung eines der drei hinteren Absätze, für Tests.
  static Key paragraphKey(int index) => Key('library-reader-paragraph-$index');

  /// Der Band, in dem geblättert wird. Liefert Name und Farben.
  final LibraryVolume volume;

  /// Die offene Seite mit ihren Nachbarn.
  final LibraryReaderPage page;

  /// Zurück zur Kapitelliste (`closeReader`, `:1854-1857`).
  final VoidCallback? onBack;

  /// Einen Nachbarn öffnen. Bekommt dessen Kennung.
  final void Function(FactId factId) onOpenFact;

  /// Die Ortsfragen an die KI unter dem Text (P130), mit der Farbe der Stadt,
  /// oder `null`. Von außen, weil sie `place_questions` gehören.
  final Widget? Function(Fact fact, Color accent)? placeQuestions;

  /// Melden und Blockieren unter dem Text (P97, E-259), oder `null`.
  ///
  /// Kein Gegenstück in der PWA, die hat beides nirgends (E-243). Von außen,
  /// weil beides `moderation` gehört, und mit derselben Regel wie die Akte
  /// (`FactPage.moderation`): nicht an einem archivierten Fakt, der ist für
  /// niemanden mehr öffentlich. Ohne diesen Weg meldete nur, wer die Akte
  /// direkt nach dem Sammeln noch offen hat.
  final Widget? Function(Fact fact)? moderation;

  /// Wo die Seite aufgeschlagen wird, in Pixeln (P123, E-80).
  final double initialOffset;

  /// Meldet, wie weit gelesen ist, sobald die Seite stillsteht.
  final ValueChanged<double>? onScrolled;

  /// Die Deckkraft der Fläche der Kategorie-Pille, `${city.color}1F`
  /// (`:1637`).
  static const int categoryFillAlpha = 0x1F;

  /// Die Deckkraft des Rands der Kategorie-Pille, `${city.color}66`.
  static const int categoryBorderAlpha = 0x66;

  /// Die Deckkraft des ersten Titelschattens, `${city.color}2E` (`:1639`).
  static const int titleShadowAlpha = 0x2E;

  /// Die Deckkraft des zweiten Titelschattens, `${tok.bookInk}14` (`:1639`).
  static const int titleShadowAlpha2 = 0x14;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AppLanguage language = ref.watch(appLanguageProvider);
    final LibraryReaderPalette palette = LibraryReaderPalette.of(
      Theme.of(context).brightness,
    );
    final Color cityColor = _color(volume.palette.color);
    final Color cityDark = _color(volume.palette.colorDk);
    final Color cityLight = _color(volume.palette.colorLt);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final FactText content = page.fact.contentFor(
      language.code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );

    return ColoredBox(
      color: palette.page,
      child: _PageGestures(
        onPrevious: page.hasPrevious
            ? () => onOpenFact(page.previous!.id)
            : null,
        onNext: page.hasNext ? () => onOpenFact(page.next!.id) : null,
        child: Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                Expanded(
                  child: SafeArea(
                    bottom: false,
                    child: _PageScroll(
                      // Je Seite eine eigene Liste: die nächste beginnt oben
                      // (E-363).
                      key: ValueKey<int>(page.fact.id.value),
                      initialOffset: initialOffset,
                      onScrolled: onScrolled,
                      preload: <String>[
                        ?page.previous?.media?.previewUrl,
                        ?page.next?.media?.previewUrl,
                      ],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _header(
                            context: context,
                            ref: ref,
                            strings: strings,
                            language: language,
                            cityColor: cityColor,
                            cityDark: cityDark,
                            dark: dark,
                            palette: palette,
                          ),
                          const SizedBox(height: libraryReaderHeaderGap),
                          _title(
                            content,
                            cityColor,
                            dark ? cityLight : cityDark,
                            palette,
                          ),
                          if (page.fact.authorName case final String name)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                strings.text(
                                  'fact.toldBy',
                                  params: <String, String>{'name': name},
                                ),
                                key: authorKey,
                                style: FactTypography.bodyText.copyWith(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: palette.ink2,
                                ),
                              ),
                            ),
                          const SizedBox(height: libraryReaderTitleGap),
                          _paragraphs(
                            content,
                            palette,
                            strings,
                            cityColor: cityColor,
                            initialColor: dark ? cityLight : cityColor,
                          ),
                          if (placeQuestions?.call(page.fact, cityColor)
                              case final Widget questions)
                            // Ein Tipp neben das Feld blättert nicht um.
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              excludeFromSemantics: true,
                              onTap: () {},
                              child: questions,
                            ),
                          if (!page.fact.isArchived)
                            if (moderation?.call(page.fact)
                                case final Widget actions)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: libraryReaderParagraphGap,
                                ),
                                child: actions,
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
                LibraryReaderFooter(
                  page: page,
                  palette: palette,
                  cityColor: cityColor,
                  onPrevious: page.hasPrevious
                      ? () => onOpenFact(page.previous!.id)
                      : null,
                  onNext: page.hasNext ? () => onOpenFact(page.next!.id) : null,
                ),
              ],
            ),
            _Spine(color: cityColor, dark: cityDark),
            const _PageCurl(),
          ],
        ),
      ),
    );
  }

  /// Die Kopfreihe: zurück, vorlesen, Kategorie (`:1595-1633`).
  Widget _header({
    required BuildContext context,
    required WidgetRef ref,
    required AppStrings strings,
    required AppLanguage language,
    required Color cityColor,
    required Color cityDark,
    required bool dark,
    required LibraryReaderPalette palette,
  }) {
    final LibraryChapterLook look = libraryChapterLookOf(
      libraryCategoryKeyOf(page.fact.categoryId),
    );
    final String categoryName =
        unlistedCategoryLabel(
          page.fact,
          languageCode: language.code,
          fallbackLanguageCode: AppLanguage.fallback.code,
        ) ??
        strings.text(FactCategory.ofId(look.key).nameKey);

    final Color fill = cityColor.withAlpha(categoryFillAlpha);
    final Color ink = dark
        ? palette.ink
        : palette.cityInk(
            cityDark,
            ground: Color.alphaBlend(fill, palette.page),
          );
    final double symbolSize = MediaQuery.textScalerOf(context).scale(15);

    // Wird es eng, rutschen Vorlesen und Kategorie in die zweite Zeile. Bis
    // P123 blieb von der Kategorie dann nur „§ …“ übrig (E-360).
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: <Widget>[
        _BackPill(
          label: strings.text('common.back'),
          semanticsLabel: strings.text('wallet.backToOverview'),
          onTap: onBack,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: <Widget>[
            _ListenButton(
              label: strings.text('wallet.listen'),
              onTap: () => _speak(ref),
            ),
            Flexible(
              child: Container(
                key: categoryKey,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: fill,
                  border: Border.all(
                    color: cityColor.withAlpha(categoryBorderAlpha),
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: <Widget>[
                      SymbolIcon(
                        look.symbol,
                        size: symbolSize,
                        colors: SymbolColors.ink(ink),
                      ),
                      SizedBox(width: symbolSize * 0.27),
                      Text(
                        categoryName.toUpperCase(),
                        style: TextStyle(
                          fontFamily: FactFont.display,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          letterSpacing: 0.5,
                          height: 1,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Der Titel mit dem Comic-Schatten und der leichten Drehung. [ink] ist hell
  /// das Dunkel der Stadt und dunkel ihr heller Ton.
  Widget _title(
    FactText content,
    Color cityColor,
    Color ink,
    LibraryReaderPalette palette,
  ) => Transform.rotate(
    angle: libraryReaderTitleTiltDegrees * math.pi / 180,
    child: LibraryWholeWordText(
      content.title ?? '',
      textKey: titleKey,
      style: TextStyle(
        fontFamily: FactFont.display,
        fontWeight: FontWeight.w900,
        fontSize: libraryReaderTitleSize,
        height: 1.15,
        letterSpacing: -0.3,
        color: palette.cityInk(ink, minimum: readableLargeTextContrast),
        shadows: <Shadow>[
          Shadow(
            color: cityColor.withAlpha(titleShadowAlpha),
            offset: const Offset(3, 3),
          ),
          Shadow(
            color: palette.ink.withAlpha(titleShadowAlpha2),
            offset: const Offset(5, 5),
          ),
        ],
      ),
    ),
  );

  /// Die vier Textblöcke in ihrer Nummerierung.
  ///
  /// Der erste trägt die Initiale, der zweite hängt an [isRealProse], der
  /// dritte ist kursiv, der vierte bekommt einen Balken in der Stadtfarbe.
  ///
  /// **Die Quelle prüft nur `text2` auf Fließtext** und die beiden dahinter
  /// bloß auf Vorhandensein. Das ist hier übernommen, obwohl die Akte alle drei
  /// prüft: der Anlass des Filters war `text2` mit einem Emotion-Tag darin, und
  /// für `text3` und `text4` ist derselbe Fall nicht gemessen.
  Widget _paragraphs(
    FactText content,
    LibraryReaderPalette palette,
    AppStrings strings, {
    required Color cityColor,
    required Color initialColor,
  }) {
    final String body = factTextWithoutReferences(content.body);
    final String extra = isRealProse(content.bodyExtra)
        ? factTextWithoutReferences(content.bodyExtra)
        : '';
    final String background = factTextWithoutReferences(content.bodyBackground);
    final String today = factTextWithoutReferences(content.bodyToday);
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontWeight: FontWeight.w500,
      fontSize: libraryReaderBodySize,
      height: libraryReaderBodyHeight,
      color: palette.ink2,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Eine Größe für alle vier: so groß wie eingestellt, aber kein Wort
        // zerbricht am Rand.
        final TextScaler scaler = libraryWholeWordScaler(
          context,
          <String>[body, extra, background, today].join(' '),
          style: style,
          width:
              constraints.maxWidth -
              libraryReaderQuoteBarWidth -
              libraryReaderQuoteGap,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (body.isNotEmpty)
                _DropCapBody(
                  text: body,
                  style: style,
                  width: constraints.maxWidth,
                  color: palette.cityInk(
                    initialColor,
                    minimum: readableLargeTextContrast,
                  ),
                ),
              if (page.fact.media case final FactMedia media
                  when media.hasImage)
                LibraryStoryImage(
                  media: media,
                  title: content.title ?? '',
                  strings: strings,
                  palette: palette,
                ),
              if (extra.isNotEmpty) _paragraph(2, extra, style),
              if (background.isNotEmpty)
                _paragraph(
                  3,
                  background,
                  style.copyWith(fontStyle: FontStyle.italic),
                ),
              if (today.isNotEmpty)
                // `bookInk` statt `bookInk2`: der Zitatblock steht kräftiger.
                _paragraph(
                  4,
                  today,
                  style.copyWith(color: palette.ink),
                  quoteColor: cityColor,
                ),
            ],
          ),
        );
      },
    );
  }

  /// Einer der drei hinteren Absätze.
  Widget _paragraph(
    int index,
    String text,
    TextStyle style, {
    Color? quoteColor,
  }) {
    final Widget content = Text(text, style: style);
    return Padding(
      key: paragraphKey(index),
      padding: const EdgeInsets.only(top: libraryReaderParagraphGap),
      child: quoteColor == null
          ? content
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: quoteColor,
                    width: libraryReaderQuoteBarWidth,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: libraryReaderQuoteGap),
                child: content,
              ),
            ),
    );
  }

  /// Liest diese Seite vor, mit den übrigen Geschichten der Stadt dahinter
  /// (P131b, `setPlaylist` in `screen-wallet.jsx:1374`).
  void _speak(WidgetRef ref) => reportDetached(
    ref
        .read(factSpeechProvider.notifier)
        .read(
          page.fact,
          whole: true,
          book: ref.read(libraryReaderOrderProvider(volume.cityKey)),
        ),
    origin: 'collection.reader.speak',
  );

  static Color _color(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}

/// Die Bildlaufliste einer Seite, aufgeschlagen bei [initialOffset].
class _PageScroll extends StatefulWidget {
  const _PageScroll({
    required this.initialOffset,
    required this.onScrolled,
    required this.preload,
    required this.child,
    super.key,
  });

  final double initialOffset;
  final ValueChanged<double>? onScrolled;

  /// Die Bilder der Nachbarseiten. Sie laden schon, damit beim Blättern keins
  /// fehlt.
  final List<String> preload;

  final Widget child;

  @override
  State<_PageScroll> createState() => _PageScrollState();
}

class _PageScrollState extends State<_PageScroll> {
  late final ScrollController _controller = ScrollController(
    initialScrollOffset: widget.initialOffset,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      for (final String address in widget.preload) {
        // Ohne Netz passiert nichts, die Seite versucht es beim Aufschlagen
        // noch einmal.
        unawaited(
          precacheImage(NetworkImage(address), context, onError: (_, _) {}),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: (ScrollEndNotification end) {
          widget.onScrolled?.call(end.metrics.pixels);
          return false;
        },
        child: SingleChildScrollView(
          key: LibraryReaderView.scrollKey,
          controller: _controller,
          padding: libraryReaderPagePadding,
          child: widget.child,
        ),
      );
}

/// Der erste Absatz mit der Initiale.
class _DropCapBody extends StatelessWidget {
  const _DropCapBody({
    required this.text,
    required this.style,
    required this.width,
    required this.color,
  });

  final String text;
  final TextStyle style;
  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Auf Zeichen und nicht auf Code-Einheiten: ein Text, der mit einem Emoji
    // anfängt, würde sonst in zwei halbe Zeichen zerfallen.
    final String initial = text.characters.first;
    final String rest = text.substring(initial.length);
    final TextStyle initialStyle = TextStyle(
      fontFamily: FactFont.display,
      fontWeight: FontWeight.w900,
      fontSize: libraryReaderDropCapSize,
      height: libraryReaderDropCapHeight,
      color: color,
    );
    final double initialWidth = longestWordWidth(
      context,
      initial,
      initialStyle,
    );
    final ({String beside, String below, double height, double baseline})?
    split = _splitBeside(
      context,
      rest,
      width - initialWidth - libraryReaderDropCapGap,
    );
    // Vorgelesen wird der Absatz am Stück und nicht „D“, „ie Ecke“.
    return Semantics(
      key: LibraryReaderView.bodyKey,
      label: text,
      excludeSemantics: true,
      child: split == null
          ? _inTheFirstLine(context, initial, rest, initialStyle)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: initialWidth + libraryReaderDropCapGap,
                      height: split.height,
                      child: Baseline(
                        baseline: split.baseline,
                        baselineType: TextBaseline.alphabetic,
                        child: Align(
                          alignment: Alignment.topLeft,
                          heightFactor: 1,
                          child: Transform.translate(
                            offset: Offset(
                              -libraryReaderDropCapInset * initialWidth,
                              0,
                            ),
                            child: Text(
                              initial,
                              key: LibraryReaderView.initialKey,
                              style: initialStyle,
                              softWrap: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        split.beside,
                        key: LibraryReaderView.besideInitialKey,
                        style: style,
                      ),
                    ),
                  ],
                ),
                if (split.below.isNotEmpty)
                  Text(
                    split.below,
                    key: LibraryReaderView.belowInitialKey,
                    style: style,
                  ),
              ],
            ),
    );
  }

  /// Welcher Teil von [rest] in zwei Zeilen von [free] passt, und wo deren
  /// zweite Grundlinie liegt. `null`, wenn daneben kein Platz für ein Wort ist
  /// oder der Text dort einen Absatz macht.
  ({String beside, String below, double height, double baseline})? _splitBeside(
    BuildContext context,
    String rest,
    double free,
  ) {
    TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) {
      drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    if (free <= 0) {
      return null;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(text: rest, style: drawn),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: free);
    try {
      final int first = painter
          .getLineBoundary(const TextPosition(offset: 0))
          .end;
      final int second = first >= rest.length
          ? rest.length
          : painter.getLineBoundary(TextPosition(offset: first)).end;
      final String beside = rest.substring(0, second);
      if (beside.contains('\n') ||
          longestWordWidth(context, beside, style) > free) {
        return null;
      }
      final double line = painter.preferredLineHeight;
      return (
        beside: beside.trimRight(),
        below: rest.substring(second).trimLeft(),
        height: 2 * line,
        baseline:
            line +
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      );
    } finally {
      painter.dispose();
    }
  }

  /// Bei sehr großer Schrift: der Buchstabe steht in der ersten Zeile.
  Widget _inTheFirstLine(
    BuildContext context,
    String initial,
    String rest,
    TextStyle initialStyle,
  ) {
    // Passt das erste Wort neben den großen Buchstaben nicht mehr in die
    // Zeile, wird der Buchstabe kleiner, nicht das Wort zerrissen.
    final String firstWord = rest.split(RegExp(r'\s')).first;
    final double free = width - longestWordWidth(context, firstWord, style) - 1;
    final double wanted = longestWordWidth(context, initial, initialStyle);
    final double size = wanted <= free
        ? libraryReaderDropCapSize
        : math.max(
            libraryReaderBodySize,
            libraryReaderDropCapSize * free / wanted * 0.96,
          );
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: initial,
            style: initialStyle.copyWith(fontSize: size, height: 0.85),
          ),
          TextSpan(text: rest),
        ],
      ),
      style: style,
    );
  }
}

/// Wischen und Tippen auf die Seitendrittel (`:1532-1549`).
///
/// ## Warum das Tippen nicht prüfen muss, was darunter liegt
///
/// Die Quelle fängt Treffer auf Knöpfe selbst ab
/// (`if (e.target.closest('[role="button"], button, a')) return`, `:1544`),
/// weil ein `onClick` am Elternelement sonst mitfeuert. Flutters
/// Gesten-Arena entscheidet das andersherum: der innerste Erkenner gewinnt,
/// ein Tipp auf den Zurück-Knopf erreicht diesen Erkenner also nie.
class _PageGestures extends StatefulWidget {
  const _PageGestures({
    required this.child,
    required this.onPrevious,
    required this.onNext,
  });

  final Widget child;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  State<_PageGestures> createState() => _PageGesturesState();
}

class _PageGesturesState extends State<_PageGestures> {
  /// Die zurückgelegte waagerechte Strecke der laufenden Geste.
  ///
  /// Aufsummiert, weil `DragEndDetails` nur die Geschwindigkeit trägt und
  /// nicht die Strecke. Die Quelle entscheidet über die **Strecke**
  /// (`clientX` beim Loslassen minus `clientX` beim Auflegen, `:1534-1537`),
  /// und das ist nicht dasselbe: ein langsamer Zug über die halbe Seite hat
  /// kaum Geschwindigkeit und ist trotzdem ein Blättern.
  double _dragDx = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: (_) => _dragDx = 0,
    onHorizontalDragUpdate: (DragUpdateDetails d) => _dragDx += d.delta.dx,
    onHorizontalDragEnd: _onDragEnd,
    onTapUp: _onTapUp,
    child: widget.child,
  );

  /// `dx < 0 && next` blättert vorwärts, `dx > 0 && prev` zurück (`:1538`).
  ///
  /// Die Quelle prüft zusätzlich `Math.abs(dy) > Math.abs(dx)` und verwirft
  /// dann (`:1537`). Das braucht es hier nicht: `onHorizontalDragEnd` bekommt
  /// die Geste erst, wenn die Arena sie als waagerecht entschieden hat, und
  /// eine senkrechte gewinnt die Bildlaufliste.
  void _onDragEnd(DragEndDetails details) {
    final double dx = _dragDx;
    _dragDx = 0;
    if (dx.abs() < libraryReaderSwipeThreshold) {
      return;
    }
    if (dx < 0) {
      widget.onNext?.call();
    } else {
      widget.onPrevious?.call();
    }
  }

  void _onTapUp(TapUpDetails details) {
    final Size? size = context.size;
    if (size == null || size.width <= 0) {
      return;
    }
    final double relative = details.localPosition.dx / size.width;
    if (relative < libraryReaderTapZoneStart) {
      widget.onPrevious?.call();
    } else if (relative > libraryReaderTapZoneEnd) {
      widget.onNext?.call();
    }
  }
}

/// Der Buchrücken am linken Seitenrand (`:1575-1580`).
class _Spine extends StatelessWidget {
  const _Spine({required this.color, required this.dark});

  final Color color;
  final Color dark;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    bottom: 0,
    width: libraryReaderSpineWidth,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[dark, color, dark],
            stops: libraryReaderSpineStops,
          ),
        ),
      ),
    ),
  );
}

/// Der Schatten am rechten Seitenrand, der die gewölbte Seite andeutet
/// (`:1581-1586`).
class _PageCurl extends StatelessWidget {
  const _PageCurl();

  @override
  Widget build(BuildContext context) => Positioned(
    right: 0,
    top: 0,
    bottom: 0,
    width: libraryReaderCurlWidth,
    child: const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: libraryReaderCurlColors,
            stops: libraryReaderCurlStops,
          ),
        ),
      ),
    ),
  );
}

/// Der Zurück-Knopf in der Kopfreihe (`:1596-1614`).
class _BackPill extends StatelessWidget {
  const _BackPill({
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
  });

  final String label;
  final String semanticsLabel;
  final VoidCallback? onTap;

  static const TextStyle _style = TextStyle(
    fontFamily: FactFont.display,
    fontWeight: FontWeight.w900,
    fontSize: 13,
    letterSpacing: 0.5,
    height: 1,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    container: true,
    label: semanticsLabel,
    excludeSemantics: true,
    onTap: onTap,
    child: TapArea(
      key: LibraryReaderView.backKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: libraryTapMargin,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        decoration: libraryRedPillDecoration(
          shadows: const <BoxShadow>[
            BoxShadow(
              color: Color(0x4DE8380D),
              offset: Offset(0, 3),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: <Widget>[
            Text('‹', style: _style.copyWith(fontSize: 16)),
            Flexible(
              child: LibraryWholeWordText(label.toUpperCase(), style: _style),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Der Kopfhörer-Knopf (`:1616-1630`).
class _ListenButton extends StatelessWidget {
  const _ListenButton({required this.label, required this.onTap});

  /// Die Fläche des Knopfs, `rgba(232,56,13,0.10)` (`:1622`).
  ///
  /// `0.10 * 255 = 25,5 → 26 = 0x1A`.
  static const Color fill = Color(0x1AE8380D);

  /// Der Rand, `rgba(232,56,13,0.40)`: `0.40 * 255 = 102 = 0x66`.
  static const Color border = Color(0x66E8380D);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    container: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: TapArea(
      key: LibraryReaderView.listenKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: libraryReaderListenSize + 4,
        child: Center(
          child: Container(
            width: libraryReaderListenSize,
            height: libraryReaderListenSize,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: Border.fromBorderSide(BorderSide(color: border)),
            ),
            // Ein Zeichen in einem festen Kreis: es wächst nicht mit.
            child: const TonedSymbol(
              AppSymbols.headphones,
              size: 25,
              isDark: false,
            ),
          ),
        ),
      ),
    ),
  );
}
