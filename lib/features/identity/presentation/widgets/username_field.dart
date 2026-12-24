import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Das Username-Feld der Registrierung,
/// `02_Frontend/app/screen-auth.jsx:668-721`.
///
/// ## Warum es **nicht** `AuthField` benutzt
///
/// Weil die Quelle es auch nicht tut. Beschriftung, Ecken und Schriftgrößen sind
/// seit Oktober dieselben (P123), das Verhalten ist es nicht: kein Symbol links,
/// kein Fokusring, dafür ein Statusabzeichen rechts und ein Hinweis darunter.
/// `AuthField` um vier Schalter zu erweitern, damit es beides kann, hätte den
/// geteilten Baustein verschlechtert.
///
/// ## Die Abzeichen sind teils Glyphen, teils Übersetzungen
///
/// Und das ist der Zustand der Quelle, kein Versehen:
///
/// | Zustand | Rahmen | Abzeichen |
/// |---|---|---|
/// | `idle` | `brd2` | **keines** |
/// | `checking` | `brd2` | `username.checking`, also wörtlich `...` |
/// | `ok` | `#00C2A8` | die Glyphe `✓` |
/// | `taken` | `#E8380D` | `username.taken` |
/// | `invalid` | `#E8380D` | die Glyphe `✗` |
///
/// **`username.available` und `username.invalid` existieren als i18n-Schlüssel
/// und werden hier absichtlich nicht benutzt**, weil die Quelle sie nicht
/// benutzt: `screen-auth.jsx:714-715` schreibt für diese beiden Zustände die
/// Zeichen `✓` und `✗` direkt hin. Das ist keine Portierlücke. Wer die Schlüssel
/// einsetzt, ändert das Bild des Feldes, und "Nur Buchstaben, Ziffern und _
/// (max. 20)" passt an dieser Stelle auch nicht: das Abzeichen liegt im Feld
/// über der Eingabe und hat dort keine 40 Zeichen Platz.
class UsernameField extends StatelessWidget {
  /// [status] kommt aus `usernameCheckProvider`.
  const UsernameField({
    required this.controller,
    required this.status,
    required this.onChanged,
    required this.label,
    required this.placeholder,
    required this.hint,
    required this.checkingBadge,
    required this.takenBadge,
    required this.availableLabel,
    this.notAllowedBadge,
    this.problem,
    super.key,
  });

  /// `marginBottom: 14` am Wrapper.
  static const double bottomSpacing = 14;

  /// `padding: '13px 44px 13px 14px'` der Eingabe.
  ///
  /// Rechts bleibt Platz für das Abzeichen, auch wenn keines da ist. Die Quelle
  /// setzt den Wert fest und nicht abhängig vom Zustand, sonst hüpfte der Text
  /// beim Tippen.
  ///
  /// Den senkrechten Teil trägt das Eingabefeld selbst und nicht die Box,
  /// sonst nähme nur die Textzeile (20 Pixel) einen Tipp an, nicht die Box
  /// drumherum (wie E-155 an `AuthField`). Er ist 14 statt 13, wie dort.
  static const EdgeInsets contentPadding = EdgeInsets.fromLTRB(14, 14, 44, 14);

  /// `borderRadius: 14`.
  static const double cornerRadius = 14;

  /// `border: 1.5px solid`.
  static const double borderWidth = 1.5;

  /// `fontSize: 16` der Eingabe.
  static const double inputFontSize = 16;

  /// `fontSize: 13` des Hinweises.
  static const double hintFontSize = 13;

  /// `lineHeight: 1.4` des Hinweises.
  static const double hintLineHeight = 1.4;

  /// `marginTop: 5` über dem Hinweis.
  static const double hintTopSpacing = 5;

  /// `fontSize: 13` des Abzeichens.
  static const double badgeFontSize = 13;

  /// `right: 12` des Abzeichens.
  static const double badgeInset = 12;

  /// Längste Eingabe, gleich der Obergrenze von `set_username`. Die PWA hatte
  /// `maxLength: 20`.
  static const int maxLength = 24;

