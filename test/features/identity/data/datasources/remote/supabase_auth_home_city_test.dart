import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Heimatort aus der Registrierung auf dem Weg zum Server (P12b).
///
/// Darunter läuft der echte Vendor-Client gegen [_Server], der sich wie
/// `20261211133903_private_account_preferences.sql` verhält. Er führt Konten
/// mit Metadaten und Einstellungen und ordnet jede Anfrage über ihr
/// Zugangstoken zu. Damit zeigt ein Test nicht nur, dass etwas gesendet wurde,
/// sondern auch, in wessen Konto es gelandet ist.
void main() {
  const String rome = '11111111-1111-4111-8111-111111111111';
  const String munich = '22222222-2222-4222-8222-222222222222';

  late _Server server;
  late SupabaseAuthRemoteDataSource source;

  setUp(() {
    server = _Server(liveCities: <String>{rome, munich});
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _PkceStorage(),
      ),
      httpClient: MockClient(server.handle),
    );
    addTearDown(client.dispose);
    source = SupabaseAuthRemoteDataSource(client);
  });

  Future<void> signUp(String account, {CityId? homeCity}) =>
      source.signUpWithPassword(
        email: account,
        password: 'geheim',
        name: 'jan',
        homeCity: homeCity,
      );

  Future<void> signIn(String account) =>
      source.signInWithPassword(email: account, password: 'geheim');

  group('Registrieren', () {
    test('ohne Auswahl geht keine Stadt mit, auch kein leerer Wert', () async {
      await signUp('a');

      expect(server.accounts['a']!.metadata, <String, Object?>{'name': 'jan'});
    });

    test('mit Auswahl geht die Kennung mit, nicht der Name', () async {
      await signUp('a', homeCity: const CityId(rome));

      expect(server.accounts['a']!.metadata, <String, Object?>{
        'name': 'jan',
        'hometown_city_id': rome,
      });
    });
  });

  group('claimPendingHomeCity', () {
    test('ohne Anmeldung passiert nichts', () async {
      expect(await source.claimPendingHomeCity(), HomeCityClaim.nothingPending);
      expect(server.calls, isEmpty);
    });

    test('ohne Auswahl geht keine einzige Anfrage raus', () async {
      await signUp('a');
      server.calls.clear();

      expect(await source.claimPendingHomeCity(), HomeCityClaim.nothingPending);
      expect(server.calls, isEmpty);
    });

    test('schreibt die Stadt mit gelesener Version und Operation', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.accounts['a']!.version = 4;

      expect(await source.claimPendingHomeCity(), HomeCityClaim.stored);

      expect(server.accounts['a']!.homeCity, rome);
      final Map<String, Object?> write = server.writes.single;
      expect(write['p_expected_version'], 4);
      expect(
        write['p_operation'],
        matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-')),
      );
    });

    test('die Sprache des Kontos bleibt stehen', () async {
      // Die Funktion schreibt beide Felder. Ohne die gelesene Sprache wäre
      // sie nach dem Aufruf leer.
      await signUp('a', homeCity: const CityId(rome));
      server.accounts['a']!.language = 'en';

      await source.claimPendingHomeCity();

      expect(server.accounts['a']!.language, 'en');
    });

    test('danach ist der Wunsch verbraucht', () async {
      await signUp('a', homeCity: const CityId(rome));
      await source.claimPendingHomeCity();
      server.calls.clear();

      expect(
        server.accounts['a']!.metadata,
        isNot(contains('hometown_city_id')),
      );
      expect(await source.claimPendingHomeCity(), HomeCityClaim.nothingPending);
      expect(server.calls, isEmpty);
    });

    test('ein schon gesetzter Heimatort wird nicht überschrieben', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.accounts['a']!.homeCity = munich;

      expect(await source.claimPendingHomeCity(), HomeCityClaim.alreadySet);

      expect(server.accounts['a']!.homeCity, munich);
      expect(server.writes, isEmpty);
      expect(
        server.accounts['a']!.metadata,
        isNot(contains('hometown_city_id')),
      );
    });

    test('ohne Netz bleibt der Wunsch, der nächste Versuch schreibt', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.offline = true;

      await expectLater(
        source.claimPendingHomeCity(),
        throwsA(isA<AuthBackendUnavailable>()),
      );
      // Die Anmeldung steht weiter, nur der Heimatort fehlt noch.
      expect(source.currentSession().userId, 'a');
      expect(server.accounts['a']!.homeCity, isNull);

      server.offline = false;
      expect(await source.claimPendingHomeCity(), HomeCityClaim.stored);
      expect(server.accounts['a']!.homeCity, rome);
    });

    test('bricht nur die Antwort ab, schreibt der nächste Versuch nicht '
        'doppelt', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.loseNextWriteAnswer = true;

      await expectLater(
        source.claimPendingHomeCity(),
        throwsA(isA<AuthFailure>()),
      );
      expect(server.accounts['a']!.homeCity, rome);

      expect(await source.claimPendingHomeCity(), HomeCityClaim.alreadySet);
      expect(server.writes, hasLength(1));
      expect(server.accounts['a']!.version, 2);
    });

    test('ein Versionskonflikt bleibt offen und klappt danach', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.beforeWrite = () => server.accounts['a']!.version++;

      await expectLater(
        source.claimPendingHomeCity(),
        throwsA(
          isA<AuthRequestRejected>().having((f) => f.code, 'code', '40001'),
        ),
      );
      expect(server.accounts['a']!.metadata, contains('hometown_city_id'));

      server.beforeWrite = null;
      expect(await source.claimPendingHomeCity(), HomeCityClaim.stored);
    });

    test('eine Stadt, die nicht mehr live ist, wird aufgegeben', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.liveCities.remove(rome);

      expect(
        await source.claimPendingHomeCity(),
        HomeCityClaim.cityUnavailable,
      );

      expect(server.accounts['a']!.homeCity, isNull);
      expect(source.currentSession().userId, 'a');
      // Verbraucht: sonst käme dieselbe Ablehnung bei jedem Start.
      server.calls.clear();
      expect(await source.claimPendingHomeCity(), HomeCityClaim.nothingPending);
      expect(server.calls, isEmpty);
    });

    test('ein anderer 22023 gibt den Wunsch nicht auf', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.accounts['a']!.language = 'fr';

      await expectLater(
        source.claimPendingHomeCity(),
        throwsA(
          isA<AuthRequestRejected>().having((f) => f.code, 'code', '22023'),
        ),
      );
      expect(server.accounts['a']!.metadata, contains('hometown_city_id'));
    });

    test('die Meldung für „Stadt nicht wählbar“ steht so in der Migration', () {
      // Der Server unterscheidet die drei Fälle von 22023 nur im Text. Ändert
      // Dairen ihn, muss dieser Test rot werden.
      final String sql = Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .firstWhere(
            (File file) =>
                file.path.endsWith('_private_account_preferences.sql'),
          )
          .readAsStringSync();

      expect(
        sql,
        contains(
          "errcode='22023',"
          "message='${SupabaseAuthRemoteDataSource.cityNotSelectableMessage}'",
        ),
      );
    });
  });

  group('Kontowechsel am selben Gerät', () {
    test('der offene Wunsch von A landet nicht bei B', () async {
      await signUp('a', homeCity: const CityId(rome));
      server.offline = true;
      await expectLater(
        source.claimPendingHomeCity(),
        throwsA(isA<AuthFailure>()),
      );
      server.offline = false;
      await source.signOut();

      await signUp('b');
      expect(await source.claimPendingHomeCity(), HomeCityClaim.nothingPending);
      expect(server.accounts['b']!.homeCity, isNull);

      // Und A bekommt ihn bei der nächsten Anmeldung.
      await source.signOut();
      await signIn('a');
      expect(await source.claimPendingHomeCity(), HomeCityClaim.stored);
      expect(server.accounts['a']!.homeCity, rome);
      expect(server.accounts['b']!.homeCity, isNull);
    });

    test(
      'wechselt das Konto mitten im Vorgang, wird nichts geschrieben',
      () async {
        await signUp('b', homeCity: const CityId(munich));
        await source.signOut();
        await signUp('a', homeCity: const CityId(rome));

        final Completer<void> gate = Completer<void>();
        server.readGate = gate;
        final Future<HomeCityClaim> claim = source.claimPendingHomeCity();
        await pumpEventQueue();
        await source.signOut();
        await signIn('b');
        gate.complete();

        expect(await claim, HomeCityClaim.nothingPending);
        expect(server.writes, isEmpty);
        expect(server.accounts['b']!.homeCity, isNull);
        // Beide Wünsche stehen noch, jeder bei seinem Konto.
        expect(server.accounts['a']!.metadata['hometown_city_id'], rome);
        expect(server.accounts['b']!.metadata['hometown_city_id'], munich);
      },
    );

    test('wechselt es nach dem Schreiben, bleibt der Wunsch von B', () async {
      await signUp('b', homeCity: const CityId(munich));
      await source.signOut();
      await signUp('a', homeCity: const CityId(rome));

      final Completer<void> gate = Completer<void>();
      server.writeGate = gate;
      final Future<HomeCityClaim> claim = source.claimPendingHomeCity();
      await pumpEventQueue();
      await source.signOut();
      await signIn('b');
      gate.complete();

      expect(await claim, HomeCityClaim.stored);
      expect(server.accounts['a']!.homeCity, rome);
      expect(server.accounts['b']!.metadata['hometown_city_id'], munich);
      expect(source.currentSession().userId, 'b');
    });
  });
}

