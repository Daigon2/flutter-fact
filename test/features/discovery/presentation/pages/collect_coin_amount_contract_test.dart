import 'dart:io';

import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Zahl im Münzflug muss die sein, die `collect_fact` gutschreibt.
///
/// Die Animation läuft vor der Antwort des Servers, die Zahl steht deshalb
/// als Konstante in `MapPage`. Ändert jemand die Regel `discover` in einer
/// Migration, fällt dieser Test, statt dass die App still eine falsche Zahl
/// zeigt (der Fehler der Quelle, E-06).
void main() {
  test('collectCoinAmount ist die zuletzt konfigurierte discover-Regel', () {
    final List<File> migrations =
        Directory('supabase/migrations')
            .listSync()
            .whereType<File>()
            .where((File f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    final RegExp call = RegExp(
      r'select\s+private\.configure_discovery_reward_rule\(\s*(\d+)\s*,',
    );
    int? coins;
    for (final File file in migrations) {
      for (final RegExpMatch match in call.allMatches(
        file.readAsStringSync(),
      )) {
        coins = int.parse(match.group(1)!);
      }
    }

    expect(coins, isNotNull, reason: 'keine discover-Regel in den Migrationen');
    expect(MapPage.collectCoinAmount, coins);
  });
}
