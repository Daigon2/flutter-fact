import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Unterscheidet Antippen von Schieben, Scrollen und Zoomen.
///
/// Kein `GestureDetector`: dessen Tippen löst auch ein Bildschirmleser aus,
/// und zwar in der linken oberen Ecke. Das wäre eine gewählte Stelle, die
/// niemand gemeint hat.
class SpotFinger extends StatefulWidget {
  /// Erzeugt die Fläche.
  const SpotFinger({required this.onTap, required this.child, super.key});

  /// Wo ein einzelner Finger weniger als [kTouchSlop] bewegt wurde. `null`,
  /// wenn es nichts anzutippen gibt.
  final ValueChanged<Offset>? onTap;

  /// Das Bild.
  final Widget child;

  @override
  State<SpotFinger> createState() => _SpotFingerState();
}

class _SpotFingerState extends State<SpotFinger> {
  final Set<int> _fingers = <int>{};
  Offset? _start;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (PointerDownEvent event) {
      _fingers.add(event.pointer);
      _start = _fingers.length == 1 ? event.position : null;
    },
    onPointerMove: (PointerMoveEvent event) {
      if (_start case final Offset start
          when (event.position - start).distance >= kTouchSlop) {
        _start = null;
      }
    },
    onPointerCancel: (PointerCancelEvent event) {
      _fingers.remove(event.pointer);
      _start = null;
    },
    onPointerUp: (PointerUpEvent event) {
      _fingers.remove(event.pointer);
      if (_start != null) {
        _start = null;
        widget.onTap?.call(event.localPosition);
      }
    },
    child: widget.child,
  );
}

/// Der Ring um die gewählte Stelle, heller und dunkler Rand für jeden Grund.
class SpotRing extends StatelessWidget {
  /// Erzeugt den Ring.
  const SpotRing({super.key});

  /// Etwas größer als eine Fingerkuppe.
  static const double diameter = 52;

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: diameter,
    child: CustomPaint(painter: _RingPainter()),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset middle = size.center(Offset.zero);
    _strokeTwice(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: middle, radius: size.width / 2 - 4)),
    );
    canvas
      ..drawCircle(middle, 4.5, Paint()..color = _dark)
      ..drawCircle(middle, 2.5, Paint()..color = _light);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => false;
}

/// Der Umriss der gesuchten Fläche, mit einem Häkchen, damit Farbe nicht das
/// einzige Zeichen ist.
class SolutionOutline extends StatelessWidget {
  /// Erzeugt den Umriss.
  const SolutionOutline({
    required this.polygons,
    required this.checkKey,
    super.key,
  });

  /// Die Vielecke auf dem Bildschirm.
  final List<List<Offset>> polygons;

  /// Kennung des Häkchens.
  final Key checkKey;

  static const double _checkSize = 28;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final Rect bounds = _outline(polygons.first).getBounds();
      final double half = _checkSize / 2;
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(painter: _OutlinePainter(polygons)),
          ),
          // Auf der oberen Kante, damit es nichts von der Stelle verdeckt.
          Positioned(
            left: (bounds.center.dx - half).clamp(0, box.maxWidth - _checkSize),
            top: (bounds.top - half).clamp(0, box.maxHeight - _checkSize),
            child: Container(
              key: checkKey,
              width: _checkSize,
              height: _checkSize,
              decoration: BoxDecoration(
                color: _dark,
                shape: BoxShape.circle,
                border: Border.all(color: _light, width: 2),
              ),
              child: const Icon(Icons.check, size: 18, color: _light),
            ),
          ),
        ],
      );
    },
  );
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.polygons);

  final List<List<Offset>> polygons;

  @override
  void paint(Canvas canvas, Size size) {
    for (final List<Offset> polygon in polygons) {
      _strokeTwice(canvas, _outline(polygon));
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      oldDelegate.polygons != polygons;
}

const Color _dark = Color(0xFF1A1208);
const Color _light = Color(0xFFFFFFFF);

Path _outline(List<Offset> polygon) => Path()..addPolygon(polygon, true);

/// Hell auf dunkel: eine der beiden Linien hebt sich von jedem Bild ab.
void _strokeTwice(Canvas canvas, Path path) {
  final Paint paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..drawPath(
      path,
      paint
        ..color = _dark
        ..strokeWidth = 7,
    )
    ..drawPath(
      path,
      paint
        ..color = _light
        ..strokeWidth = 3,
    );
}
