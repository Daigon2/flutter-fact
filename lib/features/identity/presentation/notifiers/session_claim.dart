import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ruft [claim] einmal je angemeldetem Konto, auch beim Start mit bestehender
/// Sitzung. So kommt an, was bei der Registrierung mit E-Mail-Bestätigung noch
/// nicht zu schreiben war, egal auf welchem Weg jemand hineinkommt.
///
/// Kein Ausgang berührt die Anmeldung. Fehlte nur die Verbindung, folgt der
/// nächste Versuch mit ihr ([LoadRecovery], [token]); eine Absage des Servers
/// wird gemeldet und nicht wiederholt.
void claimForEachSession(
  Ref ref, {
  required Object token,
  required String failedEvent,
  required Future<void> Function(String userId) claim,
}) {
  final DiagnosticSink sink = ref.read(diagnosticSinkProvider);
  final LoadRecovery recovery = ref.read(loadRecoveryProvider);

  Future<void> attempt(String userId) async {
    try {
      await claim(userId);
    } on Object catch (error, stackTrace) {
      final bool isStillSignedIn =
          ref.mounted && ref.read(authSessionProvider).userId == userId;
      if (isStillSignedIn && error is AuthBackendUnavailable) {
        recovery.waitFor(token, () => unawaited(attempt(userId)));
      }
      final String? code = error is AuthFailure ? error.code : null;
      sink.report(
        DiagnosticEvent(failedEvent, <String, String>{
          'code': code ?? error.runtimeType.toString(),
        }, stackTrace),
      );
    }
  }

  ref.listen<AuthSession>(authSessionProvider, (
    AuthSession? previous,
    AuthSession next,
  ) {
    if (next.userId == previous?.userId) {
      return;
    }
    recovery.forget(token);
    if (next.userId case final String userId) {
      unawaited(attempt(userId));
    }
  }, fireImmediately: true);
}
