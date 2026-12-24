import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/home_city_claim_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fake_auth_repository.dart';

/// Wann der Heimatort nachgetragen wird (P12b). Was dabei passiert, steht in
/// `supabase_auth_home_city_test.dart`.
void main() {
  late FakeAuthRepository auth;
  late _Sink sink;

  setUp(() => sink = _Sink());
  tearDown(() => auth.close());

  ProviderContainer start({AuthSession? session}) {
    auth = FakeAuthRepository(
      initial: session ?? const AuthSession.signedOut(),
    );
    final ProviderContainer container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        diagnosticSinkProvider.overrideWithValue(sink),
      ],
    );
    addTearDown(container.dispose);
    container.listen<void>(homeCityClaimProvider, (_, _) {});
    return container;
  }

  AuthSession user(String id) => AuthSession.signedIn(userId: id);

  test('abgemeldet passiert nichts', () async {
    start();
    await pumpEventQueue();

    expect(auth.claimPendingHomeCityCount, 0);
  });

  test('eine Anmeldung löst genau einen Versuch aus', () async {
    start();
    auth.emit(user('a'));
    await pumpEventQueue();
    // Token-Erneuerung: dieselbe Kennung noch einmal.
    auth.emit(user('a'));
    await pumpEventQueue();

    expect(auth.claimPendingHomeCityCount, 1);
  });

  test('ein Start mit bestehender Sitzung holt den Versuch nach', () async {
    // Der Fall nach einer Registrierung ohne E-Mail-Bestätigung: es folgt
    // monatelang keine Anmeldung mehr.
    start(session: user('a'));
    await pumpEventQueue();

    expect(auth.claimPendingHomeCityCount, 1);
  });

  test('ein anderes Konto bekommt seinen eigenen Versuch', () async {
    start(session: user('a'));
    await pumpEventQueue();
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expect(auth.claimPendingHomeCityCount, 1);

    auth.emit(user('b'));
    await pumpEventQueue();
    expect(auth.claimPendingHomeCityCount, 2);
  });

  test('ein Fehlschlag lässt die Anmeldung stehen und wird gemeldet', () async {
    final ProviderContainer container = start();
    auth
      ..claimPendingHomeCityFailure = const AuthBackendUnavailable(
        code: 'timeout',
      )
      ..emit(user('a'));
    await pumpEventQueue();

    expect(container.read(authSessionProvider), user('a'));
    expect(sink.events.single.name, HomeCityClaimEvents.failed);
    expect(sink.events.single.attributes, <String, String>{'code': 'timeout'});

    // Und die nächste Anmeldung versucht es wieder.
    auth
      ..claimPendingHomeCityFailure = null
      ..emit(const AuthSession.signedOut())
      ..emit(user('a'));
    await pumpEventQueue();
    expect(auth.claimPendingHomeCityCount, 2);
    expect(sink.events, hasLength(1));
  });

  test('ohne Netz folgt der nächste Versuch mit der Verbindung, aber nicht '
      'für ein anderes Konto', () async {
    final ProviderContainer container = start();
    auth
      ..claimPendingHomeCityFailure = const AuthBackendUnavailable()
      ..emit(user('a'));
    await pumpEventQueue();
    auth.claimPendingHomeCityFailure = null;
    container.read(loadRecoveryProvider).retryNow();
    await pumpEventQueue();
    expect(auth.claimPendingHomeCityCount, 2);

    auth
      ..claimPendingHomeCityFailure = const AuthBackendUnavailable()
      ..emit(const AuthSession.signedOut())
      ..emit(user('b'));
    await pumpEventQueue();
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
  });

  test('eine Absage des Servers wird nicht wiederholt', () async {
    final ProviderContainer container = start();
    auth
      ..claimPendingHomeCityFailure = const AuthRequestRejected(code: '42501')
      ..emit(user('a'));
    await pumpEventQueue();
    expect(container.read(loadRecoveryProvider).isWaiting, isFalse);
  });

  test('eine nicht mehr wählbare Stadt wird gemeldet', () async {
    start();
    auth
      ..homeCityClaim = HomeCityClaim.cityUnavailable
      ..emit(user('a'));
    await pumpEventQueue();

    expect(sink.events.single.name, HomeCityClaimEvents.cityUnavailable);
  });
}

class _Sink implements DiagnosticSink {
  final List<DiagnosticEvent> events = <DiagnosticEvent>[];

  @override
  void report(DiagnosticEvent event) => events.add(event);
}
