import 'support/in_memory_rally_world.dart';
import 'support/rally_contract.dart';

/// Der Vertrag gegen die Attrappe. Denselben erfüllt ab R10 die Datenbank.
void main() => rallyContract(InMemoryRallyWorld.new);
