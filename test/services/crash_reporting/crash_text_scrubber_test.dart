import 'package:fact_app/services/crash_reporting/crash_text_scrubber.dart';
import 'package:flutter_test/flutter_test.dart';

/// P88: was aus einem Text verschwindet, bevor er das Gerät verlässt. Alle
/// Namen, Adressen und Schlüssel sind erfunden.
void main() {
  void expectGone(String input, List<String> secrets) {
    final String out = scrubCrashText(input);
    for (final String secret in secrets) {
      expect(out, isNot(contains(secret)), reason: 'aus: $input\nwurde: $out');
    }
  }

  test('Mail-Adressen', () {
    expect(
      scrubCrashText('Login für erika.muster+x@beispiel.de fehlgeschlagen'),
      'Login für [mail] fehlgeschlagen',
    );
    expectGone('user=jörg@straße.example,', <String>['jörg', 'straße']);
    expectGone('mail erika%40beispiel.de', <String>['erika', 'beispiel']);
  });

  test('Koordinaten, ob als Paar, mit Namen oder allein', () {
    expectGone('Position 48.137154, 11.576124', <String>['48.13', '11.57']);
    expectGone('(48.14, 11.58)', <String>['48.14', '11.58']);
    expectGone('POINT(11.5761 48.1371)', <String>['11.57', '48.13']);
    expectGone('latitude: 48.1, longitude=11.5', <String>['48.1', '11.5']);
    expectGone('{"lat":48.1,"lng":-11}', <String>['48.1', '-11']);
    expectGone('p_latitude=48.137', <String>['48.137']);
    expectGone('Breite 48,137154', <String>['48,137']);
    expectGone("48°08'14.1\"N 11°34'31.2\"E", <String>['08', '34']);
  });

  test('Fassungen, Dauern und kurze Zahlen bleiben lesbar', () {
    for (final String text in <String>[
      'TimeoutException after 0:00:05.000000: Future not completed',
      'A RenderFlex overflowed by 12.5 pixels on the right.',
      'RangeError (index): Invalid value: Not in inclusive range 0..3: 7',
      "type 'Null' is not a subtype of type 'String' in type cast",
      'Flutter 3.44.1, Dart 3.12.1',
      'Bad state: No element',
    ]) {
      expect(scrubCrashText(text), text);
    }
  });

  test('Tokens, Schlüssel und Passwörter', () {
    const String jwt =
        'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0In0.c2lnbmF0dXItZXJmdW5kZW4';
    expectGone('Authorization: Bearer abc.DEF-123', <String>['abc.DEF-123']);
    expectGone('token war $jwt am Ende', <String>['eyJ', 'c2lnbmF0']);
    expectGone('access_token=abc123&x', <String>['abc123']);
    expectGone('{refresh_token: r3fr3sh}', <String>['r3fr3sh']);
    expectGone('password: hunter2', <String>['hunter2']);
    expectGone('apikey sb_publishable_AbC12', <String>['AbC12']);
  });

  test('Abfragen in Adressen, die Adresse selbst bleibt', () {
    expect(
      scrubCrashText(
        'ClientException: Failed, uri=https://x.supabase.co/rest/v1/facts'
        '?select=*&title=ilike.*Rathaus*',
      ),
      'ClientException: Failed, uri=https://x.supabase.co/rest/v1/facts'
      '?[query]',
    );
    expectGone('GET /rest/v1/facts?name=eq.erika', <String>['erika']);
    expectGone('com.factguide.app://passwort-neu#access_token=a1', <String>[
      'a1',
    ]);
    expectGone('https://erika:geheim@host.example/x', <String>[
      'erika',
      'geheim',
    ]);
  });

  test('Kennungen und Netzadressen', () {
    expectGone('Konto 6f9619ff-8b86-d011-b42d-00cf4fc964ff', <String>[
      '6f9619ff',
      '00cf4fc964ff',
    ]);
    expectGone('address = 192.168.178.23, port = 443', <String>['192.168']);
    expectGone('address = 2a02:810d:1:2:3:4:5:6', <String>['810d']);
  });

  test('Benutzernamen in Dateipfaden', () {
    expectGone(r'C:\Users\Erika Muster\app\main.dart', <String>[
      'Erika',
      'Muster',
    ]);
    expectGone('file:///C:/Users/Erika%20Muster/app/main.dart', <String>[
      'Erika',
      'Muster',
    ]);
    expectGone('/home/erika/app/lib/main.dart', <String>['erika']);
    expectGone('/Users/erika/app/lib/main.dart', <String>['erika']);
    expect(
      scrubCrashText('/home/erika/app/lib/main.dart'),
      '[home]/app/lib/main.dart',
    );
  });

  test('alles in doppelten Anführungszeichen, dort steht fremder Text', () {
    expect(
      scrubCrashText('invalid input syntax for type integer: "Rathaus"'),
      'invalid input syntax for type integer: "[text]"',
    );
    expectGone('Suche „Marienplatz“ leer', <String>['Marienplatz']);
    expectGone('offen "Marienplatz', <String>['Marienplatz']);
    expectGone('Key (username)=(erika_m) already exists.', <String>['erika_m']);
  });

  test('eine FormatException verliert ihren Quelltext', () {
    // `toString` hängt die Eingabe in der zweiten Zeile an.
    final String text = const FormatException(
      'Unexpected character',
      'Erika wohnt am Marienplatz',
      3,
    ).toString();
    expect(text, contains('Marienplatz'), reason: 'Voraussetzung');

    expect(
      scrubCrashText(text),
      'FormatException: Unexpected character (at character 4)',
    );
  });

  test('lange Texte werden gekürzt, ohne einen Rest stehen zu lassen', () {
    final String filler = List<String>.filled(900, 'wort').join(' ');
    final String out = scrubCrashText('$filler erika@beispiel.de');
    expect(out.length, lessThanOrEqualTo(maxCrashTextLength + 1));
    expect(out, endsWith('…'));

    // Ein Schnitt mitten in der Adresse darf keine halbe übrig lassen.
    for (int pad = 3970; pad < 4005; pad++) {
      final String mail = '${'a b ' * (pad ~/ 4)} erika@beispiel.de';
      expect(scrubCrashText(mail), isNot(contains('erika')));
    }
  });

  test('ungünstige Texte blockieren die App nicht', () {
    // `%40` am Stück brauchte in der ersten Fassung 38 Sekunden. Die Grenze
    // ist weit über dem Messwert (unter 0,2 s), damit sie nie flackert.
    final Stopwatch watch = Stopwatch()..start();
    for (final String part in <String>['%40', 'a', 'a@', 'token', '1.', ':a']) {
      scrubCrashText(part * (4000 ~/ part.length));
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });

  test('zweimal angewandt ändert sich nichts mehr', () {
    const String text =
        'erika@beispiel.de 48.137154, 11.576124 "x" /home/erika/a '
        'https://h.example/p?q=1 Bearer abc';
    final String once = scrubCrashText(text);
    expect(scrubCrashText(once), once);
  });
}
