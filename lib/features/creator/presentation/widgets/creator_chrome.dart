/// Was alle Schritte des Creators teilen: runde Knöpfe, die Karte über der
/// Landkarte, die Schriften und die Kurve (P107).
library;

import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Schnell los, weich an: für alles, was hereinkommt oder umzieht.
const Curve creatorCurve = Cubic(0.23, 1, 0.32, 1);

/// So lange dauert ein Umzug, 0 bei „Bewegung reduzieren“.
Duration creatorMotion(BuildContext context, [int milliseconds = 260]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// Ab dieser Schriftgröße gilt die knappe Anordnung.
const double creatorLargeText = 1.3;

/// Ob die Schrift so groß ist, dass Zierde dem Text weicht.
bool hasCreatorLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > creatorLargeText * 10;

/// Ob neben dem Ballon wenig Platz für eine Karte bleibt: große Schrift oder ein
/// kurzes Telefon.
bool isCreatorTight(BuildContext context) =>
    hasCreatorLargeText(context) || MediaQuery.sizeOf(context).height < 640;

/// Die Farbe der schwebenden Flächen. Die Landkarte darf nicht durchscheinen,
/// sonst liest man ihre Namen in der Schrift.
BoxDecoration creatorCard(FactColors colors) => BoxDecoration(
  color: colors.surface,
  borderRadius: const BorderRadius.all(Radius.circular(24)),
  border: Border.all(color: colors.border),
  boxShadow: const <BoxShadow>[
    BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8)),
  ],
);

/// Eine Frage oder ein Ortsname.
TextStyle creatorHeading(FactColors colors, double size) =>
    FactTypography.emphasis.copyWith(
      fontSize: size,
      height: 1.12,
      letterSpacing: FactTypography.displayTracking(size),
      color: colors.ink,
    );

/// So weit wächst eine Überschrift höchstens mit. Sie ist schon groß; doppelt so
/// groß füllte sie auf einem kleinen Telefon das halbe Bild, und der Text
/// darunter, der voll mitwächst, hätte keinen Platz.
const double creatorHeadingMaxScale = 1.4;

/// Eine Überschrift in [creatorHeading].
class CreatorHeadline extends StatelessWidget {
  /// Erzeugt sie.
  const CreatorHeadline(
    this.text, {
    required this.size,
    this.align,
    this.keepsWords = false,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Schriftgröße.
  final double size;

  /// Ausrichtung.
  final TextAlign? align;

  /// Ob er sich lieber verkleinert, als mitten im Wort zu brechen. Für Namen,
  /// deren Länge niemand vorher kennt. Kostet ein zusätzliches Messen beim
  /// Aufbau, deshalb nicht überall.
  final bool keepsWords;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = creatorHeading(context.factColors, size);
    final TextScaler wanted = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: creatorHeadingMaxScale);
    if (!keepsWords) {
      return Text(text, textAlign: align, textScaler: wanted, style: style);
    }
    return LayoutBuilder(
      builder: (context, constraints) => Text(
        text,
        textAlign: align,
        textScaler: _fitting(context, wanted, style, constraints.maxWidth),
        style: style,
      ),
    );
  }

  /// [wanted], aber nur so groß, dass das längste Wort in eine Zeile passt:
  /// „Reichenbachstraße“ bräche sonst mitten im Wort. Unter die Größe ohne
  /// Vergrößerung geht es dafür nicht.
  TextScaler _fitting(
    BuildContext context,
    TextScaler wanted,
    TextStyle style,
    double width,
  ) {
    final double scale = wanted.scale(size) / size;
    if (scale <= 1 || !width.isFinite) {
      return wanted;
    }
    double longest = 0;
    for (final String word in text.split(' ')) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: word,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: wanted,
        maxLines: 1,
      )..layout();
      longest = math.max(longest, painter.width);
      painter.dispose();
    }
    return longest <= width
        ? wanted
        // Ein Hauch weniger, damit Rundung das Wort nicht doch umbricht.
        : TextScaler.linear(math.max(1, scale * width / longest * 0.99));
  }
}

