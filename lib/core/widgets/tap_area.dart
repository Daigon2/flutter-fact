import 'package:flutter/widgets.dart';

/// Eine Fläche zum Antippen ohne eigenes Aussehen, auch für die Tastatur
/// (E-874).
///
/// Ein nackter `GestureDetector` ist für die Tab-Taste nicht da. Alles, was
/// etwas auslöst und keinen Material-Knopf nimmt, nimmt deshalb diese Fläche.
/// Für Finger und Vorleser ist sie genau der `GestureDetector` von vorher. Was
/// gerade gewählt ist, zeigt `FocusRing`.
///
/// `GestureDetector` bleibt für alles andere: wischen, zoomen, Tipps schlucken
/// oder daneben tippen und schließen.
class TapArea extends StatelessWidget {
  /// Erzeugt die Fläche. Ohne [onTap] ist sie gesperrt.
  const TapArea({
    required this.onTap,
    required this.child,
    this.behavior,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.excludeFromSemantics = false,
    super.key,
  });

  /// Was ein Tipp auslöst, und Enter oder die Leertaste.
  final VoidCallback? onTap;

  /// Der Inhalt.
  final Widget child;

  /// Wie bei `GestureDetector`.
  final HitTestBehavior? behavior;

  /// Der Finger ist unten.
  final GestureTapDownCallback? onTapDown;

  /// Der Finger ist wieder oben.
  final GestureTapUpCallback? onTapUp;

  /// Doch kein Tipp.
  final GestureTapCancelCallback? onTapCancel;

  /// Meldet schon jemand anderes den Tipp an den Vorleser?
  final bool excludeFromSemantics;

  @override
  Widget build(BuildContext context) => KeyTap(
    onTap: onTap,
    child: GestureDetector(
      behavior: behavior,
      excludeFromSemantics: excludeFromSemantics,
      onTap: onTap,
      onTapDown: onTapDown,
      onTapUp: onTapUp,
      onTapCancel: onTapCancel,
      child: child,
    ),
  );
}

/// Der Teil von [TapArea] für die Tastatur, für Flächen mit eigenen Gesten.
///
/// Sperrt er sich beim Senden kurz, bleibt er gewählt. Sonst fing die Tab-Taste
/// danach wieder ganz oben an (P146).
class KeyTap extends StatefulWidget {
  /// Erzeugt ihn. Ohne [onTap] lässt die Tab-Taste ihn aus.
  const KeyTap({required this.onTap, required this.child, super.key});

  /// Was Enter und Leertaste auslösen.
  final VoidCallback? onTap;

  /// Der Inhalt.
  final Widget child;

  @override
  State<KeyTap> createState() => _KeyTapState();
}

class _KeyTapState extends State<KeyTap> {
  bool _isChosen = false;

  void _onFocus(bool isChosen) {
    if (mounted && isChosen != _isChosen) {
      setState(() => _isChosen = isChosen);
    }
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onTap?.call();
          return null;
        },
      ),
    },
    child: Focus(
      canRequestFocus: widget.onTap != null || _isChosen,
      onFocusChange: _onFocus,
      // Der Vorleser hat seinen eigenen Fokus, für ihn ändert sich nichts.
      includeSemantics: false,
      child: widget.child,
    ),
  );
}
