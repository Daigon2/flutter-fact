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
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_whole_word_text.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bildunterschrift und Nachweis in einer Zeile, leer ohne beides.
///
/// Der Nachweis steht ungekürzt da und nennt die Lizenz, sonst fehlte bei
/// Bildern unter Creative Commons eine Pflichtangabe (E-268). Der Ersatzname
/// ist der der Akte.
String libraryStoryImageCredit(FactMedia media, PlacePictureText text) {
  String? given(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();

  final String? author =
      given(media.attribution) ??
      (media.sourceUrl == null ? null : 'Wikimedia');
  final String? license = given(media.license);
  final String rights = <String>[
    if (author != null) '© $author',
    if (license != null && license.toLowerCase() != 'unknown') license,
  ].join(', ');
  return <String>[
    ?given(text.caption),
    if (rights.isNotEmpty) rights,
  ].join(' · ');
}

/// Das gerahmte Bild mit Nachweis. Ein Tipp zeigt es groß.
class LibraryStoryImage extends StatefulWidget {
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
  State<LibraryStoryImage> createState() => _LibraryStoryImageState();
}

class _LibraryStoryImageState extends State<LibraryStoryImage> {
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
    final String credit = libraryStoryImageCredit(widget.media, _text);
    void zoom() => unawaited(_showZoom(context, preview: address));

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
            if (credit.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LibraryWholeWordText(
                  credit,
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
              ),
          ],
        ),
      ),
    );
  }

  /// Öffnet das Bild groß, ohne Übergang wie in der Quelle.
  Future<void> _showZoom(BuildContext context, {required String preview}) {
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
  });

  final String address;

  /// Steht da, solange das große Bild lädt, und wenn es nicht lädt.
  final String preview;

  final String description;
  final AppStrings strings;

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
