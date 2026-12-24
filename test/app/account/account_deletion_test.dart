import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/app/onboarding/key_value_tutorial_store.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/key_value_first_launch_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/settings/data/key_value_text_size_store.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/creator/fake_photos.dart';
import '../../features/identity/fake_auth_repository.dart';

/// Konto löschen (P14), gegen denselben Gerätespeicher wie im Betrieb.
void main() {
  late InMemoryKeyValueStore device;
  late FakeAuthRepository auth;
  final FakePhotoFiles photos = FakePhotoFiles();
  late ProviderContainer container;

  final String own = KeyValueCollectedFactsStore.storageKeyFor('user-1');
  final String other = KeyValueCollectedFactsStore.storageKeyFor('user-2');
  const String pending = KeyValueAccountDeletionMarker.storageKey;

  const AuthBackendUnavailable noNetwork = AuthBackendUnavailable(
    code: 'timeout',
  );

  String? stored(String key) => device.readString(key);

  /// Startet die App-Verdrahtung. [marker] ist ein Löschen, das vor diesem
  /// Start offen blieb.
  void start({
    AuthSession session = const AuthSession.signedIn(userId: 'user-1'),
    String? marker,
    FakeAuthRepository? server,
    bool inAppDeletion = true,
  }) {
    device = InMemoryKeyValueStore(<String, Object>{
      // Dem Gast und dem Gerät.
      KeyValueCollectedFactsStore.storageKey: '[9]',
      KeyValueTextSizeStore.storageKey: 'large',
      KeyValueTutorialStore.storageKey: true,
      // Dem Konto. Kein Abgleich hat je etwas bestätigt.
      own: '[1,2]',
      KeyValueActiveHuntStore.storageKey: '{}',
      // Einem anderen Konto am selben Gerät.
      other: '[3]',
      KeyValueFirstLaunchStore.storageKey: true,
      pending: ?marker,
    });
    auth = server ?? FakeAuthRepository(initial: session);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        inAppAccountDeletionProvider.overrideWithValue(inAppDeletion),
        firstLaunchStoreProvider.overrideWithValue(
          KeyValueFirstLaunchStore(device),
        ),
        activeHuntStoreProvider.overrideWithValue(
          KeyValueActiveHuntStore(device),
        ),
        collectedFactsAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueCollectedFactsStore(device, account: account),
        ),
        accountDataWipeProvider.overrideWithValue(
          (
            String userId, {
            required Set<int> confirmed,
            bool keepUnconfirmed = true,
          }) => wipeAccountData(
            device,
            userId,
            confirmed: confirmed,
            keepUnconfirmed: keepUnconfirmed,
          ),
        ),
        accountDeletionMarkerProvider.overrideWithValue(
          KeyValueAccountDeletionMarker(device),
        ),
        photoFilesProvider.overrideWithValue(photos),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
    container
      ..listen<void>(accountDataWipeGuardProvider, (_, _) {})
      ..listen<void>(accountDeletionFollowUpProvider, (_, _) {});
  }

  AccountDeletionStatus status() => container.read(accountDeletionProvider);

  Future<void> delete() async {
    await container.read(accountDeletionProvider.notifier).delete();
    await pumpEventQueue();
  }

  void expectAccountGone() {
    expect(stored(own), isNull, reason: 'Sammlung samt unbestätigter Funde');
    expect(stored(KeyValueActiveHuntStore.storageKey), isNull);
    expect(stored(pending), isNull);
    expect(container.read(authSessionProvider).isSignedIn, isFalse);
    expect(stored(other), '[3]', reason: 'anderes Konto');
    expect(stored(KeyValueCollectedFactsStore.storageKey), '[9]');
    expect(stored(KeyValueTextSizeStore.storageKey), 'large');
    expect(device.readBool(KeyValueTutorialStore.storageKey), isTrue);
  }

  void expectNothingTouched() {
    expect(stored(own), '[1,2]');
    expect(stored(KeyValueActiveHuntStore.storageKey), '{}');
    expect(container.read(authSessionProvider).userId, 'user-1');
    expect(auth.signOutCount, 0);
  }

  // P73: bis Dairens neuer Löschweg live ist (D10), darf nichts in der App
  // den alten Server-Aufruf erreichen, auch kein Aufruf am Knopf vorbei.
  group('Schalter aus (P73)', () {
    test('der Standard ist aus, solange D10 offen ist', () {
      expect(inAppAccountDeletionLive, isFalse);
      final ProviderContainer plain = ProviderContainer();
      addTearDown(plain.dispose);
      expect(plain.read(inAppAccountDeletionProvider), isFalse);
    });

    test('delete() fragt den Server nicht und rührt nichts an', () async {
      start(inAppDeletion: false);
      await delete();

      expect(status(), AccountDeletionStatus.idle);
      expect(auth.deleteAccountCount, 0);
      expect(auth.accountExistsCount, 0);
      expect(stored(pending), isNull);
      expectNothingTouched();
    });
  });

  group('Erfolg', () {
    test('meldet ab und lässt vom Konto nichts am Gerät', () async {
      start();
      // C4 (P127): auch das Foto am Entwurf.
      await photos.keep('user-1', Uint8List(1));
      await delete();

      expect(photos.files, isEmpty);
      expect(status(), AccountDeletionStatus.deleted);
      expect(auth.deleteAccountCount, 1);
      expect(auth.signOutCount, 1);
      expectAccountGone();
      // Danach ist man Gast am Anfang, wie nach dem Abmelden.
      expect(device.readBool(KeyValueFirstLaunchStore.storageKey), isNull);
      expect(container.read(collectedFactsProvider), <FactId>[const FactId(9)]);
    });

    test('auf einem anderen Gerät schon gelöscht: räumt genauso auf', () async {
      start();
      auth.accountIsThere = false;
      await delete();

      expect(status(), AccountDeletionStatus.deleted);
      // Eine fehlende Profilzeile allein beweist nichts: der Login könnte
      // noch bestehen. Bestätigen muss es der Server.
      expect(auth.deleteAccountCount, 1);
      expectAccountGone();
    });

    test('ohne Profil und ohne Bestätigung heißt es nicht gelöscht', () async {
      start();
      auth
        ..accountIsThere = false
        ..deleteAccountFailure = noNetwork;
      await delete();

      expect(status(), AccountDeletionStatus.unknown);
      expectNothingTouched();
      expect(stored(pending), 'user-1');
    });

    test('„gelöscht“ steht erst da, wenn am Gerät nichts mehr liegt', () async {
      start();
      final List<String?> leftovers = <String?>[];
      container.listen<AccountDeletionStatus>(accountDeletionProvider, (
        _,
        AccountDeletionStatus next,
      ) {
        if (next == AccountDeletionStatus.deleted) {
          leftovers.addAll(<String?>[
            stored(own),
            stored(KeyValueActiveHuntStore.storageKey),
          ]);
        }
      });
      await delete();

      expect(leftovers, <String?>[null, null]);
    });

    test('das nächste Konto sieht nichts vom gelöschten', () async {
      start();
      await delete();
      auth.emit(const AuthSession.signedIn(userId: 'user-3'));
      await pumpEventQueue();

      expect(container.read(collectedFactsProvider), isEmpty);
      expect(container.read(activeHuntProvider), isNull);
    });

    test('die Merkung steht, bevor der Auftrag hinausgeht', () async {
      start();
      auth.deleteAccountGate = Completer<void>();
      unawaited(container.read(accountDeletionProvider.notifier).delete());
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.running);
      expect(stored(pending), 'user-1');
      expectNothingTouched();

      // Ein zweiter Tipp startet nichts, und wegklicken geht nicht.
      unawaited(container.read(accountDeletionProvider.notifier).delete());
      container.read(accountDeletionProvider.notifier).acknowledge();
      await pumpEventQueue();
      expect(status(), AccountDeletionStatus.running);
      expect(auth.deleteAccountCount, 1);

      auth.deleteAccountGate!.complete();
      await pumpEventQueue();
      expect(status(), AccountDeletionStatus.deleted);
      container.read(accountDeletionProvider.notifier).acknowledge();
      expect(status(), AccountDeletionStatus.idle);
    });

    testWidgets('ein Server, der auf das Abmelden nicht antwortet, hält '
        'höchstens vier Sekunden auf', (WidgetTester tester) async {
      start(server: _SilentSignOut());
      unawaited(container.read(accountDeletionProvider.notifier).delete());
      await tester.pump(const Duration(seconds: 3));
      expect(status(), AccountDeletionStatus.running);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(status(), AccountDeletionStatus.deleted);
      expectAccountGone();
    });
  });

  group('Kein Erfolg', () {
    test('ohne Netz geht gar kein Auftrag hinaus', () async {
      start();
      auth.accountExistsFailures.add(noNetwork);
      await delete();

      expect(status(), AccountDeletionStatus.offline);
      expect(auth.deleteAccountCount, 0);
      expect(stored(pending), isNull);
      expectNothingTouched();
    });

    test('lehnt der Server ab, besteht das Konto, und ein neuer Versuch '
        'geht', () async {
      start();
      auth.deleteAccountFailure = const AuthRequestRejected(code: '57014');
      await delete();

      expect(status(), AccountDeletionStatus.notDeleted);
      expect(stored(pending), isNull);
      expectNothingTouched();

      auth.deleteAccountFailure = null;
      await delete();
      expect(status(), AccountDeletionStatus.deleted);
      expectAccountGone();
    });

    test('mit Redaktionsrolle bleibt alles, mit eigener Meldung', () async {
      start();
      auth.deleteAccountFailure = const AuthAccountHasRole(code: '55000');
      await delete();

      expect(status(), AccountDeletionStatus.hasRole);
      expect(stored(pending), isNull);
      expectNothingTouched();
    });

    test('ein Gast löst nichts aus', () async {
      start(session: const AuthSession.signedOut());
      await delete();

      expect(status(), AccountDeletionStatus.idle);
      expect(auth.accountExistsCount, 0);
      expect(auth.deleteAccountCount, 0);
    });
  });

  group('Die Antwort ging verloren', () {
    test('das Konto ist weg: gilt als gelöscht', () async {
      start();
      auth
        ..deleteAccountFailure = noNetwork
        ..deletesDespiteFailure = true;
      await delete();

      expect(status(), AccountDeletionStatus.deleted);
      expectAccountGone();
    });

    test('das Konto ist noch da: gilt als nicht gelöscht', () async {
      start();
      auth.deleteAccountFailure = noNetwork;
      await delete();

      expect(status(), AccountDeletionStatus.notDeleted);
      expect(stored(pending), isNull);
      expectNothingTouched();
    });

    test('auch Nachfragen scheitert: nichts behaupten, nichts löschen, '
        'später klären', () async {
      start();
      auth
        ..deleteAccountFailure = noNetwork
        ..deletesDespiteFailure = true
        ..accountExistsFailures.addAll(<Object?>[null, noNetwork]);
      await delete();

      expect(status(), AccountDeletionStatus.unknown);
      expect(stored(pending), 'user-1');
      expectNothingTouched();

      // Die App kommt mit Netz wieder nach vorn.
      auth.deleteAccountFailure = null;
      container.read(appForegroundProvider.notifier)
        ..apply(AppLifecycleState.paused)
        ..apply(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.deleted);
      expectAccountGone();
    });

    test('ein neuer Versuch nach unklarem Ausgang schließt ab', () async {
      start();
      auth
        ..deleteAccountFailure = noNetwork
        ..deletesDespiteFailure = true
        ..accountExistsFailures.addAll(<Object?>[null, noNetwork]);
      await delete();
      auth.deleteAccountFailure = null;
      await delete();

      expect(status(), AccountDeletionStatus.deleted);
      expect(auth.deleteAccountCount, 2);
      expectAccountGone();
    });

    test('meldet sich das Konto vorher ab, bleiben auch unbestätigte Funde '
        'nicht liegen', () async {
      start();
      auth
        ..deleteAccountFailure = noNetwork
        ..accountExistsFailures.addAll(<Object?>[null, noNetwork]);
      await delete();
      auth.emit(const AuthSession.signedOut());
      await pumpEventQueue();

      expectAccountGone();
    });
  });

  group('Ein neuer Versuch nach unklarem Ausgang', () {
    for (final (String name, AuthFailure problem) in <(String, AuthFailure)>[
      ('ohne Netz', noNetwork),
      ('mit einer Absage', const AuthRequestRejected(code: '401')),
    ]) {
      test('$name behauptet nicht, das Konto bestehe noch', () async {
        start();
        auth
          ..deleteAccountFailure = noNetwork
          ..deletesDespiteFailure = true
          ..accountExistsFailures.addAll(<Object?>[null, noNetwork, problem]);
        await delete();
        expect(status(), AccountDeletionStatus.unknown);
        container.read(accountDeletionProvider.notifier).acknowledge();

        await delete();

        expect(status(), AccountDeletionStatus.unknown);
        expect(stored(pending), 'user-1');
        expectNothingTouched();
      });
    }
  });

  group('Ein Start mit offenem Löschen', () {
    test('ohne Bestätigung des Servers bleibt es offen', () async {
      final FakeAuthRepository server =
          FakeAuthRepository(
              initial: const AuthSession.signedIn(userId: 'user-1'),
            )
            ..accountIsThere = false
            ..deleteAccountFailure = noNetwork;
      start(marker: 'user-1', server: server);
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.idle);
      expect(stored(pending), 'user-1');
      expectNothingTouched();
    });

    test('das Konto ist weg: räumt auf und sagt es', () async {
      start(marker: 'user-1');
      auth.accountIsThere = false;
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.deleted);
      expectAccountGone();
    });

    test('das Konto ist noch da: vergisst die Merkung und sagt es', () async {
      start(marker: 'user-1');
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.notDeleted);
      expect(stored(pending), isNull);
      expectNothingTouched();
    });

    test('ohne Netz bleibt es offen', () async {
      start(marker: 'user-1');
      auth.accountExistsFailures.add(noNetwork);
      await pumpEventQueue();

      expect(status(), AccountDeletionStatus.idle);
      expect(stored(pending), 'user-1');
      expectNothingTouched();
    });

    test('niemand mehr angemeldet: räumt auf, ohne zu fragen', () async {
      start(session: const AuthSession.signedOut(), marker: 'user-1');
      await pumpEventQueue();

      expectAccountGone();
      expect(auth.accountExistsCount, 0);
      expect(status(), AccountDeletionStatus.idle);
    });

    test('ohne Merkung fragt der Start nichts', () async {
      start();
      await pumpEventQueue();

      expect(auth.accountExistsCount, 0);
      expectNothingTouched();
    });
  });
}

/// Meldet am Gerät ab, aber der Server antwortet nie.
class _SilentSignOut extends FakeAuthRepository {
  _SilentSignOut()
    : super(initial: const AuthSession.signedIn(userId: 'user-1'));

  @override
  Future<void> signOut() async {
    await super.signOut();
    await Completer<void>().future;
  }
}
