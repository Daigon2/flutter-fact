import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';

/// Der rote Hinweis rechts in einer [AuthLabel], `hint` und `hintOnClick` in
/// `screen-auth.jsx:58-76`. Einziger Aufrufer: „Vergessen?“ (P74).
class AuthLabelAction {
  /// Erzeugt den Hinweis. Ohne [onPressed] ist er reiner Text, wie in der
  /// Quelle während des Sendens.
  const AuthLabelAction({required this.text, this.onPressed});

  /// Der Text, etwa `login.forgot`.
  final String text;

  /// Was ein Tipp tut, oder `null` für reinen Text.
  final VoidCallback? onPressed;
}

/// Die Beschriftung über einem Eingabefeld,
/// `02_Frontend/app/screen-auth.jsx:58-76` (`AuthLabel`).
///
/// ## Der Hinweis rechts (P74)
///
/// Die Quelle kennt einen zweiten Inhalt in dieser Zeile: einen roten Hinweis,
/// entweder als Knopf (mit `hintOnClick`) oder als reiner Text (ohne). Benutzt
/// wird er an genau einer Stelle, für „Vergessen?“ am Passwortfeld der
/// Anmeldung (`screen-auth.jsx:624-625`), hier [action].
///
/// **Abweichung von der Quelle:** der Knopf ist dort `padding: 8px 0;
/// margin: -8px 0`, also etwa 33 Pixel hoch, ohne die Zeile zu verschieben.
/// Hier misst er [AuthField.minTapSize] (J46), und in Flutter nimmt nur ein
/// Knopf einen Tipp an, der auch so viel Platz belegt. Die Zeile wird deshalb
/// 48 Pixel hoch; Beschriftung und Hinweis stehen unten in ihr, direkt über dem
/// Feld, der zusätzliche Raum liegt darüber.
class AuthLabel extends StatelessWidget {
  /// Erzeugt die Beschriftung.
  const AuthLabel({
    required this.text,
    this.suffix,
    this.action,
    this.namesField = false,
    super.key,
  });

  /// Ob das Feld darunter diesen Text schon als Namen trägt. Dann liest ein
  /// Vorleser ihn nicht zweimal (P121, E-621).
  final bool namesField;

  /// `fontSize: 14` des Hinweises.
  static const double actionFontSize = 14;

  /// Der Hinweis rechts, oder `null`.
  final AuthLabelAction? action;

  /// `fontSize: 11`.
  static const double fontSize = 11;

  /// `marginBottom: 6`.
  static const double bottomSpacing = 6;

  /// Deckkraft von [suffix]. Die Quelle setzt `opacity: 0.5`; auf `ink3Text`
  /// misst das 2,0 : 1, unlesbar (P57). Der Zusatz steht deshalb
  /// voll in der Farbe der Beschriftung, abgesetzt nur noch durch den
  /// Mittelpunkt.
  static const double suffixOpacity = 1;

  /// Die Beschriftung. Wird großgeschrieben gezeigt, `textTransform:
  /// uppercase` steht am Element und nicht in der Übersetzung.
  final String text;

  /// Ein Zusatz hinter einem Mittelpunkt, halb durchsichtig.
  ///
  /// Genau ein Aufrufer: der Stadt-Picker der Registrierung schreibt
  /// `HEIMATSTADT · OPTIONAL` (`screen-auth.jsx:739`). Die Quelle gibt
  /// `AuthLabel` dort ein zusammengesetztes Kind mit einem `<span>` bei
  /// `opacity: 0.5` mit; ein `Widget`-Parameter wäre die allgemeinere Lösung und
  /// die schlechtere, weil er den einzigen Aufrufer nicht besser beschreibt und
  /// die Schriftrolle aus der Hand gäbe.
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final Widget label = ExcludeSemantics(
      excluding: namesField,
      child: _label(context),
    );
    final AuthLabelAction? hint = action;
    if (hint == null) {
      return label;
    }
    final Widget hintText = Text(
      hint.text,
      style: FactTypography.heading.copyWith(
        fontSize: actionFontSize,
        color: context.factColors.redText,
        decoration: hint.onPressed == null ? null : TextDecoration.underline,
        decorationColor: context.factColors.redText,
      ),
    );
    final Widget tapArea = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: AuthField.minTapSize,
        minHeight: AuthField.minTapSize,
      ),
      child: Align(
        alignment: Alignment.bottomRight,
        widthFactor: 1,
        heightFactor: 1,
        child: hintText,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(child: label),
        if (hint.onPressed case final VoidCallback onPressed)
          SplashPressable(onPressed: onPressed, child: tapArea)
        else
          tapArea,
      ],
    );
  }

  Widget _label(BuildContext context) {
    final style = FactTypography.mono.copyWith(
      fontSize: fontSize,
      color: context.factColors.ink2,
      letterSpacing: 0.2,
    );
    if (suffix case final String extra) {
      final base = style.color!;
      return KeepWordsWhole(
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: text.toUpperCase()),
              TextSpan(
                // Der Mittelpunkt steht in der Quelle **innerhalb** des halb
                // durchsichtigen `<span>`, das Leerzeichen davor außerhalb.
                text: ' · ${extra.toUpperCase()}',
                // CSS-`opacity` auf einem Text ist eine Deckkraft **auf** die
                // schon gesetzte Farbe, deshalb multipliziert und nicht ersetzt.
                style: style.copyWith(
                  color: base.withValues(alpha: base.a * suffixOpacity),
                ),
              ),
            ],
          ),
          style: style,
        ),
      );
    }
    return WholeWordText(text.toUpperCase(), style: style);
  }
}

