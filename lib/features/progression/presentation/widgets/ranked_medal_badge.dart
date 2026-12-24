import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:flutter/widgets.dart';

/// Eine Medaille aus der Vitrine einer anderen Person (P62), für die kleine
/// Vitrine in der Ranglistenzeile und die Spielerkarte.
///
/// Ohne Stufenfarbe: `get_leaderboard` und `get_player_card` liefern nur
/// Schlüssel und Titel (D24). Grau wäre falsch, grau heißt in der Quelle
/// „noch nicht verdient“; darum ein neutraler Kreis mit farbigem Symbol.
class RankedMedalBadge extends StatelessWidget {
  /// Erzeugt den Kreis zur Medaille [medalKey].
  const RankedMedalBadge({required this.medalKey, this.size = 18, super.key});

  /// Schlüssel der Medaille.
  final String medalKey;

  /// Durchmesser.
  final double size;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.goldSoft,
          border: Border.all(color: colors.gold, width: size >= 30 ? 3 : 1.5),
        ),
        child: TonedSymbol(
          MedalLook.symbolOf(medalKey),
          size: size * symbolInBalloon,
        ),
      ),
    );
  }
}
