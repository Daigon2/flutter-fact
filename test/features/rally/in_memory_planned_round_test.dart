import 'support/in_memory_rally_world.dart';
import 'support/own_station_contract.dart';
import 'support/planned_lead_contract.dart';
import 'support/planned_reveal_contract.dart';
import 'support/planned_round_contract.dart';

/// Die Verträge gegen die Attrappe. Dieselben erfüllt ab R19 die Datenbank.
void main() {
  plannedRoundContract(InMemoryRallyWorld.new);
  plannedLeadContract(InMemoryRallyWorld.new);
  plannedRevealContract(InMemoryRallyWorld.new);
  ownStationContract(InMemoryRallyWorld.new);
}
