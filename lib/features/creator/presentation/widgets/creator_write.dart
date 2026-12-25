import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// „Was ist hier passiert?“ (P107).
///
/// Der Text hat Vorrang. Am Anfang schwebt der Ballon groß über der Karte, die
/// Anstöße als kleinere daneben. Sobald jemand mehr als drei Zeilen geschrieben
/// hat oder scrollt, rückt er klein in die Kopfzeile, und die Anstöße stehen
/// ganz ausgeschrieben über „Weiter“, wenn dafür Platz ist. Danach bleibt es so: ein Ballon, der
/// beim Löschen wieder wächst, schöbe den Text hin und her.
///
/// Ein Anstoß tauscht nur die Frage über dem Text. In den Text schreibt die App
/// nie etwas hinein.
class CreatorWrite extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const CreatorWrite({
    required this.controller,
    required this.attribution,
    required this.onChanged,
    required this.onBack,
    required this.onClose,
    required this.onNext,
    super.key,
  });

  /// Die Geschichte.
  final TextEditingController controller;

  /// Der Kartennachweis, solange die Karte zu sehen ist.
  final Widget attribution;

  /// Nach jedem Zeichen.
  final ValueChanged<String> onChanged;

  /// Zurück zum Ort.
  final VoidCallback onBack;

  /// Den Creator verlassen.
  final VoidCallback onClose;

  /// Weiter zum Titel.
  final VoidCallback onNext;

  /// Das Textfeld.
  static const Key bodyKey = Key('creator-body');

  /// „Weiter“.
  static const Key nextKey = Key('creator-next');

  /// Was die Redaktion schrieb.
  static const Key noteKey = Key('creator-write-note');

  /// Der Anstoß mit dem Schlüssel [question].
  static Key promptKey(String question) => Key('creator-prompt-$question');

  /// Die drei Fragen, die erste steht am Anfang über dem Text.
  static const List<String> questions = <String>[
    'creator.write.what',
    'creator.write.who',
    'creator.write.today',
  ];

  /// So viele Zeilen darf der Text haben, bevor der Ballon Platz macht.
  static const int roomyLines = 3;

  /// Wo der Boden des großen Ballons liegt, unter der Statusleiste. Die Seite
  /// schiebt die Karte so, dass der gewählte Ort dort liegt.
  static const double groundBelowSafeArea = 188;

  @override
  ConsumerState<CreatorWrite> createState() => _CreatorWriteState();
}

class _CreatorWriteState extends ConsumerState<CreatorWrite> {
  static const double _side = 20;

  /// Darunter bleiben neben Überschrift und Knopf keine zwei Zeilen Text.
  static const double _cramped = 190;

  final ScrollController _scroll = ScrollController();
  String _question = CreatorWrite.questions.first;
  bool _isCompact = false;

