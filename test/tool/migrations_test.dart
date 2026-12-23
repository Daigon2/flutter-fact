import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Migrationen müssen durchlaufen, egal wer sie einspielt (E-298).
///
/// Ohne Datenbankpasswort meldet sich die Supabase-CLI mit einer eigenen
/// Anmelderolle an und wechselt erst dann zu `postgres`. `reset role` führt
/// zurück zur Anmelderolle, und der Rest der Datei scheitert an ihren Rechten.
/// `set local role postgres` führt immer dorthin, wo die Datei begann.
///
/// Lokal und in der CI meldet sich `postgres` selbst an, deshalb fällt das nur
/// hier auf.
void main() {
  /// Die letzte Datei, die schon vor der Regel live war.
  const String lastBefore = '20261212084716';

  final RegExp forbidden = RegExp(
    r'\breset\s+role\b|\bset\s+(?:session\s+)?role\b'
    r'|\bsession_user\b|\bsession\s+authorization\b',
    caseSensitive: false,
  );
  final RegExp localRole = RegExp(
    r'\bset\s+local\s+role\s+(\w+)',
    caseSensitive: false,
  );

  String withoutComments(String sql) =>
      sql.replaceAll(RegExp(r'--[^\n]*|/\*.*?\*/', dotAll: true), '');

  /// Was an [sql] nicht stimmt.
  List<String> problemsOf(String sql) {
    final String code = withoutComments(sql);
    final String? last = localRole.allMatches(code).lastOrNull?.group(1);
    return <String>[
      for (final RegExpMatch match in forbidden.allMatches(code))
        match.group(0)!,
      if (last != null && last != 'postgres') 'bleibt am Ende $last',
    ];
  }

  test('keine neue Migration hängt an der Anmelderolle', () {
    final List<File> files = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .where(
          (File file) =>
              file.path.endsWith('.sql') &&
              file.uri.pathSegments.last.compareTo('${lastBefore}_~') > 0,
        )
        .toList();
    expect(files, isNotEmpty);
    expect(<String, List<String>>{
      for (final File file in files)
        if (problemsOf(file.readAsStringSync()) case final List<String> found
            when found.isNotEmpty)
          file.uri.pathSegments.last: found,
    }, isEmpty);
  });

  test('die Prüfung erkennt, was sie erkennen soll', () {
    const String open = 'set local role fact_runtime;\n';
    expect(problemsOf('${open}RESET ROLE;'), <String>[
      'RESET ROLE',
      'bleibt am Ende fact_runtime',
    ]);
    expect(problemsOf(open), <String>['bleibt am Ende fact_runtime']);
    expect(problemsOf('set role postgres;'), <String>['set role']);
    expect(problemsOf('select session_user;'), <String>['session_user']);
    expect(
      problemsOf('$open-- reset role;\nset local role postgres;'),
      isEmpty,
    );
  });
}
