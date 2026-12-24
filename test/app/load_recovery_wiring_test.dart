// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/application/ranking_visibility_provider.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

import '../features/identity/fake_auth_repository.dart';

/// Alles, was die App vom Server lädt, kommt nach einem Funkloch von selbst
/// (P121, E-553), mit den echten Adaptern über einem Netz, das der Test
/// abschaltet.
///
/// Wer einen neuen Provider baut, der lädt, trägt ihn hier ein.
void main() {
  const String user = '11111111-1111-4111-8111-111111111111';
  const DailyKey daily = (account: user, languageCode: 'de');
  const LeaderboardKey board = (
    account: user,
    filter: LeaderboardFilter.globalWeek,
  );

  final Map<String, ProviderListenable<Object?>> loads =
      <String, ProviderListenable<Object?>>{
        'die Geschichten der Karte': factOverlayProvider,
        'das Regal im Reisebuch': libraryShelfProvider,
        'die eigenen archivierten Geschichten': myArchivedFactsProvider,
        'eine einzelne Geschichte': fetchedFactProvider(FactId(7)),
        'die Städte': citiesProvider,
        'die Geschichte des Tages': dailyFeedProvider(daily),
        'schon gelesen, Konto': dailyReadHistoryProvider(daily),
        'der Abgleich der Sammlung': collectionSyncProvider,
        'der Abgleich der Merkliste': savedFactsSyncProvider,
        'der Abgleich der Rätsel': puzzleProgressSyncProvider,
        'die Rätsel einer Geschichte': factPuzzlesProvider((
          factId: 7,
          languageCode: 'de',
        )),
        'Coins und Level': progressProvider(user),
        'die Medaillen': myMedalsProvider(user),
        'die Vitrine': myShowcaseProvider(user),
        'der Kiosk': kioskCatalogProvider(user),
        'das Outfit': kioskEquipmentProvider(user),
        'die Coins je Level': levelRewardsProvider(user),
        'die Rangliste': leaderboardProvider(board),
        'der eigene Platz': ownRankedPlayerProvider(board),
        'der Schalter der Rangliste': rankingVisibilityProvider(user),
        'der Benutzername': ownUsernameProvider(user),
        'blockierte Personen': myBlocksProvider(user),
        'die eigenen Einreichungen': mySubmissionsProvider,
        'die eigenen Geschichten auf der Karte': storiesOnMapProvider,
        'die Bedingungen fürs Einreichen': storyTermsProvider,
      };

  for (final MapEntry<String, ProviderListenable<Object?>> load
      in loads.entries) {
    test('nach vier Minuten Funkloch lädt nach: ${load.key}', () {
      fakeAsync((FakeAsync time) {
        final _Network network = _Network();
        final SupabaseClient client = _client(network, user);
        final ProviderContainer container = _app(client, network, user);
        container
          ..listen(loadRecoveryProvider, (_, _) {})
          ..listen(load.value, (_, _) {}, onError: (_, _) {});
        time.elapse(const Duration(minutes: 4));
        final int whileOffline = network.requests;
        expect(whileOffline, greaterThan(0));

        // Ohne Netz geht nach dem ersten Fehlschlag nichts mehr hinaus.
        time.elapse(const Duration(minutes: 4));
        expect(network.requests, whileOffline);

        network.isOn = true;
        time.elapse(LoadRecovery.longestPauseOffline);
        expect(network.requests, greaterThan(whileOffline));
        container.dispose();
        // In derselben Zeit abbauen: außerhalb liefe sie nicht weiter, und der
        // Test hinge.
        unawaited(client.dispose());
        time.elapse(const Duration(minutes: 1));
      });
    });
  }
}

/// Ein Netz mit Schalter. An antwortet der Server auf alles mit einer leeren
/// Liste; ob ein Adapter die versteht, ist hier gleich, gezählt wird die
/// Anfrage.
class _Network {
  bool isOn = false;
  int requests = 0;

  Future<http.Response> answer(http.Request request) async {
    requests++;
    if (!isOn) {
      throw const SocketException('kein Netz');
    }
    return http.Response(
      '[]',
      200,
      headers: <String, String>{'content-type': 'application/json'},
      request: request,
    );
  }
}

/// Die Sitzung ohne Anmeldung, der Benutzername über dasselbe Netz.
class _Auth extends FakeAuthRepository {
  _Auth(this._network, AuthSession session) : super(initial: session);

  final _Network _network;

  @override
  Future<String?> ownUsername(String userId) async {
    await _network.answer(http.Request('GET', Uri.https('projekt.test')));
    return null;
  }
}

ProviderContainer _app(SupabaseClient client, _Network network, String user) {
  return ProviderContainer(
    overrides: [
      ...productionOverrides(
        preferences: InMemoryKeyValueStore(),
        passwordResetLinks: PasswordResetLinkInbox(),
      ).where(
        (Override override) =>
            override.origin != serverProbeProvider &&
            override.origin != authRepositoryProvider,
      ),
      supabaseClientProvider.overrideWithValue(client),
      serverProbeProvider.overrideWithValue(() async => network.isOn),
      authRepositoryProvider.overrideWithValue(
        _Auth(network, AuthSession.signedIn(userId: user)),
      ),
    ],
  );
}

SupabaseClient _client(_Network network, String user) {
  final SupabaseClient client = SupabaseClient(
    'https://projekt.test',
    'sb_publishable_test',
    authOptions: const AuthClientOptions(
      autoRefreshToken: false,
      authFlowType: AuthFlowType.implicit,
    ),
    httpClient: MockClient(network.answer),
  );
  unawaited(client.auth.setInitialSession(_session(user)));
  return client;
}

String _session(String user) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final int expiresAt = DateTime.utc(2100).millisecondsSinceEpoch ~/ 1000;
  final String token = <String>[
    part(<String, String>{'alg': 'HS256', 'typ': 'JWT'}),
    part(<String, Object>{'sub': user, 'exp': expiresAt}),
    'unterschrift',
  ].join('.');
  return jsonEncode(<String, Object?>{
    'access_token': token,
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': expiresAt,
    'refresh_token': 'r',
    'user': <String, Object?>{
      'id': user,
      'aud': 'authenticated',
      'created_at': '2026-12-01T00:00:00Z',
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
    },
  });
}