  static final RegExp _sentenceEnd = RegExp(r'[.!?…](\s|$)');

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.offset > 0 && !_isCompact) {
        setState(() => _isCompact = true);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  TextStyle _textStyle(FactColors colors) => FactTypography.bodyText.copyWith(
    fontSize: 17,
    height: 1.45,
    color: colors.ink,
  );

  bool _isLong(BuildContext context, double width) {
    // Im ersten Bild hat die Seite noch keine Breite.
    if (width <= 0) {
      return false;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: widget.controller.text,
        style: _textStyle(context.factColors),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: CreatorWrite.roomyLines,
    )..layout(maxWidth: width);
    final bool isLong = painter.didExceedMaxLines;
    painter.dispose();
    return isLong;
  }

  /// Um wie viel der Text größer ist. An seiner eigenen Größe gemessen: Android
  /// vergrößert kleine Schrift stärker als große.
  static double _textScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) / 17;

  /// So viel Platz braucht der Schritt, damit neben offener Tastatur die
  /// Anstöße **ganz** hinpassen und trotzdem gut fünf Zeilen Text bleiben.
  static const double _roomForPrompts = 330;

  /// Dasselbe mit den Knöpfen für ein Foto. Fehlt der Platz, stehen sie in der
  /// Vorschau.
  static const double _roomForPhoto = 270;

  /// Die Knöpfe für ein Foto, eine Zeile hoch.
  static const double _photoRow = 48;

  void _ask(String question) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _question = question);
  }

  @override
  Widget build(BuildContext context) {
    final StoryDraft draft = ref.watch(creatorDraftProvider);
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bool takesPhotos = ref.watch(creatorPhotosAreOnProvider);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double room = box.maxHeight - math.max(keyboard, safe.bottom);
        // Einmal klein, immer klein, solange dieser Schritt offen ist.
        _isCompact =
            _isCompact || _isLong(context, box.maxWidth - 2 * _side - 4);
        final bool isCompact =
            _isCompact || hasCreatorLargeText(context) || room < 460;
        final double free = room - safe.top - CreatorTopBar.height;
        final bool hasPhotoRow =
            takesPhotos && free >= _roomForPhoto * _textScale(context);
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: isCompact ? 1 : 0),
          duration: creatorMotion(context),
          curve: creatorCurve,
          builder: (BuildContext context, double t, _) {
            final double head = lerpDouble(
              safe.top + CreatorWrite.groundBelowSafeArea + 14,
              safe.top + CreatorTopBar.height,
              t,
            )!;
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: _Veil(top: head, solid: t),
                ),
                if (t < 1) ..._bubbles(strings, box.maxWidth, safe.top, 1 - t),
                _balloon(draft, box.maxWidth, safe.top, t),
                if (t < 0.5)
                  Positioned(
                    left: 12,
                    top: head - 50,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: widget.attribution,
                    ),
                  ),
                Positioned(
                  top: safe.top,
                  left: 0,
                  right: 0,
                  child: CreatorTopBar(
                    backLabel: strings.text('common.back'),
                    closeLabel: strings.text('common.close'),
                    onBack: widget.onBack,
                    onClose: widget.onClose,
                  ),
                ),
                Positioned(
                  // E-1011: Darüber kommen und gehen Geschwister. Ohne
                  // Schlüssel baute Flutter das Textfeld dabei neu, und wer
                  // gerade tippte, verlor Buchstaben.
                  key: const ValueKey<String>('page'),
                  top: head + 4,
                  left: _side,
                  right: _side,
                  bottom: math.max(keyboard, safe.bottom) + 12,
                  child: _page(
                    strings,
                    colors,
                    draft,
                    isCompact: isCompact,
                    // Kleines Telefon, große Schrift, Tastatur offen: dann trägt
                    // das Feld die Frage selbst.
                    isCramped: free < _cramped * _textScale(context),
                    // Halb abgeschnittene Anstöße wären schlechter als keine.
                    hasPrompts:
                        keyboard == 0 ||
                        free - (hasPhotoRow ? _photoRow : 0) >=
                            _roomForPrompts * _textScale(context),
                    hasPhotoRow: hasPhotoRow,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Er wächst mit den ersten Sätzen und wartet dann in der Kopfzeile.
  Widget _balloon(StoryDraft draft, double width, double safeTop, double t) {
    final int sentences = math.min(
      3,
      _sentenceEnd.allMatches(draft.body).length,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: 66 + 6.0 * sentences),
      duration: creatorMotion(context),
      curve: creatorCurve,
      builder: (_, double full, _) {
        final CreatorBalloon balloon = CreatorBalloon(
          headSize: lerpDouble(full, 30, t)!,
          hasGround: t == 0,
        );
        final double top = lerpDouble(
          safeTop + CreatorWrite.groundBelowSafeArea - balloon.groundY,
          safeTop + CreatorTopBar.height / 2 - balloon.headY,
          t,
        )!;
        return Positioned(
          left: (width - balloon.size.width) / 2,
          top: top,
          child: ExcludeSemantics(
            // In der Kopfzeile hinge die Schnur in den Text.
            child: ClipRect(
              clipper: _AboveLine(
                t == 0
                    ? double.infinity
                    : balloon.headY + lerpDouble(balloon.groundY, 26, t)!,
              ),
              child: balloon,
            ),
          ),
        );
      },
    );
  }

  Iterable<String> get _others =>
      CreatorWrite.questions.where((String question) => question != _question);

  List<Widget> _bubbles(
    AppStrings strings,
    double width,
    double safeTop,
    double opacity,
  ) {
    final List<String> others = _others.toList();
    const double size = 100;
    // Bei 320 Punkten bleiben sie am Rand, sonst rücken sie an den Ballon.
    final double inset = math.max(12, width / 2 - 178);
    return <Widget>[
      for (final (int index, String question) in others.indexed)
        Positioned(
          left: index == 0 ? inset : null,
          right: index == 0 ? null : inset,
          top: safeTop + (index == 0 ? 70 : 56),
          child: Opacity(
            opacity: opacity,
            child: _Bubble(
              key: CreatorWrite.promptKey(question),
              label: strings.text(question),
              size: size,
              onTap: () => _ask(question),
            ),
          ),
        ),
    ];
  }

  Widget _page(
    AppStrings strings,
    FactColors colors,
    StoryDraft draft, {
    required bool isCompact,
    required bool isCramped,
    required bool hasPrompts,
    required bool hasPhotoRow,
  }) {
    final int missing = draft.missingLength;
    // Ist es ganz eng, gehört der Platz dem Text; der Satz kommt, sobald die
    // Tastatur zugeht.
    // Reicht der Text, steht an derselben Stelle, was nicht hineingehört
    // (P121, E-661).
    // Bei großer Schrift nähme er dem Text den Platz, dann steht er in der
    // Vorschau.
    final String? hint =
        isCramped || (missing == 0 && hasCreatorLargeText(context))
        ? null
        : missing == 0
        ? strings.text('creator.write.care')
        : draft.bodyLength == 0
        ? strings.text('creator.write.start')
        : strings.text('creator.write.missing');
    final Widget? hintLine = hint == null
        ? null
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: creatorHeadingMaxScale,
            child: KeepWordsWhole(
              child: Text(hint, style: creatorText(colors)),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!isCramped) ...<Widget>[
          AnimatedSwitcher(
            duration: creatorMotion(context, 180),
            layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
              alignment: AlignmentDirectional.topStart,
              children: <Widget>[...previous, ?current],
            ),
            child: SizedBox(
              key: ValueKey<String>(_question),
              width: double.infinity,
              child: Semantics(
                header: true,
                // Nach einem Anstoß steht hier eine andere Frage.
                liveRegion: true,
                child: CreatorHeadline(
                  strings.text(_question),
                  size: isCompact ? 21 : 27,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          // Fällt die Überschrift weg, bleibt das Feld dasselbe, samt Tastatur.
          key: const ValueKey<String>('text'),
          child: Semantics(
            label: strings.text(_question),
            child: TextField(
              key: CreatorWrite.bodyKey,
              controller: widget.controller,
              scrollController: _scroll,
              autofocus: !MediaQuery.accessibleNavigationOf(context),
              onChanged: (String text) {
                widget.onChanged(text);
                setState(() {});
              },
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              textCapitalization: TextCapitalization.sentences,
              style: _textStyle(colors),
              decoration: InputDecoration(
                hintText: strings.text(
                  isCramped ? _question : 'creator.write.placeholder',
                ),
                hintMaxLines: 4,
                hintStyle: _textStyle(colors).copyWith(color: colors.ink3Text),
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (isCompact && hasPrompts && !isCramped) _prompts(strings, colors),
        if (hasPhotoRow) const CreatorPhotoButtons(),
        Row(
          children: <Widget>[
            Expanded(
              child: switch (draft.revision?.note) {
                final String note when !isCramped => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ?hintLine,
                    TextButton(
                      key: CreatorWrite.noteKey,
                      onPressed: () => unawaited(_showNote(strings, note)),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.redText,
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        alignment: AlignmentDirectional.centerStart,
                        textStyle: FactTypography.emphasis.copyWith(
                          fontSize: 14,
                        ),
                      ),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: creatorHeadingMaxScale,
                        child: KeepWordsWhole(
                          child: Text(strings.text('creator.write.note')),
                        ),
                      ),
                    ),
                  ],
                ),
                _ => hintLine ?? const SizedBox.shrink(),
              },
            ),
            const SizedBox(width: 12),
            CreatorNextButton(
              key: CreatorWrite.nextKey,
              label: strings.text('creator.write.next'),
              onPressed: missing == 0 ? widget.onNext : null,
            ),
          ],
        ),
      ],
    );
  }

  /// Was die Redaktion zur ersten Fassung schrieb. Als eigenes Fenster: neben
  /// offener Tastatur wäre für mehr als eine Zeile kein Platz.
  Future<void> _showNote(AppStrings strings, String note) => showDialog<void>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      scrollable: true,
      title: KeepWordsWhole(child: Text(strings.text('creator.story.note'))),
      content: CreatorNote(child: Text(note)),
      actions: <Widget>[
        TextButton(
          onPressed: () => context.pop(),
          child: KeepWordsWhole(child: Text(strings.text('common.close'))),
        ),
      ],
    ),
  );

  /// Über die ganze Breite und umbrochen: ein Anstoß, den man erst wegwischen
  /// muss, um ihn zu lesen, stößt nichts an.
  Widget _prompts(AppStrings strings, FactColors colors) => Wrap(
    spacing: 8,
    // Einzeilig bringt jeder Knopf seinen Abstand mit, höher nicht mehr.
    runSpacing: hasCreatorLargeText(context) ? 8 : 0,
    children: <Widget>[
      for (final String question in _others)
        ActionChip(
          key: CreatorWrite.promptKey(question),
          onPressed: () => _ask(question),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          backgroundColor: colors.surface3,
          side: BorderSide.none,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          label: Text(strings.text(question), softWrap: true, maxLines: 3),
          labelStyle: FactTypography.heading.copyWith(
            fontSize: 14,
            color: colors.ink,
          ),
        ),
    ],
  );
}

