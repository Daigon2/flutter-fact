import 'package:flutter/widgets.dart';

/// Der Pfeil „›“ am Ende einer Zeile, die man antippen kann (E-916).
///
/// Er hält Abstand zum Text davor und steht auf der Mitte der Zeile, auch wenn
/// der Titel umbricht oder die Schrift groß ist. Vorleser überspringen ihn.
class RowArrow extends StatelessWidget {
  /// Erzeugt ihn in [style].
  const RowArrow({required this.style, super.key});

  /// Schrift, Größe und Farbe. Die Zeilenhöhe setzt er selbst.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: 10),
      // Mit der Zeilenhöhe der Schrift säße das Zeichen zu tief. Bei 1,1 liegt
      // es in Nunito und in DM Sans genau in der Mitte.
      child: Text('›', style: style.copyWith(height: 1.1)),
    ),
  );
}
