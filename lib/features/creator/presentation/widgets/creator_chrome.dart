/// Was alle Schritte des Creators teilen: runde Knöpfe, die Karte über der
/// Landkarte, die Schriften und die Kurve (P107).
library;

import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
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
      return KeepWordsWhole(
        child: Text(text, textAlign: align, textScaler: wanted, style: style),
      );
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
  Widget build(BuildContext context) => KeepWordsWhole(
    child: Text(
      text,
      textScaler: MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: creatorHeadingMaxScale),
      style: FactTypography.heading.copyWith(
        fontSize: 13,
        height: 1.25,
        color: context.factColors.ink2,
      ),
    ),
  );
}

/// Ein Hinweis der Redaktion, um dessen `Text` herum. Bei großer Schrift bleiben
/// die Wörter ganz; bei normaler darf eine lange Adresse umbrechen, sonst
/// machte sie den ganzen Hinweis winzig.
class CreatorNote extends StatelessWidget {
  /// Erzeugt ihn.
  const CreatorNote({required this.child, super.key});

  /// Der `Text`.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 14
      ? KeepWordsWhole(child: child)
      : child;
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
    child: KeepWordsWhole(child: Text(label, textAlign: TextAlign.center)),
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
    this.onClose,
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

  /// Den Creator verlassen; der Entwurf bleibt. `null`, wo Zurück schon
  /// hinausführt.
  final VoidCallback? onClose;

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
          if (onClose case final VoidCallback onClose)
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

/// Ein kleines Schild auf der Landkarte.
class CreatorTag extends StatelessWidget {
  /// Erzeugt es.
  const CreatorTag(this.text, {super.key});

  /// Was darauf steht.
  final String text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: KeepWordsWhole(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: FactTypography.heading.copyWith(
              fontSize: 14,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Geschichte zum Lesen: [preview] wie auf der Fakt-Seite, darunter
/// [below], am unteren Rand fest [footer].
class CreatorReading extends StatefulWidget {
  /// Erzeugt sie.
  const CreatorReading({
    required this.preview,
    required this.below,
    required this.backLabel,
    required this.closeLabel,
    required this.onBack,
    this.onClose,
    this.footer,
    super.key,
  });

  /// Die Geschichte.
  final Widget preview;

  /// Was nicht auf der Fakt-Seite steht.
  final Widget below;

  /// Der Hauptknopf, `null` ohne.
  final Widget? footer;

  /// Siehe [CreatorTopBar].
  final String backLabel;

  /// Siehe [CreatorTopBar].
  final String closeLabel;

  /// Siehe [CreatorTopBar].
  final VoidCallback onBack;

  /// Siehe [CreatorTopBar].
  final VoidCallback? onClose;

  @override
  State<CreatorReading> createState() => _CreatorReadingState();
}

class _CreatorReadingState extends State<CreatorReading> {
  /// Ab hier liegt Text unter der Kopfzeile. Darüber steht nur das Titelbild.
  static const double _reading = 90;

  final ScrollController _scroll = ScrollController();
  bool _isReading = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final bool isReading = _scroll.offset > _reading;
      if (isReading != _isReading) {
        setState(() => _isReading = isReading);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: colors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Stack(
              children: <Widget>[
                SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      widget.preview,
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          4,
                          20,
                          24 + (widget.footer == null ? safe.bottom : 0),
                        ),
                        child: widget.below,
                      ),
                    ],
                  ),
                ),
                // Der Text läuft nicht unter Uhr und Akku durch.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: safe.top + CreatorTopBar.height + 12,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _isReading ? 1 : 0,
                      duration: creatorMotion(context, 160),
                      // Der Schleier hat die Farbe des Blatts, der Kopf
                      // darunter will helle Zeichen.
                      child: CreatorStatusBar(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                colors.bg,
                                colors.bg,
                                colors.bg.withValues(alpha: 0),
                              ],
                              stops: const <double>[0, 0.72, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: safe.top,
                  left: 0,
                  right: 0,
                  child: CreatorTopBar(
                    backLabel: widget.backLabel,
                    closeLabel: widget.closeLabel,
                    onBack: widget.onBack,
                    onClose: widget.onClose,
                  ),
                ),
              ],
            ),
          ),
          if (widget.footer case final Widget footer)
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.bg,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  math.max(safe.bottom, 12) + 8,
                ),
                child: footer,
              ),
            ),
        ],
      ),
    );
  }
}

/// Ein Halt vor der Geschichte: der Ballon, ein Satz und ein bis zwei Wege
/// weiter. Ohne [title] wird noch geladen.
class CreatorStop extends StatelessWidget {
  /// Erzeugt ihn.
  const CreatorStop({
    required this.balloon,
    required this.backLabel,
    required this.onBack,
    this.title,
    this.body,
    this.actions = const <Widget>[],
    super.key,
  });

  /// Der Ballon darüber, reine Zierde.
  final Widget balloon;

  /// Die Überschrift.
  final String? title;

  /// Der Satz darunter.
  final String? body;

  /// Die Knöpfe am unteren Rand.
  final List<Widget> actions;

  /// Name des Zurück-Knopfs.
  final String backLabel;

  /// Verlassen.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: CreatorRoundButton(
                  key: CreatorTopBar.backKey,
                  icon: Icons.arrow_back_ios_new,
                  label: backLabel,
                  onPressed: onBack,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(child: ExcludeSemantics(child: balloon)),
                      SizedBox(height: isCreatorTight(context) ? 10 : 20),
                      if (title case final String title)
                        CreatorHeadline(
                          title,
                          size: 26,
                          align: TextAlign.center,
                        )
                      else
                        const Center(child: CircularProgressIndicator()),
                      if (body case final String body) ...<Widget>[
                        const SizedBox(height: 10),
                        KeepWordsWhole(
                          child: Text(
                            body,
                            textAlign: TextAlign.center,
                            style: creatorText(colors, 16),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // Fest am unteren Rand: bei großer Schrift läge er sonst unter dem
            // Bild, und niemand sähe, dass man scrollen kann.
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: actions,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
