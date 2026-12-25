import 'dart:io';

import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// E-982: Ohne Serverdaten zeigt die App nur „FACT konnte nicht starten“. Der
/// Lauf am Simulator war damit grün, obwohl nie eine Seite von FACT zu sehen war.
void main() {
  final String workflow = File('.github/workflows/ios.yml').readAsStringSync();

  String? value(String name) =>
      RegExp('--dart-define=$name=(\\S+)').firstMatch(workflow)?.group(1);

  test(
    'der Bau für den Simulator bekommt Serverdaten, mit denen FACT startet',
    () {
      final SupabaseConfig config = SupabaseConfig(
        url: value(SupabaseConfig.urlVariable) ?? '',
        publishableKey: value(SupabaseConfig.publishableKeyVariable) ?? '',
      );

      expect(config.missingRequirements, isEmpty);
    },
  );

  test('sie sind erfunden und erreichen nie einen echten Server', () {
    expect(
      Uri.parse(value(SupabaseConfig.urlVariable) ?? '').host,
      endsWith('.invalid'),
    );
  });
}
