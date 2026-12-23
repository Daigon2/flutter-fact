import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';

/// Womit man andere in die Runde holt.
final class RoundInvite {
  /// Erzeugt die Einladung.
  const RoundInvite(this.code, {this.link});

  /// Der Code. Er reicht allein.
  final RoundCode code;

  /// Ein Link, der die App mit dem Code öffnet. `null`, bis J144 entschieden
  /// ist.
  final Uri? link;
}
