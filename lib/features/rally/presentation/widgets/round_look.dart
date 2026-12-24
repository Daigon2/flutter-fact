/// Die gemeinsamen Bausteine der Seiten vor dem Spiel: einrichten, beitreten,
/// Warteraum.
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Fließtext auf diesen Seiten.
TextStyle roundText(FactColors colors, {double size = 14, Color? color}) =>
    FactTypography.bodyText.copyWith(
      fontSize: size,
      height: 1.45,
      color: color ?? colors.ink2,
    );

/// Eine Überschrift.
TextStyle roundHeading(FactColors colors, double size, {Color? color}) =>
    FactTypography.emphasis.copyWith(
      fontSize: size,
      height: 1.15,
      letterSpacing: FactTypography.displayTracking(size),
      color: color ?? colors.ink,
    );

/// Kopf, scrollender Inhalt und, wenn es einen gibt, der Knopf darunter.
class RoundPageFrame extends StatelessWidget {
  /// Erzeugt den Rahmen.
  const RoundPageFrame({
    required this.title,
    required this.backLabel,
    required this.onBack,
    required this.children,
    this.footer = const <Widget>[],
    super.key,
  });

  /// Der Titel im Kopf.
  final String title;

  /// Beschriftung des Knopfs daneben.
  final String backLabel;

  /// Zurück.
  final VoidCallback onBack;

  /// Die Blöcke, mit Abstand untereinander.
  final List<Widget> children;

  /// Bleibt am unteren Rand stehen. Bei großer Schrift oder auf einem flachen
  /// Bildschirm steht es am Ende des Inhalts, sonst sähe man von dem nichts.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final double below = MediaQuery.paddingOf(context).bottom;
    final bool isPinned =
        footer.isNotEmpty &&
        MediaQuery.textScalerOf(context).scale(10) <= 15 &&
        MediaQuery.sizeOf(context).height >= 480;
    Widget narrow(double spacing, List<Widget> blocks) => Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing,
          children: blocks,
        ),
      ),
    );
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(title: title, backLabel: backLabel, onClose: onBack),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  28 + (isPinned ? 0 : below),
                ),
                child: narrow(18, <Widget>[
                  ...children,
                  if (!isPinned) ...footer,
                ]),
              ),
            ),
            if (isPinned)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 10 + below),
                  child: narrow(2, footer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Eine Frage und darunter, womit man sie beantwortet.
class RoundQuestionBlock extends StatelessWidget {
  /// Erzeugt den Block.
  const RoundQuestionBlock({
    required this.question,
    required this.child,
    super.key,
  });

  /// Die Frage.
  final String question;

  /// Die Antworten.
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: <Widget>[
      Semantics(
        header: true,
        child: WholeWordText(
          question,
          style: roundHeading(context.factColors, 17),
        ),
      ),
      child,
    ],
  );
}

/// Eine Karte auf dem Seitengrund.
class RoundCard extends StatelessWidget {
  /// Erzeugt eine Karte.
  const RoundCard({
    required this.child,
    this.isAccent = false,
    this.padding = const EdgeInsets.all(18),
    super.key,
  });

  /// Der Inhalt.
  final Widget child;

  /// Mit rotem Rand und Kante, für das Wichtigste auf der Seite.
  final bool isAccent;