/// Schneidet unterhalb einer Linie ab, zu den Seiten nicht.
class _AboveLine extends CustomClipper<Rect> {
  const _AboveLine(this.y);

  final double y;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -200,
    -200,
    size.width + 200,
    y.isFinite ? y : size.height + 200,
  );

  @override
  bool shouldReclip(_AboveLine old) => old.y != y;
}

/// Legt die Seite über die Karte: oben durchsichtig, zum Text hin zu.
class _Veil extends StatelessWidget {
  const _Veil({required this.top, required this.solid});

  final double top;
  final double solid;

  @override
  Widget build(BuildContext context) {
    final Color bg = context.factColors.bg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: top,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  bg.withValues(alpha: 0.12 + 0.88 * solid),
                  bg.withValues(alpha: 0.12 + 0.88 * solid),
                  bg,
                ],
                stops: const <double>[0, 0.45, 0.97],
              ),
            ),
          ),
        ),
        Expanded(child: ColoredBox(color: bg)),
      ],
    );
  }
}

/// Ein Anstoß als kleiner Ballon.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.label,
    required this.size,
    required this.onTap,
    super.key,
  });

  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      button: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Material(
            color: colors.surface3,
            shape: CircleBorder(side: BorderSide(color: colors.border2)),
            elevation: 3,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: size,
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Center(
                    child: KeepWordsWhole(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: FactTypography.heading.copyWith(
                          fontSize: 12.5,
                          height: 1.2,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1.5, height: 26, color: colors.border2),
        ],
      ),
    );
  }
}
