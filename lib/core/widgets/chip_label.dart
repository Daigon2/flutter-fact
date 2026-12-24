import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Was auf einem Chip steht. Von Haus aus hat er nur eine Zeile und blendet den
/// Rest bei großer Schrift aus (E-770).
class ChipLabel extends StatelessWidget {
  /// Erzeugt es.
  const ChipLabel(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) => KeepWordsWhole(
    child: Text(text, softWrap: true, maxLines: 5, overflow: TextOverflow.clip),
  );
}
