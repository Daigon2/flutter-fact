import 'dart:async';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// E-330: der Name im Pass überlebt einen Start ohne Netz (P117).
void main() {
  late InMemoryKeyValueStore device;
  late FakeAuthRepository auth;
  late ProviderContainer container;

  setUp(() {
    device = InMemoryKeyValueStore();
    auth = FakeAuthRepository(initial: const AuthSession.signedIn(userId: 'a'))
      ..ownUsernames['a'] = 'janek';
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        lastUsernameStoreProvider.overrideWithValue(
          KeyValueLastUsernameStore(device),
        ),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
  });

  String? stored(String account) =>
      container.read(lastUsernameStoreProvider).read(account);

  test('der gelesene Name wird je Konto gemerkt', () async {
    await container.read(ownUsernameProvider('a').future);
    await pumpEventQueue();

    expect(stored('a'), 'janek');
    expect(stored('b'), isNull);
  });

  test('hat das Konto keinen Namen, vergisst das Gerät den alten', () async {
    await container.read(lastUsernameStoreProvider).write('a', 'alt');
    auth.ownUsernames['a'] = null;

    await container.read(ownUsernameProvider('a').future);
    await pumpEventQueue();

    expect(stored('a'), isNull);
  });

  test('eine Antwort nach dem Abmelden schreibt nichts mehr', () async {
    container.listen(authSessionProvider, (_, _) {});
    auth.ownUsernameGate = Completer<void>();
    container.listen(ownUsernameProvider('a'), (_, _) {});
    await pumpEventQueue();

    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    auth.ownUsernameGate!.complete();
    await pumpEventQueue();

    expect(stored('a'), isNull);
  });
}