class _Account {
  _Account(this.metadata);

  final Map<String, Object?> metadata;
  String? homeCity;
  String? language;
  int version = 1;
}

/// GoTrue und die beiden Funktionen, so weit dieser Vorgang sie braucht. Die
/// Kennung eines Kontos ist zugleich seine E-Mail und sein Token.
class _Server {
  _Server({required this.liveCities});

  final Set<String> liveCities;
  final Map<String, _Account> accounts = <String, _Account>{};

  /// Jeder Pfad, der angekommen ist.
  final List<String> calls = <String>[];

  /// Die Argumente jedes angekommenen Schreibversuchs.
  final List<Map<String, Object?>> writes = <Map<String, Object?>>[];

  bool offline = false;
  bool loseNextWriteAnswer = false;
  void Function()? beforeWrite;
  Completer<void>? readGate;
  Completer<void>? writeGate;

  Future<http.Response> handle(http.Request request) async {
    if (offline) {
      throw const SocketException('kein Netz');
    }
    final String path = request.url.path;
    calls.add(path);
    final Map<String, Object?> body = request.body.isEmpty
        ? <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;
    final String caller = (request.headers['Authorization'] ?? '').replaceFirst(
      'Bearer ',
      '',
    );

    if (path.endsWith('/signup')) {
      final String id = body['email']! as String;
      accounts[id] = _Account(
        Map<String, Object?>.of(body['data']! as Map<String, Object?>),
      );
      return _reply(request, _session(id));
    }
    if (path.endsWith('/token')) {
      return _reply(request, _session(body['email']! as String));
    }
    if (path.endsWith('/logout')) {
      return _reply(request, null, status: 204);
    }
    final _Account account = accounts[caller]!;
    if (path.endsWith('/user')) {
      // GoTrue führt zusammen und entfernt Schlüssel mit `null`.
      (body['data']! as Map<String, Object?>).forEach((String key, Object? v) {
        v == null ? account.metadata.remove(key) : account.metadata[key] = v;
      });
      return _reply(request, _user(caller));
    }
    if (path.endsWith('/rpc/get_account_preferences')) {
      await readGate?.future;
      return _reply(request, <String, Object?>{
        'content_language': account.language,
        'hometown_city_id': account.homeCity,
        'version': account.version,
      });
    }
    if (path.endsWith('/rpc/set_account_preferences')) {
      writes.add(body);
      beforeWrite?.call();
      final http.Response answer = _write(request, account, body);
      await writeGate?.future;
      if (loseNextWriteAnswer) {
        loseNextWriteAnswer = false;
        throw const SocketException('Verbindung verloren');
      }
      return answer;
    }
    throw StateError('unerwartete Anfrage ${request.method} $path');
  }