  /// Dauer von `transition: border-color 0.2s`.
  static const Duration borderDuration = Duration(milliseconds: 200);

  /// Der Rahmen bei [UsernameStatus.ok], `#00C2A8`.
  ///
  /// Ein Literal wie in der Quelle. Dieses Grün kommt in `FactColors` nicht vor,
  /// es ist die einzige Verwendung im ganzen Bildschirm.
  static const Color okColor = Color(0xFF00C2A8);

  /// Der Rahmen bei [UsernameStatus.taken] und [UsernameStatus.invalid],
  /// `#E8380D`.
  ///
  /// Wertgleich mit `FactColors.red`, hier aber als Literal: die Quelle schreibt
  /// den Hexwert hin, statt `tok.red` zu benutzen.
  static const Color errorColor = Color(0xFFE8380D);

  /// Kantenlänge von Haken und Kreuz bei normaler Schrift.
  static const double badgeSymbolSize = 18;

  /// Der Text des Feldes. Gehört dem Aufrufer.
  final TextEditingController controller;

  /// Der geprüfte Zustand.
  final UsernameStatus status;

  /// Jede Änderung, roh und ungetrimmt wie in der Quelle.
  final ValueChanged<String> onChanged;

  /// `username.label`.
  final String label;

  /// `username.placeholder`.
  final String placeholder;

  /// `username.hint`.
  final String hint;

  /// `username.checking`.
  final String checkingBadge;

  /// `username.taken`.
  final String takenBadge;

  /// `username.available`, für den Vorleser. Zu sehen ist nur der Haken.
  final String availableLabel;

  /// `username.notAllowed` (P84). Ohne Text steht das Kreuz von
  /// [UsernameStatus.invalid].
  final String? notAllowedBadge;

  /// Was an der Eingabe nicht stimmt, aus `usernameProblemKey` (P121). Steht
  /// rot über dem Hinweis.
  final String? problem;

  /// Die Rahmenfarbe zu [status].
  ///
  /// Statisch und getrennt, damit ein Test sie ohne Widget-Baum prüfen kann.
  static Color borderColorFor(UsernameStatus status, FactColors colors) {
    return switch (status) {
      UsernameStatus.taken ||
      UsernameStatus.invalid ||
      UsernameStatus.notAllowed => errorColor,
      UsernameStatus.ok => okColor,
      UsernameStatus.idle || UsernameStatus.checking => colors.border2,
    };
  }

  /// Die Abzeichenfarbe zu [status].
  ///
  /// Türkis und Rot der Quelle messen auf dem hellen Feld nur 1,9 und 3,6 : 1.
  /// Der Rahmen darf so bleiben, das Abzeichen ist Schrift und wird so weit
  /// abgedunkelt, bis es lesbar ist (P123).
  static Color badgeColorFor(UsernameStatus status, FactColors colors) {
    return switch (status) {
      UsernameStatus.ok => readableInkOn(
        okColor,
        grounds: <Color>[colors.surface2],
      ),
      UsernameStatus.taken ||
      UsernameStatus.invalid ||
      UsernameStatus.notAllowed => colors.redText,
      // Auch für `idle`, wo es kein Abzeichen gibt: die Quelle rechnet die Farbe
      // vor der Sichtbarkeitsprüfung aus.
      UsernameStatus.idle || UsernameStatus.checking => colors.ink2,
    };
  }

  /// Der Text des Abzeichens, `null`, wo keines oder ein Zeichen steht.
  String? badgeTextFor(UsernameStatus status) {
    return switch (status) {
      UsernameStatus.checking => checkingBadge,
      UsernameStatus.taken => takenBadge,
      UsernameStatus.notAllowed => notAllowedBadge,
      UsernameStatus.idle ||
      UsernameStatus.invalid ||
      UsernameStatus.ok => null,
    };
  }

