import 'support/in_memory_rally_world.dart';
import 'support/planned_round_contract.dart';

/// Der Vertrag gegen die Attrappe. Denselben erfüllt ab R19 die Datenbank.
void main() => plannedRoundContract(InMemoryRallyWorld.new);