/// Die Frage des Schritts, klein über der Antwort.
class CreatorKicker extends StatelessWidget {
  /// Erzeugt sie.
  const CreatorKicker(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textScaler: MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: creatorHeadingMaxScale),
    style: FactTypography.heading.copyWith(
      fontSize: 13,
      height: 1.25,
      color: context.factColors.ink2,
    ),
  );
}

/// Der zweite Weg unter einem Hauptknopf, nur Schrift.
class CreatorQuietButton extends StatelessWidget {
  /// Erzeugt ihn.
  const CreatorQuietButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Was darauf steht.
  final String label;

  /// Was er tut.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: context.factColors.ink,
      minimumSize: const Size(48, 48),
      textStyle: FactTypography.emphasis.copyWith(fontSize: 15),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// „Weiter“ oder „Ansehen“ rechts über der Tastatur, blass solange noch etwas
/// fehlt.
class CreatorNextButton extends StatelessWidget {
  /// Erzeugt ihn.
  const CreatorNextButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Was darauf steht.
  final String label;

  /// Weiter, `null` solange etwas fehlt.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    // Platz für die Kante unter dem Knopf.
    padding: const EdgeInsets.only(bottom: 5),
    child: Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: PrimaryButton(
        label: label,
        onPressed: onPressed,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      ),
    ),
  );
}

/// Uhr und Akku in der Farbe, die auf Blatt und Karte dieses Modus lesbar ist.
///
/// Ausdrücklich, weil der Kopf der Vorschau in beiden Modi helle Zeichen
/// verlangt: ohne Gegenstück blieben sie nach dem Abschicken über der hellen
/// Karte stehen.
class CreatorStatusBar extends StatelessWidget {
  /// Gilt über [child].
  const CreatorStatusBar({required this.child, super.key});

  /// Was darunter liegt.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: child,
  );
}

/// Eine kleine Frage über einem Feld.
TextStyle creatorQuestion(FactColors colors) => FactTypography.heading.copyWith(
  fontSize: 16,
  height: 1.25,
  color: colors.ink2,
);

/// Fließtext.
TextStyle creatorText(FactColors colors, [double size = 14]) => FactTypography
    .bodyText
    .copyWith(fontSize: size, height: 1.45, color: colors.ink2);

/// Ein runder Knopf, 48 Punkte für den Finger.
class CreatorRoundButton extends StatelessWidget {
  /// Erzeugt ihn.
  const CreatorRoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isFlat = false,
    this.color,
    super.key,
  });

  /// Das Zeichen.
  final IconData icon;

  /// Der Name für Vorleser und langes Drücken.
  final String label;

  /// Was er tut.
  final VoidCallback onPressed;

  /// Ohne eigene Fläche, wenn er schon auf einer liegt.
  final bool isFlat;

  /// Farbe des Zeichens, sonst die der Schrift.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget glyph = Icon(icon, size: 22, color: color ?? colors.ink);
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: isFlat
          ? glyph
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surface,
                border: Border.all(color: colors.border),
              ),
              child: SizedBox.square(
                dimension: 42,
                child: Center(child: glyph),
              ),
            ),
    );
  }
}

/// Zurück links, Schließen rechts. Dazwischen liegt, was der Schritt zeigt.
class CreatorTopBar extends StatelessWidget {
  /// Erzeugt sie.
  const CreatorTopBar({
    required this.backLabel,
    required this.closeLabel,
    required this.onBack,
    required this.onClose,
    super.key,
  });

  /// „Zurück“.
  static const Key backKey = Key('creator-back');

  /// „Schließen“.
  static const Key closeKey = Key('creator-close');

  /// Höhe ohne Statusleiste.
  static const double height = 56;

  /// Name des Zurück-Knopfs.
  final String backLabel;

  /// Name des Schließen-Knopfs.
  final String closeLabel;

  /// Einen Schritt zurück.
  final VoidCallback onBack;

  /// Den Creator verlassen; der Entwurf bleibt.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          CreatorRoundButton(
            key: backKey,
            icon: Icons.arrow_back_ios_new,
            label: backLabel,
            onPressed: onBack,
          ),
          CreatorRoundButton(
            key: closeKey,
            icon: Icons.close,
            label: closeLabel,
            onPressed: onClose,
          ),
        ],
      ),
    ),
  );
}
