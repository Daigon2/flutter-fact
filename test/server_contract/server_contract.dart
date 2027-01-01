/// Der Serververtrag (P113): die echte Datenschicht der App gegen eine echte,
/// lokale Supabase. Keine Attrappen.
///
/// ```text
/// npx supabase@2.116.0 start
/// flutter test test/server_contract/server_contract.dart
/// ```
///
/// Der Dateiname endet absichtlich nicht auf `_test.dart`: `flutter test` ohne
/// Pfad lässt den Vertrag damit aus, denn er braucht Docker. Format, Analyzer und
/// der Architektur-Check sehen die Dateien trotzdem.
///
/// Der Lauf bricht ab, wenn die Adresse nicht auf diesen Rechner zeigt
/// (`support/local_stack.dart`). Er lässt sich beliebig oft wiederholen, räumt
/// aber nicht auf: vor `supabase test db` einmal `supabase db reset`.
library;

import 'package:flutter_test/flutter_test.dart';

import 'account_contract.dart';
import 'collection_contract.dart';
import 'creator_contract.dart';
import 'daily_contract.dart';
import 'deletion_contract.dart';
import 'guest_contract.dart';
import 'picture_contract.dart';
import 'puzzle_contract.dart';
import 'rally_server_contract.dart';
import 'support/world.dart';

void main() {
  late World world;
  setUpAll(() async => world = await World.open());

  group('Gast:', () => guestContract(() => world));
  group('Konto:', () => accountContract(() => world));
  group('Sammeln:', () => collectionContract(() => world));
  group('Rätsel:', () => puzzleContract(() => world));
  group('Bilder:', () => pictureContract(() => world));
  group('Geschichte des Tages:', () => dailyContract(() => world));
  group('Runde:', () => rallyServerContract(() => world));
  group('Eigene Geschichten:', () => creatorContract(() => world));
  group('Konto löschen:', () => deletionContract(() => world));
}
