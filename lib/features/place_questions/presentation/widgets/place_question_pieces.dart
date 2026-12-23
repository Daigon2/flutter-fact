/// Kleine Bausteine der Ortsfragen (P130a).
library;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:flutter/material.dart';

/// Ein leiser Textknopf mit voller Tippfläche.
class PlaceTextButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PlaceTextButton({
    required this.label,
    required this.onPressed,
    this.isStrong = false,
    this.icon,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// `null` sperrt ihn.
  final VoidCallback? onPressed;

  /// Rot statt grau.
  final bool isStrong;

  /// Ein Symbol davor.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: isStrong ? colors.redText : colors.ink2,
        minimumSize: const Size(48, 48),
        // Bündig mit dem Text darüber.
        padding: EdgeInsets.zero,
        alignment: AlignmentDirectional.centerStart,
        textStyle: FactTypography.heading.copyWith(fontSize: 14),
      ),
      icon: icon == null ? null : Icon(icon, size: 18),
      label: WholeWordText(label, style: const TextStyle(fontSize: 14)),
    );
  }
}

/// Der rote Knopf, dessen Wort auch bei sehr großer Schrift ganz bleibt.
class PlacePrimaryButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const PlacePrimaryButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// `null` sperrt ihn.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) =>
        PrimaryButton(
          label: label,
          onPressed: onPressed,
          fontSize: keepingWordsWhole(
            context,
            label,
            FactTypography.emphasis.copyWith(fontSize: 16),
            // Der Innenabstand von `PrimaryButton`, zweimal 22.
            maxWidth: constraints.maxWidth - 44,
          ).fontSize!,
        ),
  );
}

/// Ein Satz, der von selbst erscheint und deshalb angesagt wird.
class PlaceNotice extends StatelessWidget {
  /// Erzeugt den Satz.
  const PlaceNotice(this.text, {this.isProblem = false, super.key});

  /// Der Satz.
  final String text;

  /// Rot statt grau.
  final bool isProblem;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: WholeWordText(
      text,
      style: FactTypography.bodyText.copyWith(
        fontSize: 14,
        height: 1.45,
        color: isProblem ? context.factColors.redText : context.factColors.ink2,
      ),
    ),
  );
}

/// Der Kasten um Einwilligung und Gasthinweis.
class PlaceBox extends StatelessWidget {
  /// Erzeugt den Kasten.
  const PlaceBox({required this.children, super.key});

  /// Der Inhalt, untereinander.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: context.factColors.surface2,
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      border: Border.all(color: context.factColors.border2, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

/// Der Text zur Einwilligung, in der Karte und in den Einstellungen derselbe.
/// Er gilt für `knownConsentVersion`; wer ihn ändert, zählt sie hoch.
const String placeConsentTextKey = 'placeQuestions.consent';