  /// Prüft in derselben Reihenfolge wie die Migration.
  http.Response _write(
    http.Request request,
    _Account account,
    Map<String, Object?> body,
  ) {
    http.Response reject(String code, String message) =>
        _reply(request, <String, Object?>{
          'code': code,
          'message': message,
          'details': null,
          'hint': null,
        }, status: 400);

    final Object? language = body['p_content_language'];
    if (language != null && language != 'de' && language != 'en') {
      return reject('22023', 'supported language or NULL required');
    }
    if (body['p_expected_version'] != account.version) {
      return reject('40001', 'preferences version conflict');
    }
    if (!liveCities.contains(body['p_hometown_city_id'])) {
      return reject('22023', 'selectable city or NULL required');
    }
    account
      ..language = language as String?
      ..homeCity = body['p_hometown_city_id'] as String?
      ..version += 1;
    return _reply(request, <String, Object?>{
      'api_version': 1,
      'entity_version': account.version,
      'data': <String, Object?>{'updated': true},
    });
  }

  Map<String, Object?> _session(String id) => <String, Object?>{
    'access_token': id,
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'refresh-$id',
    'user': _user(id),
  };

  Map<String, Object?> _user(String id) => <String, Object?>{
    'id': id,
    'aud': 'authenticated',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, Object?>{},
    'user_metadata': accounts[id]!.metadata,
  };

  http.Response _reply(
    http.Request request,
    Object? body, {
    int status = 200,
  }) => http.Response(
    body == null ? '' : jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json'},
    request: request,
  );
}

/// Siehe `supabase_auth_remote_data_source_test.dart`: ohne Ablage bricht
/// `signUp` im PKCE-Ablauf ab.
class _PkceStorage implements GotrueAsyncStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}
