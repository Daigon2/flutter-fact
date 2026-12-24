import 'dart:async';

import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/domain/password_length.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/new_password_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// Neues Passwort, Reset-Merker und Abmelden (P40), ohne Widget-Baum.
void main() {
  late FakeAuthRepository auth;
  late InMemoryFirstLaunchStore firstLaunch;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthRepository(
      initial: const AuthSession.signedIn(userId: 'user-1'),
    );
    firstLaunch = InMemoryFirstLaunchStore(hasLaunched: true);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        firstLaunchStoreProvider.overrideWithValue(firstLaunch),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
  });

  group('Neues Passwort speichern', () {
    Future<bool> save(String password, String repeat) {
      container.listen(newPasswordProvider, (_, _) {});
      return container
          .read(newPasswordProvider.notifier)
          .save(password: password, repeat: repeat);
    }

    test('fünf Zeichen sind zu kurz, sechs reichen', () async {
      expect(await save('12345', '12345'), isFalse);
      expect(
        container.read(newPasswordProvider).error,
        isA<NewPasswordTooShort>().having(
          (NewPasswordTooShort error) => error.minLength,
          'minLength',
          6,
        ),
      );
      expect(auth.updatedPasswords, isEmpty);

      expect(await save('123456', '123456'), isTrue);
      expect(auth.updatedPasswords, <String>['123456']);
    });

    test('mehr als 72 Bytes gehen nicht an den Server (P121, E-691)', () async {
      final String umlauts = 'ä' * 37;
      expect(await save(umlauts, umlauts), isFalse);
      expect(container.read(newPasswordProvider).error, isA<PasswordTooLong>());
      expect(auth.updatedPasswords, isEmpty);

      expect(await save('a' * 72, 'a' * 72), isTrue);
    });

    test('drei Emojis sind drei Zeichen, wie der Server zählt', () async {
      expect(await save('🔑🔑🔑', '🔑🔑🔑'), isFalse);
      expect(
        container.read(newPasswordProvider).error,
        isA<NewPasswordTooShort>(),
      );
    });

    test('verschiedene Eingaben gehen nicht an den Server', () async {
      expect(await save('geheim1', 'geheim2'), isFalse);

      expect(
        container.read(newPasswordProvider).error,
        isA<NewPasswordMismatch>(),
      );
      expect(auth.updatedPasswords, isEmpty);
    });

    test('eine Ablehnung des Servers steht im Fehlerkanal', () async {
      auth.updatePasswordFailure = const AuthPasswordRejected();

      expect(await save('geheim1', 'geheim1'), isFalse);
      expect(
        container.read(newPasswordProvider).error,
        isA<AuthPasswordRejected>(),
      );
    });

    test('ein zweiter Tipp während des Speicherns schickt nichts', () async {
      auth.updatePasswordGate = Completer<void>();
      final Future<bool> first = save('geheim1', 'geheim1');

      expect(await save('geheim1', 'geheim1'), isFalse);
      auth.updatePasswordGate!.complete();

      expect(await first, isTrue);
      expect(auth.updatedPasswords, hasLength(1));
    });
  });

  group('Reset-Merker', () {
    test('steht ab dem Ereignis und fällt mit finish', () async {
      expect(container.read(passwordRecoveryProvider), isFalse);

      auth.emitPasswordRecovery();
      await pumpEventQueue();
      expect(container.read(passwordRecoveryProvider), isTrue);

      container.read(passwordRecoveryProvider.notifier).finish();
      expect(container.read(passwordRecoveryProvider), isFalse);
    });

    test('fällt mit dem Ende der Sitzung, damit das nächste Konto nicht auf '
        '„Neues Passwort“ landet', () async {
      container.listen(passwordRecoveryProvider, (_, _) {});
      auth.emitPasswordRecovery();
      await pumpEventQueue();

      auth.emit(const AuthSession.signedOut());
      await pumpEventQueue();

      expect(container.read(passwordRecoveryProvider), isFalse);
    });
  });

  test('Abmelden vergisst den Erstlauf und beendet die Sitzung', () async {
    container.listen(authSessionProvider, (_, _) {});

    await container.read(signOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(auth.signOutCount, 1);
    expect(container.read(authSessionProvider).isSignedIn, isFalse);
    expect(firstLaunch.hasLaunched(), isFalse);
    expect(container.read(signOutProvider), isFalse);
  });
}
