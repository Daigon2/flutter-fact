import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/signup_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_claim_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// Wann der Name aus der Registrierung nachgetragen wird (E-555). Was dabei
/// passiert, steht in `supabase_auth_remote_data_source_test.dart`.
void main() {
  late FakeAuthRepository auth;

  ProviderContainer start({AuthSession? session}) {
    auth = FakeAuthRepository(
      initial: session ?? const AuthSession.signedOut(),
    );
    addTearDown(auth.close);
    final ProviderContainer container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    return container..listen<void>(usernameClaimProvider, (_, _) {});
  }

  AuthSession user(String id) => AuthSession.signedIn(userId: id);

  test('jeder Weg in eine Sitzung zählt, auch der Link aus der Mail', () async {
    // Der Link „Passwort vergessen“ und Google melden sich nur über den Strom.
    start();
    auth.emit(user('a'));
    await pumpEventQueue();
    auth.emit(user('a'));
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 1);

    auth
      ..emit(const AuthSession.signedOut())
      ..emit(user('b'));
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 2);
  });

  test('ein Start mit bestehender Sitzung holt es nach', () async {
    start(session: user('a'));
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 1);
  });

  test('abgemeldet passiert nichts', () async {
    start();
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 0);
  });

  test('danach zeigt das Profil den Namen ohne Neustart', () async {
    final ProviderContainer container = start();
    container.listen(ownUsernameProvider('a'), (_, _) {});
    await pumpEventQueue();
    expect(container.read(ownUsernameProvider('a')).value, isNull);

    auth
      ..ownUsernames['a'] = 'jan'
      ..emit(user('a'));
    await pumpEventQueue();
    expect(container.read(ownUsernameProvider('a')).value, 'jan');
  });

  test('ist der Name bekannt, geht keine Anfrage hinaus', () async {
    final ProviderContainer container = start();
    await container.read(lastUsernameStoreProvider).write('a', 'jan');
    auth.emit(user('a'));
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 0);
  });

  test('ohne Netz folgt der nächste Versuch mit der Verbindung', () async {
    final ProviderContainer container = start();
    auth
      ..claimPendingUsernameFailure = const AuthBackendUnavailable()
      ..emit(user('a'));
    await pumpEventQueue();
    expect(container.read(authSessionProvider), user('a'));

    auth.claimPendingUsernameFailure = null;
    container.read(loadRecoveryProvider).retryNow();
    await pumpEventQueue();
    expect(auth.claimPendingUsernameCount, 2);
  });

  test('ein vergebener Name wird nicht noch einmal versucht', () async {
    final ProviderContainer container = start();
    auth
      ..claimPendingUsernameFailure = const AuthRequestRejected(code: '23505')
      ..emit(user('a'));
    await pumpEventQueue();
    expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
  });

  test('eine Registrierung mit sofortiger Sitzung schreibt ihn selbst, und '
      'nur einmal', () async {
    final ProviderContainer container = start()
      ..listen(signupProvider, (_, _) {});
    auth.signUpGate = Completer<void>();
    final Future<bool> submitted = container
        .read(signupProvider.notifier)
        .submit(
          email: 'jan@example.de',
          password: 'geheim',
          username: 'jan',
          usernameStatus: UsernameStatus.ok,
          termsAccepted: true,
          ageConfirmed: true,
        );
    // Die Sitzung kommt über den Strom, bevor die Antwort da ist.
    auth.emit(user(auth.userId));
    await pumpEventQueue();
    auth.signUpGate!.complete();
    expect(await submitted, isTrue);
    await pumpEventQueue();

    expect(auth.setUsernameCount, 1);
    expect(auth.claimPendingUsernameCount, 0);
  });
}
