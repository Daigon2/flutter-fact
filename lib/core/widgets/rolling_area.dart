import 'package:flutter/widgets.dart';

/// Ein Bereich, der rollt und es auch zeigt: passt nicht alles hinein, steht
/// rechts ein Balken (E-623). Sonst hielte man den sichtbaren Rest für alles.
class RollingArea extends StatefulWidget {
  /// Erzeugt den Bereich.
  const RollingArea({
    required this.child,
    this.padding,
    this.physics,
    this.barColor = const Color(0xFF8A8A8A),
    super.key,
  });

  /// Was rollt.
  final Widget child;

  /// Der Abstand um [child], er rollt mit.
  final EdgeInsets? padding;

  /// Wie bei [SingleChildScrollView].
  final ScrollPhysics? physics;

  /// Die Farbe des Balkens. Die Vorgabe hebt sich von Weiß und Schwarz ab,
  /// auf farbigen Karten passt [onColor].
  final Color barColor;

  /// Der Balken auf einer farbigen Karte.
  static const Color onColor = Color(0xE6FFFFFF);

  @override
  State<RollingArea> createState() => _RollingAreaState();
}

class _RollingAreaState extends State<RollingArea> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: _controller,
    thumbVisibility: true,
    // Nur ein Zeichen: ein Tipp darauf gehört dem, was darunter liegt.
    interactive: false,
    thumbColor: widget.barColor,
    thickness: 4,
    radius: const Radius.circular(2),
    child: SingleChildScrollView(
      controller: _controller,
      padding: widget.padding,
      physics: widget.physics,
      child: widget.child,
    ),
  );
}
