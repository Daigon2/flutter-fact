import 'package:flutter_test/flutter_test.dart';

import 'support/local_stack.dart';

/// Der Riegel vor dem Serververtrag. Läuft im normalen `flutter test` mit, denn
/// er braucht keine Supabase.
void main() {
  test('dieser Rechner ist erlaubt', () {
    for (final String address in <String>[
      'http://127.0.0.1:54321',
      'http://localhost:54321',
      'postgresql://postgres:postgres@127.0.0.1:54322/postgres',
    ]) {
      expect(LocalStack.requireLocal(address), address);
    }
  });

  test('alles andere bricht ab und nennt kein Kennwort', () {
    for (final Object? address in <Object?>[
      'https://projekt.supabase.co',
      'http://127.0.0.1.example.com',
      'http://127.0.0.1@example.com',
      'postgresql://postgres:geheim@db.example.com:5432/postgres',
      '',
      null,
    ]) {
      expect(
        () => LocalStack.requireLocal(address),
        throwsA(
          isA<StateError>().having(
            (StateError e) => e.message,
            'message',
            isNot(contains('geheim')),
          ),
        ),
        reason: '$address',
      );
    }
  });
}
