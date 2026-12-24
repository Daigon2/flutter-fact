import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/widgets.dart';

/// Der Standardknopf der PWA, CSS-Klasse `.btn` aus
/// `02_Frontend/app/styles.css:135-145`.
///
/// `.btn` arbeitet mit den CSS-Variablen `--red`, `--red-dk` und `--red-glow`,
/// also mit [FactColors.red], [FactColors.redDark] und [FactColors.redGlow].
/// Auf dem Startbildschirm, für den der Knopf entstanden ist, war er damit die
/// einzige Stelle mit Tokens statt Literalen.
///
/// ## Warum in `core/widgets`
///
/// `docs/architecture/project-structure.md` sieht `core` erst **nach belegter
/// Wiederverwendung** vor. Der Beleg ist der Startknopf des
/// Schnitzeljagd-Assistenten (`02_Frontend/app/screen-challenge.jsx:1979`,
/// `className="btn"`): ein Aufrufer außerhalb von `identity`.
///
/// Ein Ort in `identity` ginge nicht, und das ist gemessen und nicht
/// hergeleitet. Eine Wegwerf-Probe unter
/// `lib/features/challenges/presentation/`, die
/// `identity/presentation/widgets/auth_field.dart` importiert, lässt
/// `dart run tool/check_architecture.dart` mit **Exit-Code 1** abbrechen:
///
/// > Regel 8: presentation von "identity" darf nur dieses Feature selbst
/// > importieren, außerhalb davon nur die App-Komposition unter lib/app/
///
/// Es ist also **Regel 8** und nicht Regel 10, und die Maschine fängt es. Der
/// Wortlaut der Regel steht in `dependency-rules.md:54`: „Nobody outside a
/// feature may import that feature's `presentation` directory." Die zweite
/// Bedingung des Dokuments ist ebenfalls erfüllt: der Knopf trägt keine
/// fachliche Bedeutung, nur die Optik von `.btn`.
///
/// ## Warum er nicht `FactButton` heißt
///
/// Regel 11 verbietet unterhalb von `core/` jeden Geschäftsbegriff im Pfad und
/// prüft das an den Wortbestandteilen des Dateinamens. `fact_button.dart`
/// fiele damit über den Begriff „fact", obwohl er die **App** meint und nicht
/// die Entität; der Prüfer sieht diesen Unterschied nicht und soll ihn auch
/// nicht sehen müssen. Statt die Wache für einen Fehlalarm aufzuweichen, trägt
/// der Knopf einen Namen, der sagt, was er ist. Die Prüfung sieht nur Pfade,
/// der Klassenname heißt trotzdem gleich: zwei Namen für dieselbe Sache wären
/// der schlechtere Zustand.
///
/// Die Maße von `.btn` selbst (`padding: 14px 22px`, `font-size: 16`) sind hier
/// überschreibbar, weil der Startbildschirm sie überschreibt
/// (`screen-auth.jsx:377`).
///
/// ## Wörter bleiben ganz
///
/// Bei dreifacher Schrift auf 320 dp ist „abschicken“ breiter als der Knopf.
/// Die Schrift geht dann so weit zurück, bis das längste Wort passt (E-478).
///
/// ## Gesperrt heißt hier: [onPressed] ist `null`
///
/// Dann ist er grau und flach und reagiert nicht (E-480). Bis P133 war das
/// Abblenden Sache des Aufrufers, wie in der Quelle. Wer es vergaß, zeigte einen
/// roten Knopf, der nichts tut, und halb durchsichtig war die Schrift kaum zu
/// lesen. Ein `Opacity` um diesen Knopf ist also nie nötig.
class PrimaryButton extends StatefulWidget {
  /// Erzeugt den Knopf.
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
    this.fontSize = 16,
    this.letterSpacing,
    this.symbol,
    this.trailing,
    super.key,
  });

  /// Eckenradius, `border-radius: 16px`.
  static const double cornerRadius = 16;

  /// Wie weit der Knopf beim Drücken einsinkt, `:active { translateY(4px) }`.
  static const double pressDepth = 4;

  /// Dauer von `transition: transform 0.08s, box-shadow 0.08s`.
  static const Duration pressDuration = Duration(milliseconds: 80);

  /// Die Beschriftung.
  final String label;

  /// Was beim Tippen passiert, oder `null` für einen gesperrten Knopf.
  final VoidCallback? onPressed;

  /// Innenabstand, Standard ist der von `.btn`.
  final EdgeInsets padding;

  /// Schriftgröße, Standard ist die von `.btn`.
  final double fontSize;

  /// Laufweite in logischen Pixeln, falls der Aufrufer eine setzt.
  final double? letterSpacing;

  /// Ein Zeichen vor der Beschriftung.
  final AppSymbol? symbol;

  /// Ein Zeichen dahinter, etwa der Pfeil. Neben [symbol] fällt es weg.
  final AppSymbol? trailing;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (widget.onPressed != null) {
      setState(() => _pressed = pressed);
    } else {
      // Unter dem Finger gesperrt: Der Erkenner bricht dann mitten im Aufbau
      // ab, und der Knopf baut sich ohnehin gerade neu.
      _pressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    // `box-shadow: 0 5px 0 var(--red-dk), 0 8px 20px var(--red-glow)` und im
    // gedrückten Zustand `0 1px 0 var(--red-dk), 0 2px 8px var(--red-glow)`.
    // Reihenfolge umgekehrt zur Quelle: CSS zeichnet den ersten Schatten vorne,
    // Flutter den letzten.
    final rest = <BoxShadow>[
      BoxShadow(
        color: colors.redGlow,
        offset: const Offset(0, 8),
        blurRadius: 20,
      ),
      BoxShadow(color: colors.redDark, offset: const Offset(0, 5)),
    ];
    final pressed = <BoxShadow>[
      BoxShadow(
        color: colors.redGlow,
        offset: const Offset(0, 2),
        blurRadius: 8,
      ),
      BoxShadow(color: colors.redDark, offset: const Offset(0, 1)),
    ];

    final onPressed = widget.onPressed;
    final enabled = onPressed != null;
    final style = FactTypography.emphasis.copyWith(
      fontSize: widget.fontSize,
      color: enabled
          ? const Color(0xFFFFFFFF)
          : readableInkOn(colors.ink3Text, grounds: <Color>[colors.surface3]),
      letterSpacing: widget.letterSpacing,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      container: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        // Gesperrt auch ohne Drück-Animation: ein `onTap: null` allein würde
        // `onTapDown` weiter zustellen, der Knopf sänke also ein und täte
        // nichts. Das sieht wie ein Defekt aus.
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTap: onPressed,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: _pressed ? 1 : 0),
          duration: PrimaryButton.pressDuration,
          // CSS setzt als Zeitfunktion einer `transition` standardmäßig `ease`,
          // und `Curves.ease` ist genau `cubic-bezier(0.25, 0.1, 0.25, 1)`.
          curve: Curves.ease,
          builder: (context, t, _) => Transform.translate(
            offset: Offset(0, PrimaryButton.pressDepth * t),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: enabled ? colors.redFill : colors.surface3,
                borderRadius: const BorderRadius.all(
                  Radius.circular(PrimaryButton.cornerRadius),
                ),
                boxShadow: enabled
                    ? BoxShadow.lerpList(rest, pressed, t)
                    : null,
              ),
              child: Padding(
                padding: widget.padding,
                child: switch ((widget.symbol, widget.trailing)) {
                  (final AppSymbol symbol, _) => SymbolText(
                    widget.label,
                    symbol: symbol,
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                  (null, final AppSymbol trailing) => SymbolText.after(
                    widget.label,
                    symbol: trailing,
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                  (null, null) => WholeWordText(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
