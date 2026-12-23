import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo die nachträgliche Namenswahl steht.
enum UsernameChoice {
  /// Es wird getippt.
  open,

  /// Unterwegs.
  saving,

  /// Beim Speichern war er schon vergeben.
  taken,

  /// Der Server lässt ihn nicht zu.
  notAllowed,

  /// Es ging nicht, vielleicht beim nächsten Mal.
  failed,
}

/// Setzt einen Benutzernamen für ein Konto, das noch keinen hat (P129c).
final usernameChoiceProvider =
    NotifierProvider.autoDispose<UsernameChoiceNotifier, UsernameChoice>(
      UsernameChoiceNotifier.new,
    );

/// Siehe [usernameChoiceProvider].
class UsernameChoiceNotifier extends Notifier<UsernameChoice> {
  @override
  UsernameChoice build() => UsernameChoice.open;

  /// Ein neuer Buchstabe: das letzte Nein galt dem alten Namen.
  void onChanged() {
    if (state != UsernameChoice.saving) {
      state = UsernameChoice.open;
    }
  }

  /// Setzt [username] für [userId]. `true`, wenn das Konto danach einen hat.
  Future<bool> save({required String userId, required String username}) async {
    if (state == UsernameChoice.saving) {
      return false;
    }
    if (ref.read(authSessionProvider).userId != userId) {
      state = UsernameChoice.failed;
      return false;
    }
    state = UsernameChoice.saving;
    final AuthRepository repository = ref.read(authRepositoryProvider);
    UsernameChoice result;
    try {
      await repository.setUsername(userId: userId, username: username);
      result = UsernameChoice.open;
    } on AuthRequestRejected catch (rejected) {
      result = switch (rejected.code) {
        '23505' => UsernameChoice.taken,
        usernameNotAllowedCode => UsernameChoice.notAllowed,
        // Der Name wird nur einmal gesetzt. Vielleicht kam ein früherer
        // Versuch an, dessen Antwort fehlte.
        _ =>
          await _hasName(repository, userId)
              ? UsernameChoice.open
              : UsernameChoice.failed,
      };
    } on AuthFailure {
      result = UsernameChoice.failed;
    }
    if (!ref.mounted) {
      return result == UsernameChoice.open;
    }
    state = result;
    if (result != UsernameChoice.open) {
      return false;
    }
    ref.invalidate(ownUsernameProvider(userId));
    return true;
  }

  static Future<bool> _hasName(AuthRepository repository, String userId) async {
    try {
      return await repository.ownUsername(userId) != null;
    } on AuthFailure {
      return false;
    }
  }
}
