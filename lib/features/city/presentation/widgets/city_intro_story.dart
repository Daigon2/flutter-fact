import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_heading.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Baut den Knopf, der auf der letzten Karte den Abschluss-Knopf ersetzt, in
/// den Farben des Intros (P64).
typedef CityIntroActionBuilder = Widget Function(Color accent, Color ink);

/// Öffnet das Stadt-Intro zu [city] über der ganzen App (P43).
///
/// Liefert den Fakt, zu dem der letzte Knopf führen soll, sonst `null`. Hat die
/// Stadt kein Intro, passiert nichts.
///
/// [lastCardAction] kommt von außen, wenn das Intro aus der Geschichte des
/// Tages geöffnet wird: gibt es keinen nahen Fakt, steht er statt
/// „Los geht's“ auf der letzten Karte (`screen-city-intro.jsx:435-456`).
Future<CityIntroTarget?> showCityIntro(
  BuildContext context,
  City city, {
  CityIntroActionBuilder? lastCardAction,
}) async {
  final CityIntro? intro = cityIntroOf(city.slug);
  if (intro == null) {
    return null;
  }
  return showGeneralDialog<CityIntroTarget>(
    context: context,
    barrierColor: _StoryColors.of(context).dim,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200),
    pageBuilder: (BuildContext context, _, _) => CityIntroStory(
      city: city,
      intro: intro,
      lastCardAction: lastCardAction,
    ),
    transitionBuilder: (_, Animation<double> animation, _, Widget child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Die Farben, `_cityIntroTokens` in `screen-city-intro.jsx:10-55`.
final class _StoryColors {
  const _StoryColors({
    required this.sheet,
    required this.ink,
    required this.accent,
    required this.eyebrow,
    required this.progress,
    required this.dim,
  });

  factory _StoryColors.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const _StoryColors(
          sheet: Color(0xFF1A1714),
          ink: Color(0xFFFDF5E8),
          accent: Color(0xFFE8380D),
          eyebrow: Color(0xFFF5C518),
          progress: Color(0xFFF5C518),
          dim: Color(0x8C0F0D0A),
        )
      : const _StoryColors(
          sheet: Color(0xFFFDF5E8),
          ink: Color(0xFF13100E),
          accent: Color(0xFFB83A2E),
          eyebrow: Color(0xFFB83A2E),
          progress: Color(0xFFB83A2E),
          dim: Color(0x730F0D0A),
        );

  final Color sheet;
  final Color ink;
  final Color accent;
  final Color eyebrow;
  final Color progress;
  final Color dim;

  Color get soft => ink.withValues(alpha: 0.82);

  Color get mute => ink.withValues(alpha: 0.65);
}

/// Die Entfernung am Schlussknopf, `formatDist` (`screen-map.jsx:305`):
/// dieselbe Schreibweise wie auf der Karte zum Ballon, die danach erscheint.
String formatCityIntroDistance(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

/// Die Karten des Stadt-Intros, `CityIntroScreen` in
/// `screen-city-intro.jsx:168-506`.
class CityIntroStory extends ConsumerStatefulWidget {
  /// Erzeugt die Karten zu [intro].
  const CityIntroStory({
    required this.city,
    required this.intro,
    this.lastCardAction,
    super.key,
  });

  /// Ersetzt den Abschluss-Knopf, solange kein Fakt in der Nähe ist.
  final CityIntroActionBuilder? lastCardAction;

  /// Die Fläche, auf der getippt und gewischt wird.
  static const Key sheetKey = ValueKey<String>('city-intro-sheet');

  /// Das runde ✕.
  static const Key closeKey = ValueKey<String>('city-intro-close');

  /// Die Stadt, für den nächsten Fakt am Schluss.
  final City city;

  /// Der Inhalt.
  final CityIntro intro;

  @override
  ConsumerState<CityIntroStory> createState() => _CityIntroStoryState();
}

class _CityIntroStoryState extends ConsumerState<CityIntroStory> {
  /// Ab dieser Strecke zählt eine Bewegung als Wischen (`:254`).
  static const double _swipeDistance = 40;

  /// Links davon blättert ein Tipp zurück (`:243-244`).
  static const double _backZone = 0.3;

  final ScrollController _scroll = ScrollController();
  int _index = 0;
  double _dragStart = 0;
  bool _precached = false;

  List<CityIntroCard> get _cards => widget.intro.cards;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) {
      return;
    }
    _precached = true;
    // Sonst bleibt die Bildfläche beim Blättern erst leer (`:219-222`). Ein
    // Fehlschlag ist hier keiner: die Anzeige hat ihren eigenen Rückfall.
    for (final CityIntroCard card in _cards) {
      final CityPicture? picture = cityPictureOf(card);
      if (picture != null) {
        unawaited(
          precacheImage(
            cityPictureProvider(picture),
            context,
            onError: (_, _) {},
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _close([CityIntroTarget? target]) => context.pop(target);

  void _next() {
    if (_index == _cards.length - 1) {
      _close();
      return;
    }
    _show(_index + 1);
  }

  void _previous() {
    if (_index > 0) {
      _show(_index - 1);
    }
  }

  void _show(int index) {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
    setState(() => _index = index);
  }

  void _onSwipeEnd(DragEndDetails details) {
    final double moved = details.globalPosition.dx - _dragStart;
    if (moved < -_swipeDistance) {
      _next();
    } else if (moved > _swipeDistance) {
      _previous();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final _StoryColors colors = _StoryColors.of(context);
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    // `top: 78, bottom: 60` (`:307`). Auf kleinen Geräten bliebe davon zu wenig
    // Karte übrig.
    final bool roomy = MediaQuery.sizeOf(context).height >= 640;

    final double side = 12 + sideRoom(MediaQuery.sizeOf(context).width - 24);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        side,
        math.max(safe.top + 12, roomy ? 78 : 24),
        side,
        math.max(safe.bottom + 12, roomy ? 60 : 24),
      ),
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _previous,
          const SingleActivator(LogicalKeyboardKey.escape): _close,
        },
        child: Focus(
          autofocus: true,
          // Nur für die Pfeiltasten, kein Halt für Tab.
          skipTraversal: true,
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: widget.intro.welcome.title.inLanguage(strings.language.code),
            child: Material(
              key: CityIntroStory.sheetKey,
              color: colors.sheet,
              elevation: 12,
              borderRadius: const BorderRadius.all(Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints size) => Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTapUp: (TapUpDetails tap) =>
                          tap.localPosition.dx < size.maxWidth * _backZone
                          ? _previous()
                          : _next(),
                      onHorizontalDragStart: (DragStartDetails drag) =>
                          _dragStart = drag.globalPosition.dx,
                      onHorizontalDragEnd: _onSwipeEnd,
                      child: _card(strings, colors, size.maxHeight),
                    ),
                    Positioned(
                      top: 12,
                      left: 14,
                      right: 14,
                      child: _Progress(
                        count: _cards.length,
                        index: _index,
                        color: colors.progress,
                      ),
                    ),
                    Positioned(
                      top: 72,
                      left: 0,
                      right: 0,
                      height: 48,
                      child: _readerButtons(strings),
                    ),
                    Positioned(
                      top: 20 - CityIntroCloseButton.tapInset,
                      right: 12 - CityIntroCloseButton.tapInset,
                      child: CityIntroCloseButton(
                        key: CityIntroStory.closeKey,
                        label: strings.text('common.close'),
                        onTap: _close,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Bild und Text der aktuellen Karte, zusammen scrollbar.
  Widget _card(AppStrings strings, _StoryColors colors, double height) {
    final CityIntroCard card = _cards[_index];
    final double hero = math.max(170, height * (_index == 0 ? 0.46 : 0.38));
    return SingleChildScrollView(
      controller: _scroll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: hero,
            child: CityIntroPicture(
              card: card,
              fallback: cityPictureOf(widget.intro.welcome),
            ),
          ),
          Container(
            constraints: BoxConstraints(minHeight: math.max(0, height - hero)),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            child: _StoryText(
              card: card,
              strings: strings,
              colors: colors,
              footer: _footer(strings, colors),
            ),
          ),
        ],
      ),
    );
  }

  /// Auf der ersten Karte der Hinweis zum Blättern, auf der letzten der Knopf.
  Widget? _footer(AppStrings strings, _StoryColors colors) {
    if (_index == 0) {
      // Nicht für Bildschirmleser: dort gibt es eigene Knöpfe.
      return ExcludeSemantics(
        child: WholeWordText(
          strings.text('cityintro.tapHint'),
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 12,
            color: colors.mute,
          ),
        ),
      );
    }
    if (_index < _cards.length - 1) {
      return null;
    }
    final CityIntroTarget? target = ref.watch(
      cityIntroTargetProvider(widget.city),
    );
    final CityIntroActionBuilder? action = widget.lastCardAction;
    if (target == null && action != null) {
      final int count =
          ref.watch(cityStoryCountsProvider).value?[widget.city.slug] ?? 0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // `screen-city-intro.jsx:439`. Ohne Geschichten keine Zeile.
          if (count > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: WholeWordText(
                strings
                    .text(
                      count == 1 ? 'daily.intro.countOne' : 'daily.intro.count',
                      params: <String, String>{
                        'n': '$count',
                        'city': widget.city.nameIn(
                          ref.watch(appLanguageProvider).code,
                        ),
                      },
                    )
                    .toUpperCase(),
                textAlign: TextAlign.center,
                style: FactTypography.mono.copyWith(
                  fontSize: 11,
                  letterSpacing: 11 * 0.08,
                  color: colors.mute,
                ),
              ),
            ),
          action(colors.accent, colors.ink),
        ],
      );
    }
    return _CtaButton(
      label: target == null
          ? strings.text('cityintro.cta')
          : strings.text(
              'cityintro.ctaNearest',
              params: <String, String>{
                'd': formatCityIntroDistance(target.distanceInMeters),
              },
            ),
      hasArrow: target == null,
      color: colors.accent,
      onPressed: () => _close(target),
    );
  }

  /// Blättern für Bildschirmleser: zwei Knöpfe, die nur im Vorlesebaum stehen.
  ///
  /// Ein leerer `SizedBox` nimmt keine Berührung an, die Fläche darunter behält
  /// Tipp und Wischen.
  Widget _readerButtons(AppStrings strings) => Row(
    children: <Widget>[
      Expanded(
        child: _index == 0
            ? const SizedBox.expand()
            : Semantics(
                container: true,
                button: true,
                label: strings.text('common.back'),
                onTap: _previous,
                child: const SizedBox.expand(),
              ),
      ),
      Expanded(
        child: _index == _cards.length - 1
            ? const SizedBox.expand()
            : Semantics(
                container: true,
                button: true,
                label: strings.text('tour.v3.next'),
                onTap: _next,
                child: const SizedBox.expand(),
              ),
      ),
    ],
  );
}

/// Kapitel, Überschrift, Text und darunter, was die Karte anbietet.
class _StoryText extends StatelessWidget {
  const _StoryText({
    required this.card,
    required this.strings,
    required this.colors,
    required this.footer,
  });

  final CityIntroCard card;
  final AppStrings strings;
  final _StoryColors colors;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final String language = strings.language.code;
    final CityIntroText? chapter = card.chapter;
    final String? number = card.number;
    final bool isWelcome = chapter == null;
    final TextStyle eyebrow = FactTypography.heading.copyWith(
      fontSize: 11,
      letterSpacing: 11 * (isWelcome ? 0.18 : 0.14),
      color: colors.eyebrow,
    );
    return Column(
      // Mit der Mindesthöhe darüber rückt der Fuß nach unten, wie
      // `marginTop: 'auto'` in der Quelle.
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: <Widget>[
            Wrap(
              spacing: 10,
              children: <Widget>[
                WholeWordText(
                  (chapter?.inLanguage(language) ??
                          strings.text('cityintro.welcomeEyebrow'))
                      .toUpperCase(),
                  style: eyebrow,
                ),
                if (number != null)
                  WholeWordText(
                    '· $number',
                    style: eyebrow.copyWith(
                      color: colors.mute,
                      letterSpacing: 11 * 0.08,
                    ),
                  ),
              ],
            ),
            Semantics(
              header: true,
              // Nach „Weiter“ liest die Vorlesehilfe die neue Überschrift.
              liveRegion: true,
              child: CityHeading(
                card.title.inLanguage(language),
                style: FactTypography.emphasis.copyWith(
                  fontSize: isWelcome ? 32 : 26,
                  height: isWelcome ? 1.1 : 1.15,
                  letterSpacing: isWelcome ? -0.48 : -0.26,
                  color: colors.ink,
                ),
              ),
            ),
            WholeWordText(
              card.body.inLanguage(language),
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.55,
                color: colors.soft,
              ),
            ),
          ],
        ),
        if (footer != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: footer),
      ],
    );
  }
}

class _CtaButton extends StatelessWidget {
  const _CtaButton({
    required this.label,
    required this.hasArrow,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final bool hasArrow;
  final Color color;
  final VoidCallback onPressed;

  static const Color _ink = Color(0xFFFDF5E8);
  static final TextStyle _style = FactTypography.emphasis.copyWith(
    fontSize: 15,
    letterSpacing: 0.3,
    color: _ink,
  );

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(44, 52),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      backgroundColor: color,
      foregroundColor: _ink,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      textStyle: _style,
    ),
    child: hasArrow
        ? SymbolText.after(
            label,
            symbol: TextSymbols.arrow,
            textAlign: TextAlign.center,
            style: _style,
          )
        : Text(label, textAlign: TextAlign.center),
  );
}

/// Ein Strich je Karte; gefüllt bis zur aktuellen.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.count,
    required this.index,
    required this.color,
  });

  final int count;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: Row(
        spacing: 4,
        children: <Widget>[
          for (int i = 0; i < count; i++)
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  // Heller Grund statt des fast durchsichtigen der Quelle: der
                  // Strich liegt auf einem Foto.
                  color: i <= index ? color : const Color(0x99FFFFFF),
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
