/// Das Bild zur Geschichte im Lesemodus (P123, J131),
/// `02_Frontend/app/screen-wallet.jsx:1493-1523`, und seine große Ansicht
/// (`:1401-1412`).
///
/// Geladen wird wie in der Akte: dieselbe Adresse über `Image.network`, also
/// auch derselbe Zwischenspeicher. Ohne Netz oder mit totem Link fehlt das
/// Bild samt Nachweis, und die Seite sieht aus wie eine ohne Bild.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/picture_credit_labels.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Nachweis zum Bild im Lesemodus, `null`, wenn der Server nichts sagt.
///
/// Dieselben Angaben wie im Kopf der Akte: Creative Commons verlangt neben
/// Urheber und Lizenz auch deren Text, die Fundstelle und den Hinweis auf
/// Änderungen (E-268).
PictureCredit? libraryStoryImageCredit(
  FactMedia media,
  PlacePictureText text,
  AppStrings strings,
) {
  final Uri? source = webAddressOf(media.sourceUrl);
  if (media.author == null && media.licenseName == null && source == null) {
    return null;
  }
  return pictureCreditOf(
    strings,
    title: media.title,
    author: media.author,
    license: media.licenseName,
    licenseUrl: webAddressOf(media.licenseUrl),
    sourceUrl: source,
    changes: <String>[
      ?text.changes,
      // Der Rahmen schneidet zu, und gezeigt wird die Vorschau.
      strings.text('cityintro.credit.changes'),
    ].join(', '),
  );
}

/// Das gerahmte Bild mit Nachweis. Ein Tipp zeigt es groß.
class LibraryStoryImage extends ConsumerStatefulWidget {
  /// [media] braucht ein Bild ([FactMedia.hasImage]).
  const LibraryStoryImage({
    required this.media,
    required this.title,
    required this.strings,
    required this.palette,
    super.key,
  });

  /// Der Rahmen, für Tests.
  static const Key frameKey = Key('library-story-image');

  /// Bildunterschrift und Nachweis, für Tests.
  static const Key creditKey = Key('library-story-image-credit');

  /// Die große Ansicht, für Tests.
  static const Key zoomKey = Key('library-story-image-zoom');

  /// Ihr Schließen-Knopf, für Tests.
  static const Key zoomCloseKey = Key('library-story-image-zoom-close');

  /// Wie lange das Bild einblendet, `opacity 0.25s ease`.
  static const Duration fadeIn = Duration(milliseconds: 250);

  /// Das Bild.
  final FactMedia media;

  /// Der Titel der Geschichte, als Beschreibung für ein Bild ohne eigene.
  final String title;

  /// Die Texte.
  final AppStrings strings;

  /// Die Farben der Buchseite.
  final LibraryReaderPalette palette;

  @override
  ConsumerState<LibraryStoryImage> createState() => _LibraryStoryImageState();
}

class _LibraryStoryImageState extends ConsumerState<LibraryStoryImage> {
  /// Erst die Vorschau, scheitert sie, das Original.
  late final List<String> _addresses = <String>{
    widget.media.previewUrl!,
    widget.media.fullUrl!,
  }.toList();

  int _attempt = 0;

  /// Unterschrift und Beschreibung in der Sprache der App (E-542).
  PlacePictureText get _text => widget.media.textFor(
    widget.strings.language.code,
    fallbackLanguageCode: AppLanguage.fallback.code,
  );

  Future<bool> _openLink(Uri address) =>
      ref.read(linkOpenerProvider).open(address);

