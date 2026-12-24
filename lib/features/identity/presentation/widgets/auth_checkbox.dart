import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Ein Kästchen mit Beschriftung,
/// `02_Frontend/app/screen-auth.jsx:133-148` (`AuthCheckbox`).
///
/// Der ganze Bereich ist antippbar, nicht nur das Kästchen: die Quelle setzt
/// `onClick` auf den umschließenden `<div>`.
///
/// Geteilter Baustein für Anmeldung und Registrierung (dort für die
/// Einwilligung und seit P90 für das Mindestalter).
class AuthCheckbox extends StatelessWidget {
  /// Erzeugt das Kästchen.
  const AuthCheckbox({
    required this.checked,
    required this.label,
    required this.onChanged,
    this.labelSpans,
    this.link,
    super.key,
  });

  /// Kantenlänge des Kästchens, `width/height: 24`.
  static const double boxSize = 24;

  /// `borderRadius: 7`.
  static const double cornerRadius = 7;

  /// `border: 2px solid`.
  static const double borderWidth = 2;

  /// `gap: 12` zwischen Kästchen und Beschriftung.
  static const double gap = 12;

  /// Kleinste Höhe der Zeile, 48 statt der 44 der Quelle (J46).
  static const double minRowHeight = 48;

  /// `padding: '4px 0'`.
  static const double verticalPadding = 4;

  /// `transition: all 0.15s` am Kästchen.
  static const Duration checkDuration = Duration(milliseconds: 150);

  /// Kantenlänge des Häkchens, `width/height: 14`.
  static const double checkSize = 14;

  /// `fontSize: 14` der Beschriftung.
  static const double labelFontSize = 14;

  /// `lineHeight: 1.45` der Beschriftung.
  static const double labelLineHeight = 1.45;

  /// Ob das Kästchen gesetzt ist.
  final bool checked;

  /// Die Beschriftung rechts.
  ///
  /// Auch dann gesetzt, wenn [labelSpans] gezeichnet wird: dann ist es die
  /// Fassung für Screenreader.
  final String label;

  /// Eine ausgezeichnete Beschriftung, wenn [label] nicht genügt.
  ///
  /// Genau ein Aufrufer: die Einwilligung der Registrierung setzt
  /// "Nutzungsbedingungen" und "Datenschutzerklärung" rot und fett
  /// (`screen-auth.jsx:782-784`).
  ///
  /// Die PWA vom 25.10.2026 setzt dort einen echten Link
  /// (`AuthPrivacyLink`, `screen-auth.jsx:191-199`), der mit
  /// `stopPropagation` das Kästchen nicht kippt. Dieser Kommentar sagte bis
  /// P72 das Gegenteil, nach einem älteren Stand der Quelle (E-206). Die
  /// Registrierung trägt dafür einen `TapGestureRecognizer` in ihrem Span; der
  /// Erkenner gehört dem Aufrufer, der ihn anlegt und freigibt. Dieses Widget
  /// ist zustandslos und reicht die Spans nur durch.
  final List<InlineSpan>? labelSpans;

  /// Ein Link in der Beschriftung, für den Screenreader.
  ///
  /// Die Semantik dieses Widgets schließt die Kinder aus, damit es als ein
  /// Kontrollkästchen angesagt wird. Ein Erkenner in [labelSpans] ist für einen
  /// Screenreader damit unerreichbar. Hier wird er zu einer eigenen Aktion
  /// namens [link].label, die [link].onTap auslöst (P72).
  final ({String label, VoidCallback onTap})? link;

  /// Wird beim Tippen aufgerufen. Die Quelle übergibt keinen neuen Wert, der
  /// Aufrufer kippt ihn selbst; hier genauso, damit der Zustand beim Besitzer
  /// bleibt.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    return Semantics(
      checked: checked,
      // Sonst nimmt `excludeSemantics` dem Vorleser den Tipp, und niemand
      // stimmte den Bedingungen zu (P121, E-566).
      onTap: onChanged,
      // Kein `button: true`: für einen Screenreader ist das ein Kontrollkästchen
      // und keine Aktion. Die Quelle sagt beides nicht, sie benutzt ein `<div>`
      // mit `onClick`; damit ist der Zustand dort gar nicht ansagbar.
      container: true,
      excludeSemantics: true,
      label: label,
      customSemanticsActions: switch (link) {
        (:final String label, :final VoidCallback onTap) =>
          <CustomSemanticsAction, VoidCallback>{
            CustomSemanticsAction(label: label): onTap,
          },
        null => null,
      },
      child: TapArea(
        // Ohne das ist die Lücke zwischen Kästchen und Text nicht antippbar.
        behavior: HitTestBehavior.opaque,
        onTap: onChanged,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minRowHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: verticalPadding),
            child: Row(
              children: <Widget>[
                _box(colors, isStill: MediaQuery.disableAnimationsOf(context)),
                const SizedBox(width: gap),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _label(context, colors, constraints.maxWidth),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, FactColors colors, double maxWidth) {
    final base = FactTypography.bodyText.copyWith(
      fontSize: labelFontSize,
      color: colors.ink2,
      height: labelLineHeight,
    );
    // Gemessen im fetten Schnitt des Links, dem breitesten in der Zeile.
    final style = base.copyWith(
      fontSize: keepingWordsWhole(
        context,
        label,
        base.copyWith(fontWeight: FontWeight.w700),
        maxWidth: maxWidth,
      ).fontSize,
    );
    if (labelSpans case final List<InlineSpan> spans) {
      return Text.rich(TextSpan(children: spans), style: style);
    }
    return WholeWordText(label, style: style);
  }

  Widget _box(FactColors colors, {required bool isStill}) {
    return AnimatedContainer(
      duration: isStill ? Duration.zero : checkDuration,
      curve: Curves.ease,
      width: boxSize,
      height: boxSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // Durchsichtiges Rot statt nichts, sonst liefe der Übergang über Grau.
        color: checked ? colors.red : colors.red.withValues(alpha: 0),
        borderRadius: const BorderRadius.all(Radius.circular(cornerRadius)),
        border: Border.fromBorderSide(
          BorderSide(
            color: checked ? colors.red : colors.ink3Text,
            width: borderWidth,
          ),
        ),
        // `boxShadow: '0 2px 0 #A82508'`, also `--red-dk`.
        boxShadow: checked
            ? <BoxShadow>[
                BoxShadow(color: colors.redDark, offset: const Offset(0, 2)),
              ]
            : const <BoxShadow>[],
      ),
      // Pfaddaten unverändert aus der Quelle, siehe die Begründung in
      // `app/shell/shell_tab_icon.dart`.
      child: checked
          ? SvgPicture.string(
              '<svg width="12" height="12" viewBox="0 0 12 12" fill="none">'
              '<path d="M2.5 6.5l2.5 2.5L9.5 3.5" stroke="#fff" '
              'stroke-width="2" stroke-linecap="round" '
              'stroke-linejoin="round"/></svg>',
              width: checkSize,
              height: checkSize,
            )
          : null,
    );
  }
}
