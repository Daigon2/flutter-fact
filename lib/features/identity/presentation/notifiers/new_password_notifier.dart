import 'package:fact_app/features/identity/domain/password_length.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das neue Passwort nach dem Link aus der Rücksetz-Mail,
/// `screen-auth.jsx:912-933` (`NewPasswordScreen.handleSave`), P40.
///
/// Gleiche Bauform wie `LoginNotifier`: `AsyncValue<void>`, Eingabefehler im
/// Fehlerkanal, Navigation in der Seite, verworfen beim Verlassen.
final newPasswordProvider = AsyncNotifierProvider<NewPasswordNotifier, void>(
  NewPasswordNotifier.new,
  isAutoDispose: true,
);

/// Das neue Passwort ist kürzer als [minLength] Zeichen.
///
/// Hier prüft der Client die Länge, anders als bei der Registrierung: die
/// PWA tut es an dieser Stelle (`MIN_LEN = 6`, `screen-auth.jsx:919`), und der
/// Nutzer bekommt so vor dem Senden einen Satz mit der Zahl statt einer
/// Ablehnung des Servers.
final class NewPasswordTooShort implements Exception {
  /// Erzeugt den Fehlschlag.
  const NewPasswordTooShort({this.minLength = NewPasswordNotifier.minLength});

  /// Die verlangte Mindestlänge, für den Platzhalter `{n}`.
  final int minLength;

  @override
  String toString() => 'NewPasswordTooShort($minLength)';
}

/// Die beiden Eingaben stimmen nicht überein, `screen-auth.jsx:924`.
final class NewPasswordMismatch implements Exception {
  /// Erzeugt den Fehlschlag.
  const NewPasswordMismatch();

  @override
  String toString() => 'NewPasswordMismatch()';
}

/// Besitzer des Vorgangs „neues Passwort speichern“.
class NewPasswordNotifier extends AsyncNotifier<void> {
  /// Mindestlänge wie in der PWA (`MIN_LEN`, `screen-auth.jsx:919`).
  static const int minLength = 6;

  @override
  void build() {}

  /// Prüft beide Eingaben, speichert und liefert, ob es geklappt hat.
  ///
  /// Prüfreihenfolge wie die Quelle: erst die Länge, dann die Gleichheit.
  /// Gezählt wird wie auf dem Server: unten Codepunkte, oben Bytes (P121).
  /// Leerzeichen zählen mit und werden nicht abgeschnitten.
  Future<bool> save({required String password, required String repeat}) async {
    if (state.isLoading) {
      return false;
    }
    if (password.runes.length < minLength) {
      state = AsyncError<void>(const NewPasswordTooShort(), StackTrace.current);
      return false;
    }
    if (isPasswordTooLong(password)) {
      state = AsyncError<void>(const PasswordTooLong(), StackTrace.current);
      return false;
    }
    if (password != repeat) {
      state = AsyncError<void>(const NewPasswordMismatch(), StackTrace.current);
      return false;
    }
    state = const AsyncLoading<void>();
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.updatePassword(password);
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError<void>(error, stackTrace);
      }
      return false;
    }
    if (!ref.mounted) {
      return false;
    }
    state = const AsyncData<void>(null);
    return true;
  }
}
