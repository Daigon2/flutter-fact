import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_test_city.dart';

/// P45: die beiden Skripte der Teststadt, soweit man sie ohne Datenbank prüfen
/// kann. Was sie tun, prüft `supabase/teststadt/pruefen.sh`, lokal und seit
/// P75 in der CI an der Wegwerf-Datenbank.
void main() {
  final String seed = File(seedPath).readAsStringSync();
  final String load = File(loadPath).readAsStringSync();
  final String remove = File(removePath).readAsStringSync();

  String lf(String text) => text.replaceAll('\r\n', '\n');

  test('laden.sql ist der Stand aus dem Seed', () {
    expect(
      lf(load),
      renderLoadScript(seed),
      reason: 'dart run tool/build_test_city.dart neu ausführen',
    );
  });

  // P91: die wartenden Migrationen, wie sie eingespielt werden. Der alte
  // Löschweg kommt nicht mit, die Sprachregel steckt in validate_fact und
  // validate_puzzle, der Rätsel-Lohn rechnet mit Hinweisen.
  test('beide Skripte prüfen die Migrationen in ihrem einspielbaren Stand', () {
    for (final String sql in <String>[renderLoadScript(seed), remove]) {
      expect(sql, isNot(contains('delete_my_account')));
      expect(sql, isNot(contains('20261216120000_delete_account')));
      expect(sql, isNot(contains('require_puzzle_languages')));
    }
    expect(
      renderLoadScript(seed),
      contains("to_regprocedure('private.app_languages()')"),
    );
    expect(
      renderLoadScript(seed),
      contains("('20261222090000_puzzle_reward_hints', "),
    );
    // published_by bleibt Pflicht, seit der alte Löschweg nicht mitkommt.
    expect(renderLoadScript(seed), isNot(contains('values (v_fact, 1, null')));
    expect(
      'values (v_fact, 1, v_publisher, '.allMatches(renderLoadScript(seed)),
      hasLength(10),
    );
  });

  group('Das Ladeskript', () {
    test('trägt zehn Fakten und 28 Rätsel, jeden Fakt genau einmal', () {
      final List<String> numbers = RegExp(
        r"'fact_teststadt', '(GOE_\d+)'",
      ).allMatches(load).map((Match m) => m.group(1)!).toList();

      expect(numbers.toSet(), hasLength(10));
      expect(
        'insert into app.puzzles ('.allMatches(load),
        hasLength(28),
        reason: 'das 29. hat kein Englisch und käme nur als Entwurf mit',
      );
      expect(
        "update app.puzzle_versions set state = 'published'".allMatches(load),
        hasLength(28),
      );
    });

    test('legt kein Konto und keine Rolle an und nennt keins', () {
      expect(load, isNot(contains('insert into auth.')));
      // Gelesen wird die Rolle, um den Herausgeber zu finden (P91), nie angelegt.
      expect(load, isNot(contains('insert into private.user_roles')));
      expect(load, isNot(contains('update private.user_roles')));
      expect(load, isNot(contains('00000000-0000-4000-8000-00000000f4c7')));
      expect(load, isNot(contains('@fact.local')));
      expect(load.toLowerCase(), isNot(contains('password')));
    });

    test('schreibt nirgends unter dem Namen der echten Stadt', () {
      expect(load, isNot(contains("where slug = 'goettingen')")));
      expect(load, isNot(contains("'legacy'")));
    });

    test('enthält keine Lösung im Fragetext (E-101)', () {
      expect(load, isNot(contains('ANTWORT')));
      expect(
        () => renderLoadScript(
          seed
              .replaceFirst('→ zählen', '→ ANTWORT_KURZ: 12')
              .replaceFirst(
                'Welche Hausnummer trägt',
                'ANTWORT_KURZ: 16. Welche Hausnummer trägt',
              ),
        ),
        throwsStateError,
      );
    });
  });

  for (final MapEntry<String, String> script in <String, String>{
    'laden.sql': load,
    'entfernen.sql': remove,
  }.entries) {
    group(script.key, () {
      // D12: nie gegen das Live-Projekt, nur über pruefen.sh (P75).
      test('sagt im Kopf, wo es laufen darf', () {
        final String head = script.value.substring(0, 1800);
        expect(head, contains('NIE GEGEN DAS LIVE-PROJEKT (D12'));
        expect(head, contains('supabase/teststadt/pruefen.sh'));
        expect(head, isNot(contains('SQL-Editor')));
        expect(head, contains('D2'));
        expect(head, contains('docs/rebuild/p45-teststadt.md'));
      });

      test('ist eine einzige Anweisung, also ganz oder gar nicht', () {
        // Ohne eigenes begin/commit: im SQL-Editor bliebe nach einem Fehler
        // sonst eine offene Transaktion stehen, und in psql ohne
        // ON_ERROR_STOP liefe der Rest weiter.
        final String sql = lf(script.value);
        expect(
          RegExp(r'^do \$teststadt\$', multiLine: true).allMatches(sql),
          hasLength(1),
        );
        expect(
          RegExp(
            r'^\s*(begin|commit|rollback);',
            multiLine: true,
          ).hasMatch(sql),
          isFalse,
        );
        final String after = sql.split(r'$teststadt$;').last.trim();
        expect(after, startsWith('select '));
        expect(';'.allMatches(after), hasLength(1));
      });
    });
  }

  test('keins der Skripte liegt, wo Supabase oder die CI es ausführt', () {
    final List<String> found = <String>[
      for (final String root in <String>[
        'supabase/migrations',
        'supabase/tests',
      ])
        for (final FileSystemEntity file in Directory(
          root,
        ).listSync(recursive: true))
          if (file is File && file.readAsStringSync().contains('teststadt-'))
            file.path,
    ];
    expect(found, isEmpty);
    expect(
      File('supabase/config.toml').readAsStringSync(),
      isNot(contains('teststadt')),
    );
    // P75 (D12): die CI darf genau zwei Befehle aus dem Ordner aufrufen, die
    // Zielsperre und die Prüfung. Laden und Entfernen laufen dort nur innerhalb
    // der zurückgenommenen Transaktion von pruefen.sql, nie für sich.
    const Set<String> allowed = <String>{
      'bash supabase/teststadt/ziel_test.sh',
      'bash supabase/teststadt/pruefen.sh',
    };
    final List<String> calls = <String>[];
    for (final FileSystemEntity file in Directory(
      '.github/workflows',
    ).listSync()) {
      if (file is File) {
        for (final String line in lf(file.readAsStringSync()).split('\n')) {
          final String code = line.trim();
          if (code.startsWith('#') || !code.contains('teststadt')) {
            continue;
          }
          calls.add(code);
        }
      }
    }
    expect(calls.toSet(), allowed);
    expect(calls, hasLength(allowed.length));
  });
}
