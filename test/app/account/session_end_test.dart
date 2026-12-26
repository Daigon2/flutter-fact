import 'dart:io';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, SupabaseClient;

import '../../features/creator/fake_photos.dart';
import '../../features/identity/fake_auth_repository.dart';
import '../../support/active_hunt_fixtures.dart';

/// P121, E-690: endet die Sitzung von außen (Passwort auf einem anderen Gerät
/// geändert, Schlüssel widerrufen), bleibt unter dem Schlüssel des Kontos
/// liegen, was es nur auf diesem Handy gibt. Mit den Overrides des Betriebs.
void main() {
  const String a = 'konto-a';
  const String b = 'konto-b';

  late InMemoryKeyValueStore device;
  late FakeAuthRepository auth;

  ProviderContainer start(AuthSession session) {
    auth = FakeAuthRepository(initial: session);
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((_) => throw const SocketException('kein Netz')),
    );
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ...productionOverrides(
          preferences: device,
          passwordResetLinks: PasswordResetLinkInbox(),
        ).where(
          (Override override) =>
              override.origin != authRepositoryProvider &&
              override.origin != photoFilesProvider &&
              override.origin != readClockProvider,
        ),
        photoFilesProvider.overrideWithValue(FakePhotoFiles()),
        supabaseClientProvider.overrideWithValue(client),
        authRepositoryProvider.overrideWithValue(auth),
        readClockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 12)),
        // P157: hier geht es um „Spielen“.
        newFeaturesProvider.overrideWithValue(const <NewFeature>{
          NewFeature.play,
        }),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
    addTearDown(client.dispose);
    container.listen<void>(accountDataWipeGuardProvider, (_, _) {});
    return container;
  }

  setUp(() => device = InMemoryKeyValueStore());

  /// Was es nur auf dem Handy gibt: Entwurf, Reiseliste, Lese-Serie und Jagd.
  Future<void> leaveTraces(ProviderContainer container) async {
    await container
        .read(creatorDraftProvider.notifier)
        .edit((StoryDraft draft) => draft.copyWith(title: 'Mein Löwe'));
    await container.read(tripWishlistProvider.notifier).toggle('wien');
    await container.read(readDaysProvider.notifier).markRead();
    await KeyValueActiveHuntStore(device, account: a).writeActiveHunt(
      ActiveHunt.tryFrom(
        stationOrdinal: 3,
        stationCount: 7,
        stationTitle: 'Station 3',
        stationLatitude: 48.1467,
        stationLongitude: 11.5661,
        stations: pendingHuntStations(7),
        startedAt: activeHuntStartedAt,
        difficulty: null,
        duration: HuntDuration.sixty,
      )!,
    );
    await pumpEventQueue();
  }

  void expectNothingOfA(ProviderContainer container, String who) {
    expect(container.read(creatorDraftProvider).title, isEmpty, reason: who);
    expect(container.read(tripWishlistProvider), isEmpty, reason: who);
    expect(container.read(readingStreakProvider), 0, reason: who);
    expect(container.read(activeHuntProvider), isNull, reason: who);
  }

  test('Entwurf, Jagd, Lese-Serie und Reiseliste überstehen das Ende der '
      'Sitzung von außen, und niemand anders sieht sie', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    await leaveTraces(container);

    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expectNothingOfA(container, 'Gast');

    auth.emit(const AuthSession.signedIn(userId: b));
    await pumpEventQueue();
    expectNothingOfA(container, 'anderes Konto');
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();

    auth.emit(const AuthSession.signedIn(userId: a));
    await pumpEventQueue();
    expect(container.read(creatorDraftProvider).title, 'Mein Löwe');
    expect(container.read(tripWishlistProvider), <String>['wien']);
    expect(container.read(readingStreakProvider), 1);
    expect(container.read(activeHuntProvider)?.stationTitle, 'Station 3');
  });

  test('auch der direkte Wechsel auf ein anderes Konto löscht nichts, was es '
      'nur hier gibt', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    await leaveTraces(container);

    auth.emit(const AuthSession.signedIn(userId: b));
    await pumpEventQueue();
    expectNothingOfA(container, 'anderes Konto');

    auth.emit(const AuthSession.signedIn(userId: a));
    await pumpEventQueue();
    expect(container.read(creatorDraftProvider).title, 'Mein Löwe');
  });

  test('wer selbst abmeldet, lässt weiter nichts zurück', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    await leaveTraces(container);

    await container.read(signOutProvider.notifier).signOut();
    await pumpEventQueue();
    expect(container.read(endedSessionProvider), isNull);
    expectNothingOfA(container, 'Gast');

    auth.emit(const AuthSession.signedIn(userId: a));
    await pumpEventQueue();
    expectNothingOfA(container, 'dasselbe Konto');
    for (final String key in accountScopedKeys(a)) {
      expect(device.readString(key), isNull, reason: key);
    }
  });

  test('was der Server auch hat, geht vom Handy', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    for (final String key in accountScopedKeys(a)) {
      await device.writeString(key, '[]');
    }

    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expect(container.read(endedSessionProvider), a);
    for (final String key in serverCopyKeys(a)) {
      expect(device.readString(key), isNull, reason: key);
    }
    for (final String key in deviceOnlyKeys(a)) {
      expect(device.readString(key), isNotNull, reason: key);
    }
  });

  test('ein Fehler ohne Netz beendet keine Sitzung', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    await leaveTraces(container);

    auth.emitError(const SocketException('kein Netz'));
    await pumpEventQueue();

    expect(container.read(endedSessionProvider), isNull);
    expect(container.read(authSessionProvider).userId, a);
    expect(container.read(creatorDraftProvider).title, 'Mein Löwe');
  });

  test('endete die Sitzung schon, bevor jemand zuhörte, weiß die App es beim '
      'Start trotzdem', () async {
    start(const AuthSession.signedIn(userId: a));
    await device.writeString(serverCopyKeys(a).last, '3');
    await pumpEventQueue();

    expect(start(const AuthSession.signedOut()).read(endedSessionProvider), a);
    await pumpEventQueue();
    expect(device.readString(serverCopyKeys(a).last), isNull);
    // Gelesen: danach nie wieder.
    final ProviderContainer again = start(const AuthSession.signedOut());
    again.read(endedSessionProvider.notifier).dismiss();
    await pumpEventQueue();
    expect(
      start(const AuthSession.signedOut()).read(endedSessionProvider),
      isNull,
    );
  });

  test('wird das Konto gerade gelöscht, bleibt nichts und es kommt kein '
      'Hinweis', () async {
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    await leaveTraces(container);
    await container.read(accountDeletionMarkerProvider).write(a);

    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();

    expect(container.read(endedSessionProvider), isNull);
    for (final String key in accountScopedKeys(a)) {
      expect(device.readString(key), isNull, reason: key);
    }
  });

  test('die Lese-Serie eines Gastes geht beim Anmelden mit', () async {
    await device.writeString('fact_read_days', '2026-12-23,2026-12-24');
    final ProviderContainer container = start(
      const AuthSession.signedIn(userId: a),
    );
    expect(container.read(readingStreakProvider), 2);
    await pumpEventQueue();

    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expect(container.read(readingStreakProvider), 0);
  });
}