/// Ein Eingabefeld mit Beschriftung, Symbol und optionalem Anhang,
/// `02_Frontend/app/screen-auth.jsx:78-104` (`AuthField`).
///
/// Geteilter Baustein für Anmeldung und Registrierung.
///
/// ## Kein Absenden mit der Eingabetaste
///
/// Die Quelle hat **kein** `<form>`, die Felder sind einzelne `<input>`. Ein
/// Druck auf die Eingabetaste löst dort also nichts aus, und hier deshalb auch
/// nicht: kein `onSubmitted`, kein `onFieldSubmitted`. Das ist eine bewusst
/// übernommene Einschränkung, keine Lücke. Wer sie aufhebt, ändert Verhalten und
/// braucht dafür eine Entscheidung.
class AuthField extends StatefulWidget {
  /// Erzeugt das Feld.
  const AuthField({
    required this.label,
    required this.placeholder,
    required this.controller,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.autofillHints,
    this.trailing,
    this.labelAction,
    this.spacingBelow = bottomSpacing,
    super.key,
  });

  /// `marginBottom: 12` am Wrapper.
  static const double bottomSpacing = 12;

  /// `padding: '13px 14px'` der Eingabebox, senkrecht 14 statt 13: so misst
  /// das Eingabefeld mindestens 48 Pixel, die Tippfläche, die Android verlangt
  /// (J46, P57). Zwei Pixel höher als in der PWA.
  static const EdgeInsets contentPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 14,
  );

  /// Kleinste Tippfläche nach Androids Richtlinie, 48 × 48 Pixel (J46, P57).
  /// Apple verlangt 44, das ist damit mit erfüllt.
  static const double minTapSize = 48;

  /// Hüllt die Beschriftung eines Anhangs (etwa „ZEIGEN“) in eine Tippfläche
  /// von mindestens [minTapSize], ohne dass sich die Schrift verschiebt.
  ///
  /// Gehört **in** den antippbaren Knopf, nicht um ihn herum: nur was der
  /// Knopf selbst misst, nimmt einen Tipp an. Der rechte Innenabstand der Box
  /// wandert dafür in die Fläche, die Box lässt ihn bei einem Anhang weg.
  /// Vorher war „ZEIGEN“ 37 × 13 Pixel groß (P20, E-155).
  static Widget trailingTapArea(Widget label) => ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: minTapSize,
      minHeight: minTapSize,
    ),
    child: Padding(
      padding: EdgeInsets.only(right: contentPadding.right),
      child: Align(
        alignment: Alignment.centerRight,
        widthFactor: 1,
        heightFactor: 1,
        child: label,
      ),
    ),
  );

  /// `borderRadius: 14`.
  static const double cornerRadius = 14;

  /// `border: 1.5px solid`.
  static const double borderWidth = 1.5;

  /// `gap: 10` zwischen Symbol, Eingabe und Anhang.
  static const double gap = 10;

  /// `fontSize: 16` der Eingabe.
  static const double inputFontSize = 16;

  /// `fontSize: 16` des Symbols.
  static const double iconFontSize = 16;

  /// `opacity: 0.75` des Symbols.
  static const double iconOpacity = 0.75;

  /// Dauer von `transition: all 0.15s`.
  static const Duration focusDuration = Duration(milliseconds: 150);

  /// `boxShadow: '0 0 0 4px rgba(232,56,13,0.12)'` im fokussierten Zustand.
  ///
  /// Literal und kein Token: die Quelle schreibt die Farbe inline hin, sie kommt
  /// nicht aus `useAuthTokens`. Dass `FactColors.light.redSoft` denselben Wert
  /// trägt, ist Zufall des hellen Themes und im dunklen nicht mehr wahr.
  static const Color focusRingColor = Color.fromRGBO(232, 56, 13, 0.12);

  /// Breite des Fokusrings.
  static const double focusRingWidth = 4;

  /// Abstand unter dem Feld. Null, wenn darunter eine Beschriftung mit
  /// [AuthLabelAction] folgt: deren 48 Pixel hohe Zeile bringt den Abstand
  /// schon mit (P123).
  final double spacingBelow;

  /// Beschriftung über dem Feld.
  final String label;

  /// Platzhalter in der leeren Eingabe.
  final String placeholder;

  /// Der Text der Eingabe. Gehört dem Aufrufer, nicht diesem Widget.
  final TextEditingController controller;

  /// Das Symbol links, in der Quelle ein Emoji-Zeichen.
  final String icon;

  /// Ob die Eingabe verdeckt wird.
  final bool obscureText;

  /// Tastaturart, etwa [TextInputType.emailAddress].
  final TextInputType? keyboardType;

  /// Werte für `autoComplete` der Quelle, also die Autofill-Zuordnung.
  final Iterable<String>? autofillHints;

  /// Optionaler Anhang rechts in der Box, etwa der Sichtbarkeitsschalter.
  final Widget? trailing;

  /// Optionaler Hinweis rechts in der Beschriftung, siehe [AuthLabel.action].
  final AuthLabelAction? labelAction;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  /// Der Fokuszustand steuert Rahmenfarbe und Ring. Ein eigener Knoten, damit
  /// das Feld ihn beobachten kann, ohne dass der Aufrufer einen liefern muss.
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus == _focused) {
      return;
    }
    setState(() => _focused = _focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    return Padding(
      padding: EdgeInsets.only(bottom: widget.spacingBelow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AuthLabel(
            text: widget.label,
            action: widget.labelAction,
            namesField: true,
          ),
          const SizedBox(height: AuthLabel.bottomSpacing),
          AnimatedContainer(
            duration: AuthField.focusDuration,
            // CSS setzt als Zeitfunktion einer `transition` standardmäßig
            // `ease`, und `Curves.ease` ist genau `cubic-bezier(0.25,0.1,0.25,1)`.
            curve: Curves.ease,
            // Nur waagerecht: den senkrechten Abstand trägt das Eingabefeld
            // selbst, damit die ganze Box einen Tipp annimmt und nicht nur
            // die 20 Pixel der Textzeile (P20, E-155). Den rechten trägt bei
            // einem Anhang dessen Tippfläche, siehe [trailingTapArea].
            padding: EdgeInsets.only(
              left: AuthField.contentPadding.left,
              right: widget.trailing == null
                  ? AuthField.contentPadding.right
                  : 0,
            ),
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: const BorderRadius.all(
                Radius.circular(AuthField.cornerRadius),
              ),
              border: Border.fromBorderSide(
                BorderSide(
                  color: _focused ? colors.red : colors.border2,
                  width: AuthField.borderWidth,
                ),
              ),
              // Ein `box-shadow` mit Streuung 0 und Weite 4 ist ein Ring um
              // die Box. In Flutter: derselbe Schatten mit `spreadRadius`.
              boxShadow: _focused
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: AuthField.focusRingColor,
                        spreadRadius: AuthField.focusRingWidth,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Row(
              children: <Widget>[
                Opacity(
                  opacity: AuthField.iconOpacity,
                  child: ExcludeSemantics(
                    child: Text(
                      widget.icon,
                      style: const TextStyle(fontSize: AuthField.iconFontSize),
                    ),
                  ),
                ),
                const SizedBox(width: AuthField.gap),
                Expanded(
                  child: Semantics(label: widget.label, child: _input(colors)),
                ),
                if (widget.trailing case final Widget trailing) ...<Widget>[
                  const SizedBox(width: AuthField.gap),
                  trailing,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _input(FactColors colors) {
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final style = FactTypography.bodyText.copyWith(
      fontSize: AuthField.inputFontSize,
      color: colors.ink,
    );
    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      autofillHints: widget.autofillHints,
      style: style,
      cursorColor: colors.red,
      // `isCollapsed` nimmt Material seinen Rahmen, seine Füllung und die 48
      // Pixel Mindesthöhe. Rahmen und Füllung zeichnet die Box darüber, genau
      // wie in der Quelle. Der senkrechte Innenabstand der Box steht hier,
      // damit das Feld die volle Höhe der Box hat und dort antippbar ist.
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(
          vertical: AuthField.contentPadding.top,
        ),
        // Bei großer Schrift bliebe sonst nur „Mind…“ übrig (P121, E-620).
        hintText: isLarge ? null : widget.placeholder,
        hint: isLarge
            ? OneLineHint(
                widget.placeholder,
                style: style.copyWith(color: colors.ink3Text),
              )
            : null,
        // Die Quelle setzt keine Platzhalterfarbe und verlässt sich auf die
        // Browservorgabe. `ink3` ist der Token für "kaum sichtbarer Text" und
        // damit die nächstliegende Entsprechung.
        hintStyle: style.copyWith(color: colors.ink3Text),
      ),
    );
  }
}

/// Das Beispiel im leeren Feld bei großer Schrift: es wird so weit kleiner, dass
/// es in die Zeile passt. Umbrechen schöbe es über den Text darunter, und
/// Auslassungspunkte nähmen genau die Regel weg, um die es geht (P121, E-620).
class OneLineHint extends StatelessWidget {
  /// Erzeugt das Beispiel.
  const OneLineHint(this.text, {required this.style, super.key});

  /// Der Text.
  final String text;

  /// Sein Stil.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text, style: style, maxLines: 1),
  );
}
