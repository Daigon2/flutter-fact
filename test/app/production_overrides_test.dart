import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/key_value_first_launch_store.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/services/diagnostics/console_diagnostic_sink.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_notifiers.dart';

/// P19: die Overrides des Betriebs tragen einen `ProviderContainer` ohne
/// Widget-Baum und ohne Flutter-Bindung.
///
/// Absichtlich eine eigene Datei: `bootstrap_test.dart` initialisiert die
/// Test-Bindung für die ganze Datei, und `flutter test` startet jede Datei in
/// einem eigenen Isolat. Nur hier ist also wirklich keine Bindung da, so wie
/// bei einem Hintergrunddienst, der ohne `runApp` startet.
void main() {
  test('ohne Widget und ohne Bindung lesen die Kern-Provider ihre Werte', () {
    expect(
      () => WidgetsBinding.instance,
      throwsA(anything),
      reason: 'der Test gilt nur, solange keine Bindung existiert',
    );

    final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
      KeyValueFirstLaunchStore.storageKey: true,
      KeyValueCollectedFactsStore.storageKey: '[7,3]',
    });
    final container = ProviderContainer(
      overrides: [
        ...productionOverrides(
          preferences: preferences,
          passwordResetLinks: PasswordResetLinkInbox(),
        ),
        authSessionProvider.overrideWith(SignedOutSession.new),
      ],
    );
    addTearDown(container.dispose);

    expect(
      container.read(diagnosticSinkProvider),
      isA<ConsoleDiagnosticSink>(),
    );
    expect(container.read(firstLaunchStoreProvider).hasLaunched(), isTrue);
    expect(
      container.read(collectedFactsStoreProvider).readCollectedFacts(),
      const <FactId>[FactId(7), FactId(3)],
    );
    expect(container.read(activeHuntStoreProvider).readActiveHunt(), isNull);
  });

  test('dieselbe Liste trägt zwei Container, jeder mit eigenen Instanzen', () {
    // Ein Hintergrunddienst baut seinen eigenen Container neben dem der App.
    // `overrideWith` bleibt je Container faul und getrennt; ein geteilter
    // Speicher-Adapter wäre ein zweiter Besitzer desselben Zustands.
    final overrides = productionOverrides(
      preferences: InMemoryKeyValueStore(),
      passwordResetLinks: PasswordResetLinkInbox(),
    );
    final first = ProviderContainer(
      overrides: [
        ...overrides,
        authSessionProvider.overrideWith(SignedOutSession.new),
      ],
    );
    final second = ProviderContainer(
      overrides: [
        ...overrides,
        authSessionProvider.overrideWith(SignedOutSession.new),
      ],
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    expect(
      first.read(activeHuntStoreProvider),
      isNot(same(second.read(activeHuntStoreProvider))),
    );
  });
}
