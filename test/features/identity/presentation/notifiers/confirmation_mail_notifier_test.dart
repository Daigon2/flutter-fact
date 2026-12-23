import 'dart:async';

import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// P117, J112: die Bestätigungsmail noch einmal schicken, ohne Widget-Baum.
void main() {
  late FakeAuthRepository auth;
  late ProviderContainer container;
  late DateTime now;

  setUp(() {
    auth = FakeAuthRepository();
    now = DateTime.utc(2026, 12, 23, 12);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        confirmationMailClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
  });

  Duration remaining(String address) =>
      container.read(confirmationMailLockProvider.notifier).remaining(address);

  /// Hält den Notifier wach wie eine offene Seite.
  ProviderSubscription<Object?> openPage() =>
      container.listen(confirmationMailProvider, (_, _) {});

  Future<bool> resend(String email) =>
      container.read(confirmationMailProvider.notifier).resend(email: email);

  test('schickt die Mail und sperrt eine Minute', () async {
    openPage();

    expect(await resend('jan@example.de'), isTrue);

    expect(auth.confirmationMails, <String>['jan@example.de']);
    expect(container.read(confirmationMailProvider).value, 'jan@example.de');
    expect(remaining('jan@example.de'), const Duration(minutes: 1));
  });

  test('solange die Sperre läuft, geht keine zweite Mail raus', () async {
    openPage();
    await resend('jan@example.de');

    now = now.add(const Duration(seconds: 59));
    expect(await resend('jan@example.de'), isFalse);
    expect(auth.confirmationMails, hasLength(1));

    now = now.add(const Duration(seconds: 1));
    expect(remaining('jan@example.de'), Duration.zero);
    expect(await resend('jan@example.de'), isTrue);
    expect(auth.confirmationMails, hasLength(2));
  });

  test('die Sperre übersteht das Verlassen der Seite', () async {
    final ProviderSubscription<Object?> page = openPage();
    await resend('jan@example.de');
    page.close();
    await container.pump();

    now = now.add(const Duration(seconds: 20));
    openPage();

    // Die Meldung gehört zur Seite, die Sperre nicht.
    expect(container.read(confirmationMailProvider).value, isNull);
    expect(remaining('jan@example.de'), const Duration(seconds: 40));
    expect(await resend('jan@example.de'), isFalse);
    expect(auth.confirmationMails, hasLength(1));
  });

  test('wer mitten im Senden geht, findet die Sperre trotzdem vor', () async {
    auth.confirmationMailGate = Completer<void>();
    final ProviderSubscription<Object?> page = openPage();
    final Future<bool> sending = resend('jan@example.de');
    page.close();
    await container.pump();

    expect(remaining('jan@example.de'), const Duration(minutes: 1));

    auth.confirmationMailGate!.complete();
    await sending;
    expect(remaining('jan@example.de'), const Duration(minutes: 1));
  });

  test('ohne Netz ist nichts rausgegangen, also auch keine Sperre', () async {
    auth.confirmationMailFailure = const AuthBackendUnavailable();
    openPage();

    expect(await resend('jan@example.de'), isFalse);

    expect(
      container.read(confirmationMailProvider).error,
      isA<AuthBackendUnavailable>(),
    );
    expect(remaining('jan@example.de'), Duration.zero);
  });

  test('bremst der Server, bleibt die Sperre stehen', () async {
    auth.confirmationMailFailure = const AuthRateLimited();
    openPage();

    expect(await resend('jan@example.de'), isFalse);

    expect(
      container.read(confirmationMailProvider).error,
      isA<AuthRateLimited>(),
    );
    expect(remaining('jan@example.de'), const Duration(minutes: 1));
  });

  test('die Sperre gilt je Adresse, egal wie sie geschrieben ist', () async {
    openPage();
    await resend('jan@example.de');

    expect(remaining(' Jan@Example.de '), const Duration(minutes: 1));
    expect(remaining('andere@example.de'), Duration.zero);
    expect(await resend('andere@example.de'), isTrue);
  });

  test('eine zurückgestellte Uhr sperrt niemanden aus', () async {
    openPage();
    await resend('jan@example.de');

    now = now.subtract(const Duration(days: 1));

    expect(remaining('jan@example.de'), Duration.zero);
  });
}
