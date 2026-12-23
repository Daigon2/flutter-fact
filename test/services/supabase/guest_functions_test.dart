import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Fußweg und Adresssuche erfahren nicht, wer angemeldet ist (P41, P109).
void main() {
  test('nur der öffentliche Schlüssel geht mit, nie eine Sitzung', () {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        supabaseConfigProvider.overrideWithValue(
          const SupabaseConfig(
            url: 'https://projekt.test',
            publishableKey: 'sb_publishable_test',
          ),
        ),
        // Wer hier fragt, bekäme auch die Sitzung.
        supabaseClientProvider.overrideWith(
          (ref) => throw StateError('kein Client mit Sitzung'),
        ),
      ],
    );
    addTearDown(container.dispose);

    final FunctionsClient functions = container.read(guestFunctionsProvider);

    expect(functions.headers['apikey'], 'sb_publishable_test');
    expect(
      functions.headers.keys.map((String key) => key.toLowerCase()),
      isNot(contains('authorization')),
    );
  });
}