  /// Innenabstand.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        border: Border.all(
          color: isAccent ? colors.red : colors.border,
          width: isAccent ? 2 : 1.5,
        ),
        boxShadow: <BoxShadow>[
          if (isAccent)
            BoxShadow(color: colors.red, offset: const Offset(0, 4))
          else
            const BoxShadow(
              color: Color.fromRGBO(140, 100, 40, 0.06),
              offset: Offset(0, 2),
            ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Die kleine Zeile über einer Überschrift.
class RoundKicker extends StatelessWidget {
  /// Erzeugt die Zeile.
  const RoundKicker(this.text, {this.color, super.key});

  /// Der Text.
  final String text;

  /// Die Farbe, sonst Rot.
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: FactTypography.heading.copyWith(
      fontSize: 13,
      height: 1.25,
      color: color ?? context.factColors.redText,
    ),
  );
}

/// Wie ernst ein [RoundNotice] ist.
enum RoundTone {
  /// Zur Kenntnis.
  calm,

  /// Gut zu wissen, bevor es losgeht.
  gold,

  /// Etwas geht gerade nicht.
  warning,
}

/// Ein Hinweis mit Sinnbild.
class RoundNotice extends StatelessWidget {
  /// Erzeugt den Hinweis.
  const RoundNotice({
    required this.text,
    this.symbol,
    this.title,
    this.tone = RoundTone.calm,
    this.isLive = false,
    this.child,
    super.key,
  });

  /// Das Sinnbild. Der Vorleser übergeht es.
  final AppSymbol? symbol;

  /// Die Zeile darüber.
  final String? title;

  /// Der Satz.
  final String text;

  /// Wie ernst.
  final RoundTone tone;

  /// Liest der Vorleser ihn vor, sobald er erscheint?
  final bool isLive;

  /// Ein Knopf darunter.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final (Color ground, Color border) = switch (tone) {
      RoundTone.calm => (colors.surface, colors.border),
      RoundTone.gold => (colors.goldSoft, colors.gold.withValues(alpha: 0.45)),
      RoundTone.warning => (colors.redSoft, colors.red.withValues(alpha: 0.35)),
    };
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 20;
    final Widget words = Semantics(
      liveRegion: isLive,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 3,
        children: <Widget>[
          if (title case final String title)
            WholeWordText(title, style: roundHeading(colors, 15)),
          WholeWordText(text, style: roundText(colors, color: colors.ink)),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ground,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: <Widget>[
            // Bei großer Schrift nähme das Sinnbild dem Text die halbe Breite.
            if (isLarge)
              words
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: <Widget>[
                  if (symbol case final AppSymbol symbol)
                    TonedSymbol(symbol, size: 24),
                  Expanded(child: words),
                ],
              ),
            ?child,
          ],
        ),
      ),
    );
  }
}

/// Ein Knopf zweiter Ordnung mit Rand.
class RoundQuietButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const RoundQuietButton({
    required this.label,
    required this.onPressed,
    this.symbol,
    this.color,
    this.borderColor,
    this.ground,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// `null` sperrt ihn.
  final VoidCallback? onPressed;

  /// Ein Zeichen davor.
  final AppSymbol? symbol;

  /// Schriftfarbe.
  final Color? color;

  /// Randfarbe.
  final Color? borderColor;

  /// Die Fläche. Ohne Angabe durchsichtig.
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color ink = (color ?? colors.ink).withValues(
      alpha: onPressed == null ? 0.5 : null,
    );
    final TextStyle style = FactTypography.emphasis.copyWith(
      fontSize: 14.5,
      color: ink,
    );
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: ground,
        disabledForegroundColor: ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        side: BorderSide(color: borderColor ?? colors.border2, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      child: switch (symbol) {
        null => WholeWordText(label, textAlign: TextAlign.center, style: style),
        final AppSymbol symbol => SymbolText(
          label,
          symbol: symbol,
          textAlign: TextAlign.center,
          style: style,
        ),
      },
    );
  }
}

/// Der eine große Knopf der Seite. Gesperrt ist er blass.
class RoundMainButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const RoundMainButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// `null` sperrt ihn.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    // Platz für die Kante unter dem Knopf.
    padding: const EdgeInsets.only(bottom: 5),
    child: PrimaryButton(
      label: label,
      fontSize: 18,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      onPressed: onPressed,
    ),
  );
}

/// Eine von mehreren Möglichkeiten, mit Sinnbild und Erklärung.
class RoundOption extends StatelessWidget {
  /// Erzeugt die Karte.
  const RoundOption({
    required this.symbol,
    required this.title,
    required this.text,
    required this.isSelected,
    required this.onSelect,
    super.key,
  });

  /// Das Sinnbild.
  final AppSymbol symbol;

  /// Worum es geht.
  final String title;

  /// Was das heißt.
  final String text;

  /// Gewählt?
  final bool isSelected;

  /// Wählt sie.
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 15;
    final Widget tile = ExcludeSemantics(
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? colors.surface : colors.surface2,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(color: colors.border2),
        ),
        child: TonedSymbol(symbol, size: 28),
      ),
    );
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: <Widget>[
        WholeWordText(title, style: roundHeading(colors, 16)),
        WholeWordText(text, style: roundText(colors, size: 13.5)),
      ],
    );
    return RoundPick(
      isSelected: isSelected,
      onSelect: onSelect,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: isLarge
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: <Widget>[tile, words],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: <Widget>[
                  tile,
                  Expanded(child: words),
                ],
              ),
      ),
    );
  }
}

/// Fläche, Rand und Ansage einer Möglichkeit.
class RoundPick extends StatelessWidget {
  /// Erzeugt die Fläche.
  const RoundPick({
    required this.isSelected,
    required this.onSelect,
    required this.child,
    super.key,
  });

  /// Gewählt?
  final bool isSelected;

  /// Wählt sie.
  final VoidCallback onSelect;