  void _failed(int attempt) =>
      // Der Fehler kommt mitten im Bildaufbau an.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _attempt == attempt) {
          setState(() => _attempt = attempt + 1);
        }
      });

  @override
  Widget build(BuildContext context) {
    if (_attempt >= _addresses.length) {
      return const SizedBox.shrink();
    }
    final int attempt = _attempt;
    final String address = _addresses[attempt];
    final PictureCredit? credit = libraryStoryImageCredit(
      widget.media,
      _text,
      widget.strings,
    );
    final String line = <String>[
      ?_text.caption?.trim(),
      ?credit?.shortLine(widget.strings),
    ].join(' · ');
    void zoom() =>
        unawaited(_showZoom(context, preview: address, credit: credit));

    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      // Ein Tipp daneben, etwa auf den Nachweis, blättert nicht um
      // (`stopPropagation` am `figure`).
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              button: true,
              container: true,
              excludeSemantics: true,
              label: widget.strings.text('wallet.imageZoom'),
              value: _text.altText,
              onTap: zoom,
              child: TapArea(
                onTap: zoom,
                child: Transform.rotate(
                  angle: 0.6 * math.pi / 180,
                  child: Container(
                    key: LibraryStoryImage.frameKey,
                    height: 220,
                    decoration: BoxDecoration(
                      color: widget.palette.imageGround,
                      border: Border.all(
                        color: widget.palette.imageFrame,
                        width: 5,
                      ),
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x2E000000),
                          offset: Offset(0, 6),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(1),
                      child: Image.network(
                        address,
                        key: ValueKey<String>(address),
                        fit: BoxFit.cover,
                        frameBuilder: (_, Widget child, int? frame, bool now) =>
                            now
                            ? child
                            : AnimatedOpacity(
                                opacity: frame == null ? 0 : 1,
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : LibraryStoryImage.fadeIn,
                                curve: Curves.ease,
                                child: child,
                              ),
                        errorBuilder: (_, _, _) {
                          _failed(attempt);
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (line.isNotEmpty) _creditLine(context, line, credit),
          ],
        ),
      ),
    );
  }

  /// Unterschrift und Nachweis. Ein Tipp öffnet den ganzen Nachweis mit den
  /// Links zu Lizenz und Fundstelle.
  Widget _creditLine(BuildContext context, String line, PictureCredit? credit) {
    final Widget text = Padding(
      padding: const EdgeInsets.only(top: 6),
      child: LibraryWholeWordText(
        line,
        textKey: LibraryStoryImage.creditKey,
        style: FactTypography.bodyText.copyWith(
          fontSize: 12,
          height: 1.4,
          // `opacity: 0.85` auf dem Papier.
          color: Color.alphaBlend(
            widget.palette.ink2.withAlpha(0xD9),
            widget.palette.page,
          ),
        ),
      ),
    );
    if (credit == null) {
      return text;
    }
    void open() => unawaited(
      showPictureCredit(context, credit: credit, onOpenLink: _openLink),
    );
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: widget.strings.text(
        'cityintro.credit.label',
        params: <String, String>{'credit': line},
      ),
      hint: widget.strings.text('cityintro.credit.hint'),
      onTap: open,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        // 48 für den Finger, die Zeile selbst ist flacher.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: text,
        ),
      ),
    );
  }

  /// Öffnet das Bild groß, ohne Übergang wie in der Quelle.
  Future<void> _showZoom(
    BuildContext context, {
    required String preview,
    required PictureCredit? credit,
  }) {
    final PlacePictureText text = _text;
    return showGeneralDialog<void>(
      context: context,
      barrierColor: const Color(0xEB000000),
      transitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => _StoryImageZoom(
        address: widget.media.fullUrl!,
        preview: preview,
        description: text.altText ?? text.caption ?? widget.title,
        strings: widget.strings,
        credit: credit,
        onOpenLink: _openLink,
      ),
    );
  }
}

/// Das ganze Bild auf Schwarz. Ein Tipp irgendwohin schließt.
class _StoryImageZoom extends StatelessWidget {
  const _StoryImageZoom({
    required this.address,
    required this.preview,
    required this.description,
    required this.strings,
    required this.credit,
    required this.onOpenLink,
  });

  final String address;

  /// Steht da, solange das große Bild lädt, und wenn es nicht lädt.
  final String preview;

  final String description;
  final AppStrings strings;

  /// Steht auch auf dem großen Bild, wie auf jedem anderen (P128).
  final PictureCredit? credit;
  final OpenLink onOpenLink;

  @override
  Widget build(BuildContext context) {
    // `context.pop()` und nicht `Navigator.pop`: ADR-004.
    void close() => context.pop();
    final Widget small = Image.network(
      preview,
      semanticLabel: description,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: strings.text('wallet.imageZoom'),
      child: Stack(
        key: LibraryStoryImage.zoomKey,
        fit: StackFit.expand,
        children: <Widget>[
          GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: close,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.network(
                    address,
                    semanticLabel: description,
                    frameBuilder: (_, Widget child, int? frame, bool now) =>
                        now || frame != null ? child : small,
                    errorBuilder: (_, _, _) => small,
                  ),
                ),
              ),
            ),
          ),
          if (credit case final PictureCredit credit)
            Positioned(
              left: 12,
              right: 4,
              bottom: MediaQuery.paddingOf(context).bottom + 4,
              child: Align(
                alignment: Alignment.bottomRight,
                child: PictureCreditBadge(
                  credit: credit,
                  onOpenLink: onOpenLink,
                ),
              ),
            ),
          Positioned(
            // 44 sichtbar, 48 für den Finger.
            top: math.max(14, MediaQuery.paddingOf(context).top + 8) - 2,
            right: 12,
            child: Semantics(
              button: true,
              container: true,
              excludeSemantics: true,
              label: strings.text('common.close'),
              onTap: close,
              child: TapArea(
                key: LibraryStoryImage.zoomCloseKey,
                behavior: HitTestBehavior.opaque,
                onTap: close,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      // Dunkel unter dem hellen Schleier, sonst verschwindet
                      // das Zeichen auf einem hellen Bild.
                      color: const Color(0xB3262626),
                      border: Border.all(color: const Color(0x4DFFFFFF)),
                    ),
                    child: const Icon(
                      Icons.close,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
