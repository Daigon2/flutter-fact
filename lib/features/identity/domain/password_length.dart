import 'dart:convert';

/// Höchstlänge eines Passworts, `MaxPasswordLength` in Supabase Auth.
///
/// Der Server zählt Bytes (`len(password)` in Go, `internal/api/password.go`),
/// seine Meldung sagt „characters“. Ein ä sind zwei, ein Emoji meist vier.
const int maxPasswordBytes = 72;

/// Ob der Server [password] als zu lang ablehnt.
bool isPasswordTooLong(String password) =>
    utf8.encode(password).length > maxPasswordBytes;

/// Das gewählte Passwort ist länger als [maxPasswordBytes].
final class PasswordTooLong implements Exception {
  /// Erzeugt den Fehlschlag.
  const PasswordTooLong();

  @override
  String toString() => 'PasswordTooLong()';
}