  /// Das Zeichen, wo [badgeTextFor] keinen Text hat.
  AppSymbol? badgeSymbolFor(UsernameStatus status) {
    return switch (status) {
      UsernameStatus.ok => TextSymbols.check,
      UsernameStatus.invalid => TextSymbols.cross,
      UsernameStatus.notAllowed when notAllowedBadge == null =>
        TextSymbols.cross,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    final inputStyle = FactTypography.bodyText.copyWith(
      fontSize: inputFontSize,
      color: colors.ink,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: bottomSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AuthLabel(text: label, namesField: true),
          const SizedBox(height: AuthLabel.bottomSpacing),
          Stack(
            children: <Widget>[
              AnimatedContainer(
                duration: borderDuration,
                curve: Curves.ease,
                padding: EdgeInsets.only(
                  left: contentPadding.left,
                  right: contentPadding.right,
                ),
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(cornerRadius),
                  ),
                  border: Border.fromBorderSide(
                    BorderSide(
                      color: borderColorFor(status, colors),
                      width: borderWidth,
                    ),
                  ),
                ),
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    style: inputStyle,
                    cursorColor: colors.red,
                    // `autoCapitalize="none"` und `autoCorrect="off"`.
                    textCapitalization: TextCapitalization.none,
                    autocorrect: false,
                    enableSuggestions: false,
                    // `maxLength` als Formatierer und nicht als
                    // `TextField.maxLength`: letzteres zeichnet einen Zähler unter
                    // das Feld, den die Quelle nicht hat. Die Begrenzung selbst
                    // ist dieselbe.
                    inputFormatters: <TextInputFormatter>[
                      LengthLimitingTextInputFormatter(maxLength),
                    ],
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.only(
                        top: contentPadding.top,
                        bottom: contentPadding.bottom,
                      ),
                      // Bei großer Schrift bliebe sonst nur „Mind…“ übrig (P121, E-620).
                      hintText: isLarge ? null : placeholder,
                      hint: isLarge
                          ? OneLineHint(
                              placeholder,
                              style: inputStyle.copyWith(
                                color: colors.ink3Text,
                              ),
                            )
                          : null,
                      hintStyle: inputStyle.copyWith(color: colors.ink3Text),
                    ),
                  ),
                ),
              ),
              if (badgeTextFor(status) case final String badge)
                _badge(
                  Text(
                    badge,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: badgeFontSize,
                      color: badgeColorFor(status, colors),
                    ),
                  ),
                )
              else if (badgeSymbolFor(status) case final AppSymbol symbol)
                _badge(
                  Semantics(
                    // Was am Namen nicht stimmt, sagt [problem].
                    label: status == UsernameStatus.ok ? availableLabel : null,
                    child: SymbolIcon(
                      symbol,
                      size: MediaQuery.textScalerOf(
                        context,
                      ).scale(badgeSymbolSize),
                      colors: SymbolColors.ink(badgeColorFor(status, colors)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: hintTopSpacing),
          if (problem case final String problem)
            Semantics(
              liveRegion: true,
              child: Text(problem, style: _noteStyle(colors.redText)),
            ),
          Text(hint, style: _noteStyle(colors.ink2)),
        ],
      ),
    );
  }

  TextStyle _noteStyle(Color color) => FactTypography.bodyText.copyWith(
    fontSize: hintFontSize,
    height: hintLineHeight,
    color: color,
  );

  /// Das Abzeichen liegt **über** der Eingabe, wie in der Quelle
  /// (`position: absolute`), und beeinflusst deren Maße nicht.
  ///
  /// `left` steht mit dabei, obwohl die Quelle es nicht setzt: ohne eine linke
  /// Kante könnte ein langer Text wie "Bereits vergeben" bei großer
  /// Systemschrift über den linken Rand hinauswachsen und würde vom [Stack]
  /// **am Anfang** abgeschnitten. Rechts ausgerichtet und mit Auslassungspunkten
  /// bleibt der Anfang lesbar. Bei Systemschriftgröße 1.0 ist das Ergebnis
  /// identisch zur Quelle.
  Widget _badge(Widget badge) {
    return Positioned(
      left: contentPadding.left,
      right: badgeInset,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Align(alignment: Alignment.centerRight, child: badge),
      ),
    );
  }
}
