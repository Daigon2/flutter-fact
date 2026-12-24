import 'package:flutter/widgets.dart';

/// Inhalt einer Karte mit einem Knopf darunter, wenn die Karte nur begrenzt
/// hoch werden darf (E-613).
///
/// Der Inhalt rollt, der Knopf bleibt stehen. Ist die Schrift so groß, dass
/// der Knopf dem Text den Platz nähme, rollen beide zusammen. Solange alles
/// passt, sieht es aus wie eine einfache Spalte.
class CardWithAction extends StatelessWidget {
  /// Erzeugt die Karte aus [content] und [action].
  const CardWithAction({
    required this.content,
    required this.action,
    super.key,
  });

  /// Was darüber steht.
  final Widget content;

  /// Der Knopf, oder `null`.
  final Widget? action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      // Zwei Zeilen im Knopf und drei Zeilen Text sollen zugleich zu sehen
      // sein.
      final double line = MediaQuery.textScalerOf(context).scale(14) * 1.3;
      final bool pins = constraints.maxHeight >= 5 * line + 32;
      return pins
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Flexible(child: SingleChildScrollView(child: content)),
                ?action,
              ],
            )
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[content, ?action],
              ),
            );
    },
  );
}
