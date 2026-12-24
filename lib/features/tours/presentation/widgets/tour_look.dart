/// Die gemeinsamen Teile der Rundgang-Blätter.
library;

import 'dart:math' as math;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Ob die Schrift so groß ist, dass Nebeneinander nicht mehr geht.
bool hasTourLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 14;

/// Fließtext der Blätter.
TextStyle tourText(FactColors colors, {double size = 14}) => FactTypography
    .bodyText
    .copyWith(fontSize: size, height: 1.4, color: colors.ink2);

/// Eine Überschrift in den Blättern.
TextStyle tourHeading(FactColors colors, {double size = 15}) => FactTypography
    .heading
    .copyWith(fontSize: size, height: 1.25, color: colors.ink);

/// Das Blatt am unteren Rand der Karte.
///
/// Bei großer Schrift rollt auch der Fuß mit, sonst bliebe für den Inhalt
/// nichts übrig (B12).
class TourSheet extends StatelessWidget {
  /// Erzeugt das Blatt.
  const TourSheet({
    required this.header,
    required this.body,
    required this.footer,
    required this.maxHeightShare,
    this.scroll,
    this.onDragDown,
    this.onDragUp,
    super.key,
  });

  /// Titelzeile, bleibt stehen.
  final Widget header;

  /// Rollt.
  final List<Widget> body;

  /// Bleibt unten stehen, solange Platz ist.
  final List<Widget> footer;

  /// Wie viel vom Schirm das Blatt höchstens nimmt.
  final double maxHeightShare;

  /// Rollt den Inhalt.
  final ScrollController? scroll;

  /// Das Blatt wurde nach unten gezogen.
  final VoidCallback? onDragDown;

  /// Das Blatt wurde nach oben gezogen.
  final VoidCallback? onDragUp;

  static const double _side = 18;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final MediaQueryData media = MediaQuery.of(context);
    final bool isLarge = hasTourLargeText(context);
    final double share = isLarge ? 0.86 : maxHeightShare;
    // Die Tastatur steht über der Leiste und schluckt deren Rand.
    final double under = math.max(
      media.padding.bottom,
      media.viewInsets.bottom,
    );
    final double space =
        media.size.height - media.padding.top - media.viewInsets.bottom - 12;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: math.min(space, media.size.height * share + under),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: colors.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x33000000),
              offset: Offset(0, -6),
              blurRadius: 26,
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragEnd: (DragEndDetails details) {
                  final double speed = details.primaryVelocity ?? 0;
                  if (speed > 60) {
                    onDragDown?.call();
                  } else if (speed < -60) {
                    onDragUp?.call();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_side, 9, 8, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceEdge,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const SizedBox(width: 44, height: 5),
                        ),
                      ),
                      const SizedBox(height: 4),
                      header,
                    ],
                  ),
                ),
              ),
              if (body.isNotEmpty || isLarge)
                Flexible(
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(
                      _side,
                      4,
                      _side,
                      isLarge ? under + 16 : 14,
                    ),
                    // Eigene Fläche: die Kacheln malten sonst auf die des
                    // Blatts und schienen unter dem Knopf durch.
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          ...body,
                          if (isLarge && footer.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 16),
                            ...footer,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (!isLarge)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    _side,
                    footer.isEmpty ? 0 : 8,
                    _side,
                    under + (footer.isEmpty ? 0 : 16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: footer,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Die Titelzeile eines Blatts mit dem X.
class TourSheetTitle extends StatelessWidget {
  /// Erzeugt die Zeile.
  const TourSheetTitle({
    required this.title,
    required this.closeLabel,
    required this.onClose,
    this.back,
    super.key,
  });

  /// Der Titel.
  final String title;

  /// Was das X vorliest.
  final String closeLabel;

  /// Das X.
  final VoidCallback onClose;

  /// Ein Knopf vor dem Titel.
  final Widget? back;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      ?back,
      Expanded(
        child: Semantics(
          header: true,
          child: WholeWordText(
            title,
            style: FactTypography.emphasis.copyWith(
              fontSize: 19,
              height: 1.2,
              color: context.factColors.ink,
            ),
          ),
        ),
      ),
      TourRoundButton(icon: Icons.close, label: closeLabel, onPressed: onClose),
    ],
  );
}

/// Ein runder Knopf mit Zeichen, 48 Pixel zum Treffen.
class TourRoundButton extends StatelessWidget {
  /// Erzeugt ihn. [onPressed] `null` sperrt.
  const TourRoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Das Zeichen.
  final IconData icon;

  /// Was er vorliest.
  final String label;

  /// Der Tipp.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      icon: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.surface2,
          border: Border.all(color: colors.border),
        ),
        child: SizedBox.square(
          dimension: 40,
          child: Icon(
            icon,
            size: 20,
            color: onPressed == null ? colors.ink3 : colors.ink,
          ),
        ),
      ),
    );
  }
}

/// Eine Wahl unter mehreren: Zeit, Thema, Art des Startpunkts.
class TourChoice extends StatelessWidget {
  /// Erzeugt sie.
  const TourChoice({
    required this.label,
    required this.isChosen,
    required this.onTap,
    this.spoken,
    super.key,
  });

  /// Die Aufschrift.
  final String label;

  /// Was vorgelesen wird, wenn die Aufschrift allein zu knapp ist.
  final String? spoken;

  /// Ob sie gewählt ist.
  final bool isChosen;

  /// Der Tipp.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      button: true,
      selected: isChosen,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isChosen ? colors.redFill : colors.surface2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isChosen ? colors.redFill : colors.border2,
              ),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                semanticsLabel: spoken,
                textAlign: TextAlign.center,
                style: FactTypography.heading.copyWith(
                  fontSize: 14,
                  color: isChosen ? Colors.white : colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ein leiser Knopf unter oder neben dem roten.
class TourQuietButton extends StatelessWidget {
  /// Erzeugt ihn.
  const TourQuietButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// Die Aufschrift.
  final String label;

  /// Der Tipp.
  final VoidCallback? onPressed;

  /// Die Schrift.
  static final TextStyle style = FactTypography.heading.copyWith(fontSize: 14);

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        side: BorderSide(color: colors.border2),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        textStyle: style,
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Zwei Knöpfe nebeneinander, solange jedes Wort ganz hineinpasst, sonst
/// untereinander.
class TourButtonPair extends StatelessWidget {
  /// Erzeugt das Paar.
  const TourButtonPair({
    required this.labels,
    required this.children,
    super.key,
  });

  /// Die Aufschriften, zum Messen.
  final List<String> labels;

  /// Die Knöpfe.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      const double gap = 8;
      final double half = (constraints.maxWidth - gap) / 2;
      final bool sideBySide = labels.every(
        (String label) =>
            longestWordWidth(context, label, TourQuietButton.style) + 34 <=
            half,
      );
      return sideBySide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: <Widget>[
                  for (final Widget child in children) Expanded(child: child),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: children,
            );
    },
  );
}

/// Ein abgesetzter Satz, der vorgelesen wird, sobald er erscheint.
class TourNotice extends StatelessWidget {
  /// Erzeugt ihn.
  const TourNotice({required this.text, this.children, super.key});

  /// Der Satz.
  final String text;

  /// Was man daraufhin tun kann.
  final List<Widget>? children;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.redSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: <Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: FactTypography.bodyEmphasis.copyWith(
                  fontSize: 14,
                  height: 1.4,
                  color: colors.ink,
                ),
              ),
            ),
            ...?children,
          ],
        ),
      ),
    );
  }
}
