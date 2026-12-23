import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Unten auf der Karte: in einer Runde der Weg zu ihr, sonst [otherwise], die
/// Pille der Schnitzeljagd (P126).
class RoundPillOr extends ConsumerWidget {
  /// Erzeugt es.
  const RoundPillOr({required this.otherwise, required this.onOpen, super.key});

  /// Was ohne Runde dasteht.
  final Widget otherwise;

  /// Öffnet die Runde.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RoundSnapshot? round = ref.watch(roundIsActiveProvider)
        ? ref.watch(ownRoundProvider)?.snapshot
        : null;
    return round == null
        ? otherwise
        : OwnRoundPill(round: round, onOpen: onOpen);
  }
}
