/// Der Zugang zur lokalen Supabase, und nur zu ihr (P113).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Die laufende lokale Supabase.
///
/// Adresse und Schlüssel kommen bei jedem Lauf frisch von `supabase status`.
/// Im Repository steht keiner davon, auch nicht der lokale.
class LocalStack {
  LocalStack._({
    required this.url,
    required this.publishableKey,
    required this.mailUrl,
  });

  /// Fragt die CLI nach dem laufenden Stack.
  static Future<LocalStack> open() async {
    final Map<String, Object?> status =
        _jsonIn(await _cli(<String>['status', '--output', 'json']))!
            as Map<String, Object?>;
    // Beide Wege müssen hier enden: die API und die Datenbank für [sql].
    requireLocal(status['DB_URL']);
    return LocalStack._(
      url: requireLocal(status['API_URL']),
      publishableKey: status['PUBLISHABLE_KEY']! as String,
      mailUrl: requireLocal(status['MAILPIT_URL']),
    );
  }

  /// Dieselbe Fassung wie in `.github/workflows/gates.yml`.
  static const String cli = 'supabase@2.116.0';

  /// Die einzigen Rechner, gegen die der Vertrag läuft.
  static const Set<String> localHosts = <String>{'127.0.0.1', 'localhost'};

  /// [address], oder ein Abbruch, wenn sie nicht auf diesen Rechner zeigt.
  static String requireLocal(Object? address) {
    final Uri? uri = address is String ? Uri.tryParse(address) : null;
    if (uri == null || !localHosts.contains(uri.host)) {
      // Nur der Rechnername: in der Datenbankadresse steht ein Kennwort.
      throw StateError(
        'Abbruch: "${uri?.host}" ist nicht dieser Rechner. Der Serververtrag '
        'legt Konten und Inhalte an und läuft nur lokal.',
      );
    }
    return address! as String;
  }

  /// Die Adresse der API.
  final String url;

  /// Der öffentliche Schlüssel der lokalen Supabase.
  final String publishableKey;

  /// Der lokale Briefkasten, in dem jede Mail der Anmeldung landet.
  final String mailUrl;

  /// Führt eine Anweisung mit vollen Rechten in der lokalen Datenbank aus.
  ///
  /// Nur für das, was in der App niemand kann: Rollen vergeben und Lösungen
  /// nachschlagen.
  Future<List<Map<String, Object?>>> sql(String statement) async {
    final Object? answer = _jsonIn(await _query(statement));
    // Ruft ein Agent die CLI auf, steckt sie die Zeilen in eine Hülle.
    final Object? rows = answer is Map<String, Object?>
        ? answer['rows']
        : answer;
    return (rows! as List<Object?>).cast<Map<String, Object?>>();
  }

  /// Wie [sql], für eine Anweisung ohne Zeilen, etwa einen `do`-Block.
  Future<void> run(String statement) => _query(statement);

  Future<String> _query(String statement) async {
    final Directory folder = await Directory.systemTemp.createTemp('fact_sql');
    try {
      final File file = File('${folder.path}/anweisung.sql');
      await file.writeAsString(statement);
      return await _cli(<String>[
        'db',
        'query',
        '--local',
        '--file',
        file.path,
        '--output',
        'json',
      ]);
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// Tippt auf den Link in der letzten Mail an [email] und liefert die Adresse,
  /// zu der die Anmeldung weiterleitet.
  Future<Uri> followMailTo(String email) async {
    final HttpClient http = HttpClient();
    try {
      Future<Map<String, Object?>> get(String path) async {
        final HttpClientResponse answer = await (await http.getUrl(
          Uri.parse('$mailUrl$path'),
        )).close();
        return jsonDecode(await utf8.decodeStream(answer))
            as Map<String, Object?>;
      }

      final Map<String, Object?> found = await get(
        '/api/v1/search?query=${Uri.encodeQueryComponent('to:$email')}',
      );
      final Map<String, Object?> newest =
          (found['messages']! as List<Object?>).first! as Map<String, Object?>;
      final Map<String, Object?> mail = await get(
        '/api/v1/message/${newest['ID']}',
      );
      final String link = RegExp(
        r'https?://[^\s)"]+/verify\?[^\s)"]+',
      ).firstMatch(mail['Text']! as String)!.group(0)!;
      final HttpClientRequest tap =
          await http.getUrl(
              Uri.parse(requireLocal(link.replaceAll('&amp;', '&'))),
            )
            ..followRedirects = false;
      final HttpClientResponse answer = await tap.close();
      await answer.drain<void>();
      return Uri.parse(answer.headers.value('location')!);
    } finally {
      http.close();
    }
  }

  static Future<String> _cli(List<String> arguments) async {
    final ProcessResult result = await Process.run(
      'npx',
      <String>['--yes', cli, ...arguments],
      runInShell: true,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    if (result.exitCode != 0) {
      fail(
        'supabase ${arguments.take(2).join(' ')} endete mit '
        '${result.exitCode}. Läuft die lokale Supabase?\n${result.stderr}',
      );
    }
    return result.stdout as String;
  }

  static Object? _jsonIn(String output) =>
      jsonDecode(output.substring(output.indexOf(RegExp(r'[\[{]'))));
}