  /// Was darauf steht.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: isSelected,
        child: TapArea(
          behavior: HitTestBehavior.opaque,
          onTap: onSelect,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              color: isSelected
                  ? Color.alphaBlend(colors.redSoft, colors.surface)
                  : colors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              border: Border.all(
                color: isSelected ? colors.red : colors.border,
                width: 2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: isSelected
                      ? colors.red
                      : const Color.fromRGBO(140, 100, 40, 0.06),
                  offset: Offset(0, isSelected ? 3 : 2),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Das Namensfeld mit dem Vorschlag darunter.
class RoundNameField extends StatefulWidget {
  /// Erzeugt das Feld.
  const RoundNameField({
    required this.value,
    required this.label,
    required this.hint,
    required this.placeholder,
    required this.onChanged,
    required this.onDone,
    this.error,
    this.suggestion,
    this.suggestionLabel,
    super.key,
  });

  /// Das Eingabefeld.
  static const Key inputKey = Key('round-name');

  /// „Bist du Lea?“.
  static const Key suggestionKey = Key('round-name-suggestion');

  /// Der Name.
  final String value;

  /// Über dem Feld.
  final String label;

  /// Unter dem Feld, solange nichts zu beanstanden ist.
  final String hint;

  /// Im leeren Feld.
  final String placeholder;

  /// Was nicht stimmt.
  final String? error;

  /// Ein Name zum Antippen. Er steht nie von selbst im Feld: Den sehen andere.
  final String? suggestion;

  /// Seine Beschriftung.
  final String? suggestionLabel;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  /// „Fertig“ auf der Tastatur.
  final VoidCallback onDone;

  @override
  State<RoundNameField> createState() => _RoundNameFieldState();
}

class _RoundNameFieldState extends State<RoundNameField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(RoundNameField old) {
    super.didUpdateWidget(old);
    if (widget.value != _text.text) {
      _text.text = widget.value;
    }
    if (widget.error != null && old.error == null) {
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _take(String name) {
    _text.text = name;
    _focus.unfocus();
    widget.onChanged(name);
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String? error = widget.error;
    final String? suggestion = widget.suggestion;
    OutlineInputBorder border(Color color, [double width = 1.5]) =>
        OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: color, width: width),
        );
    return RoundQuestionBlock(
      question: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          Semantics(
            label: widget.label,
            // Bei doppelter Schrift passt „Vorname“ gerade noch ins Feld.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 2,
              child: TextField(
                key: RoundNameField.inputKey,
                controller: _text,
                focusNode: _focus,
                onChanged: widget.onChanged,
                onSubmitted: (_) => widget.onDone(),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                style: FactTypography.heading.copyWith(
                  fontSize: 18,
                  color: colors.ink,
                ),
                decoration: InputDecoration(
                  hintText: widget.placeholder,
                  hintStyle: FactTypography.heading.copyWith(
                    fontSize: 18,
                    color: colors.ink3Text,
                  ),
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  enabledBorder: border(
                    error == null ? colors.border2 : colors.red,
                  ),
                  focusedBorder: border(colors.red, 2),
                ),
              ),
            ),
          ),
          Semantics(
            liveRegion: error != null,
            child: WholeWordText(
              error ?? widget.hint,
              style: roundText(
                colors,
                size: 13,
                color: error == null ? colors.ink2 : colors.redText,
              ),
            ),
          ),
          if (suggestion != null && widget.value.trim().isEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: RoundQuietButton(
                key: RoundNameField.suggestionKey,
                label: widget.suggestionLabel ?? suggestion,
                onPressed: () => _take(suggestion),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fragt nach, bevor etwas nicht mehr zurückzunehmen ist.
Future<bool> confirmRound(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        scrollable: true,
        title: KeepWordsWhole(child: Text(title)),
        content: KeepWordsWhole(child: Text(body)),
        actions: <Widget>[
          TextButton(
            onPressed: () => context.pop(false),
            child: KeepWordsWhole(child: Text(cancel)),
          ),
          TextButton(
            key: confirmRoundKey,
            onPressed: () => context.pop(true),
            child: KeepWordsWhole(child: Text(confirm)),
          ),
        ],
      ),
    ) ??
    false;

/// Das Ja in [confirmRound].
const Key confirmRoundKey = Key('round-confirm');

/// Kurze Angaben als Schildchen, etwa „60 Minuten“ und „6 Stationen“.
class RoundFacts extends StatelessWidget {
  /// Erzeugt die Schildchen.
  const RoundFacts(this.facts, {super.key});

  /// Die Angaben.
  final List<String> facts;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final String fact in facts)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              border: Border.all(color: colors.border2),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: WholeWordText(
                fact,
                style: FactTypography.heading.copyWith(
                  fontSize: 13.5,
                  height: 1.25,
                  color: colors.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
