/// Sagt dem Karten-Host, wann eine Hand auf der Karte liegt (P121).
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Hört auf die Finger über der Karte, ohne ihr einen wegzunehmen.
///
/// Ein [Listener] und kein Gesten-Erkenner: er sieht jede Berührung, auch wenn
/// die native Karte sie bekommt. Ballons und Karten, die **über** der Karte
/// liegen, zählen nicht mit, denn dieses Widget liegt nur um die Karte selbst.
class MapFingerWatch extends StatefulWidget {
  /// Legt den Beobachter um [child].
  const MapFingerWatch({
    required this.onDown,
    required this.onDrag,
    required this.onUp,
    required this.child,
    super.key,
  });

  /// Ein Finger setzt auf.
  final VoidCallback onDown;

  /// Ein Finger ist weiter gewandert als bei einem Tipp ([kTouchSlop]), einmal
  /// je Berührung.
  final VoidCallback onDrag;

  /// Ein Finger ist weg, losgelassen oder vom System abgebrochen.
  final VoidCallback onUp;

  /// Die Karte.
  final Widget child;

  @override
  State<MapFingerWatch> createState() => _MapFingerWatchState();
}

class _MapFingerWatchState extends State<MapFingerWatch> {
  /// Wo jeder Finger aufgesetzt hat. Wer schon zieht, steht mit `null` darin.
  final Map<int, Offset?> _startOf = <int, Offset?>{};

  void _down(PointerDownEvent event) {
    _startOf[event.pointer] = event.position;
    widget.onDown();
  }

  void _move(PointerMoveEvent event) {
    final Offset? start = _startOf[event.pointer];
    if (start != null && (event.position - start).distance > kTouchSlop) {
      _startOf[event.pointer] = null;
      widget.onDrag();
    }
  }

  void _end(PointerEvent event) {
    if (_startOf.containsKey(event.pointer)) {
      _startOf.remove(event.pointer);
      widget.onUp();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _end,
    onPointerCancel: _end,
    child: widget.child,
  );
}
