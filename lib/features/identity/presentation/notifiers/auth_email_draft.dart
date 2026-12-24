import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die E-Mail, die jemand bei Anmeldung oder Registrierung getippt hat
/// (P121, E-565).
///
/// Wer ein Konto anlegt, bestätigt die Mail und meldet sich dann an. Bis dahin
/// musste er seine Adresse ein zweites Mal tippen. Beide Seiten lesen und
/// schreiben deshalb hier. Nur im Speicher und nie in einer Route: eine
/// Adresse gehört nicht in einen Pfad. Mit der Anmeldung ist sie weg, sonst
/// stünde sie nach dem Abmelden für den Nächsten am selben Handy da.
final authEmailDraftProvider = NotifierProvider<AuthEmailDraft, String>(
  AuthEmailDraft.new,
);

/// Siehe [authEmailDraftProvider].
class AuthEmailDraft extends Notifier<String> {
  @override
  String build() {
    ref.listen<AuthSession>(authSessionProvider, (_, AuthSession next) {
      if (next.userId != null) {
        state = '';
      }
    });
    return '';
  }

  /// Der Stand des Feldes.
  void typed(String email) {
    if (ref.read(authSessionProvider).userId == null) {
      state = email;
    }
  }
}
