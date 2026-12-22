import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/formatting/auth_failure_text.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// P74: „Vergessen?“ und der Link aus der Rücksetz-Mail, ohne Widget-Baum.
void main() {
  late FakeAuthRepository auth;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthRepository(initial: const AuthSession.signedOut());
    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
  });

  group('Mail anfordern', () {
    Future<bool> request(String email) {
      container.listen(passwordResetRequestProvider, (_, _) {});
      return container
          .read(passwordResetRequestProvider.notifier)
          .request(email: email);
    }

    test('ohne Adresse geht nichts an den Server', () async {
      expect(await request('   '), isFalse);

      final Object? error = container.read(passwordResetRequestProvider).error;
      expect(error, isA<PasswordResetEmailMissing>());
      expect(authFailureTextKey(error!), 'login.errResetNoEmail');
      expect(auth.passwordResetRequests, isEmpty);
    });

    test('schickt die bereinigte Adresse und merkt sie sich', () async {
      expect(await request('  jan@example.de '), isTrue);

      expect(auth.passwordResetRequests, <String>['jan@example.de']);
      expect(
        container.read(passwordResetRequestProvider).value,
        'jan@example.de',
      );
    });

    test('ein Fehlschlag landet im Zustand', () async {
      auth.passwordResetFailure = const AuthRateLimited();

      expect(await request('jan@example.de'), isFalse);

      expect(
        container.read(passwordResetRequestProvider).error,
        isA<AuthRateLimited>(),
      );
    });
  });

  group('Link aus der Mail', () {
    test('ein gescheiterter Link wird gemeldet', () async {
      container.listen(passwordResetLinkFailureProvider, (_, _) {});
      expect(container.read(passwordResetLinkFailureProvider), isNull);

      auth.emitPasswordResetLinkFailure(const AuthResetLinkInvalid());
      await pumpEventQueue();

      expect(
        container.read(passwordResetLinkFailureProvider),
        isA<AuthResetLinkInvalid>(),
      );
    });

    test('ein später gültiger Link löscht die Meldung', () async {
      container.listen(passwordResetLinkFailureProvider, (_, _) {});
      auth.emitPasswordResetLinkFailure(const AuthResetLinkOtherDevice());
      await pumpEventQueue();

      auth.emitPasswordRecovery();
      await pumpEventQueue();

      expect(container.read(passwordResetLinkFailureProvider), isNull);
    });

    test('dismiss löscht die Meldung', () async {
      container.listen(passwordResetLinkFailureProvider, (_, _) {});
      auth.emitPasswordResetLinkFailure(const AuthResetLinkInvalid());
      await pumpEventQueue();

      container.read(passwordResetLinkFailureProvider.notifier).dismiss();

      expect(container.read(passwordResetLinkFailureProvider), isNull);
    });

    test('jeder Fehlschlag hat einen eigenen Text', () {
      expect(
        authFailureTextKey(const AuthResetLinkInvalid()),
        'auth.resetLink.invalid',
      );
      expect(
        authFailureTextKey(const AuthResetLinkOtherDevice()),
        'auth.resetLink.otherDevice',
      );
      // Kein Netz beim Einlösen sagt dasselbe wie überall.
      expect(
        authFailureTextKey(const AuthBackendUnavailable()),
        'auth.error.network',
      );
    });
  });
}
