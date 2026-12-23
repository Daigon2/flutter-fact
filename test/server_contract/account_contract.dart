import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Registrieren, Anmelden, Name und Einstellungen.
void accountContract(World Function() world) {
  late Device anna;
  late String email;
  late String username;
  final String password = newOperationId();

  setUpAll(() async {
    anna = Device(world().stack);
    email = world().emailOf('anna');
    username = world().usernameOf('anna');
    await anna.register(
      email: email,
      password: password,
      // Großbuchstaben nimmt die App an, der Server schreibt sie klein.
      username: username.toUpperCase(),
      homeCity: world().city.id,
    );
  });

  Matcher rejected(String code) => throwsA(
    isA<AuthRequestRejected>().having(
      (AuthRequestRejected f) => f.code,
      'code',
      code,
    ),
  );

  test('nach dem Registrieren gibt es Sitzung, Profil und Namen', () async {
    expect(anna.auth.currentSession(), AuthSession.signedIn(userId: anna.id));
    expect(await anna.auth.accountExists(), isTrue);
    expect(await anna.auth.ownUsername(anna.id), username);
  });

  test('die Heimatstadt aus der Registrierung landet im Konto', () async {
    expect(await anna.auth.claimPendingHomeCity(), HomeCityClaim.stored);
    expect(
      await anna.auth.claimPendingHomeCity(),
      HomeCityClaim.nothingPending,
    );
    final Map<String, Object?> preferences = await anna.client
        .rpc<Map<String, Object?>>(
          'get_account_preferences',
          params: const <String, Object?>{},
        );
    expect(preferences['hometown_city_id'], world().city.id.value);
  });

  test('eine Stadt, die es nicht gibt, sagt der Server als solche', () async {
    final Device device = Device(world().stack);
    await device.auth.signUpWithPassword(
      email: world().emailOf('fern'),
      password: newOperationId(),
      name: world().usernameOf('fern'),
      homeCity: CityId(newOperationId()),
    );
    expect(
      await device.auth.claimPendingHomeCity(),
      HomeCityClaim.cityUnavailable,
    );
  });

  test('die Namensprüfung kennt frei, vergeben, ungültig, gesperrt', () async {
    final Device guest = world().guest;
    expect(await guest.auth.checkUsernameTaken(username), isTrue);
    expect(await guest.auth.checkUsernameTaken('${username}q'), isFalse);
    await expectLater(guest.auth.checkUsernameTaken('ä b'), rejected('22023'));
    await expectLater(
      guest.auth.checkUsernameTaken('admin'),
      rejected(usernameNotAllowedCode),
    );
  });

  test('der Name steht einmal und gehört nur einem', () async {
    await expectLater(
      anna.auth.setUsername(userId: anna.id, username: '${username}q'),
      rejected('55000'),
    );
    final Device other = Device(world().stack);
    await other.auth.signUpWithPassword(
      email: world().emailOf('ohnename'),
      password: newOperationId(),
      name: username,
    );
    await expectLater(other.auth.claimPendingUsername(), rejected('23505'));
    expect(await other.auth.ownUsername(other.id), isNull);
    await expectLater(
      other.auth.setUsername(userId: other.id, username: 'admin'),
      rejected(usernameNotAllowedCode),
    );
    final String free = world().usernameOf('frei');
    await other.auth.setUsername(userId: other.id, username: free);
    expect(await other.auth.ownUsername(other.id), free);
  });

  // P117, J112: die App sagt in beiden Fällen dasselbe, weil der Server es tut.
  test(
    'eine neue Bestätigungsmail verrät nicht, ob es das Konto gibt',
    () async {
      final Device device = Device(world().stack);
      await device.auth.resendConfirmationMail(email: email);
      await device.auth.resendConfirmationMail(
        email: world().emailOf('niemand'),
      );
    },
  );

  test('was GoTrue ablehnt, kommt als der passende Fehler an', () async {
    final Device device = Device(world().stack);
    Future<AuthSession> signUp(String email, String password) => device.auth
        .signUpWithPassword(email: email, password: password, name: 'egal_qx');

    await expectLater(
      signUp(email, newOperationId()),
      throwsA(isA<AuthEmailAlreadyRegistered>()),
    );
    await expectLater(
      signUp(world().emailOf('kurz'), 'abc'),
      throwsA(isA<AuthPasswordRejected>()),
    );
    await expectLater(
      signUp('keine-adresse', newOperationId()),
      throwsA(isA<AuthInvalidEmail>()),
    );
    await expectLater(
      device.auth.signInWithPassword(email: email, password: 'falsch'),
      throwsA(isA<AuthInvalidCredentials>()),
    );
    expect(device.auth.currentSession().isSignedIn, isFalse);
  });

  test('abmelden und auf einem zweiten Handy wieder anmelden', () async {
    final Device second = Device(world().stack);
    final AuthSession session = await second.auth.signInWithPassword(
      email: email,
      password: password,
    );
    expect(session.userId, anna.id);
    await second.client.auth.refreshSession();
    expect(await second.auth.ownUsername(anna.id), username);

    await second.auth.signOut();
    expect(second.auth.currentSession().isSignedIn, isFalse);
    await expectLater(
      second.auth.ownUsername(anna.id),
      throwsA(isA<AuthRequestRejected>()),
    );
  });

  test('ein neues Kennwort gilt, dasselbe noch einmal nicht', () async {
    final Device device = Device(world().stack);
    final String address = world().emailOf('kennwort');
    final String first = newOperationId();
    await device.auth.signUpWithPassword(
      email: address,
      password: first,
      name: world().usernameOf('kennwort'),
    );
    await expectLater(
      device.auth.updatePassword(first),
      throwsA(isA<AuthPasswordRejected>()),
    );
    final String next = newOperationId();
    await device.auth.updatePassword(next);
    await expectLater(
      device.auth.signInWithPassword(email: address, password: first),
      throwsA(isA<AuthInvalidCredentials>()),
    );
    await device.auth.signInWithPassword(email: address, password: next);
  });

  test('der Link aus der Passwort-Mail meldet an, aber nur einmal', () async {
    final Device device = Device(world().stack);
    final String address = world().emailOf('vergessen');
    await device.auth.signUpWithPassword(
      email: address,
      password: newOperationId(),
      name: world().usernameOf('vergessen'),
    );
    final String account = device.id;
    await device.auth.signOut();

    await device.auth.requestPasswordReset(email: address);
    final Uri link = await world().stack.followMailTo(address);
    expect(isPasswordResetLink(link), isTrue);

    // Ein anderes Handy kennt das Gegenstück zum Code nicht.
    final Device other = Device(world().stack);
    final Future<AuthFailure> refused = other.auth
        .passwordResetLinkFailures()
        .first;
    other.resetLinks.offer(link);
    expect(await refused, isA<AuthResetLinkOtherDevice>());

    final Future<void> recovered = device.auth.passwordRecoveries().first;
    final Future<AuthFailure> second = device.auth
        .passwordResetLinkFailures()
        .first;
    device.resetLinks.offer(link);
    await recovered;
    expect(device.id, account);
    final String next = newOperationId();
    await device.auth.updatePassword(next);
    device.resetLinks.offer(link);
    expect(await second, isA<AuthFailure>());

    await device.auth.signOut();
    await device.auth.signInWithPassword(email: address, password: next);
  });

  test('das Löschen lehnt der Server ab, solange P79 fehlt', () async {
    await expectLater(anna.auth.deleteAccount(), rejected('PGRST202'));
    expect(await anna.auth.accountExists(), isTrue);
  });
}
