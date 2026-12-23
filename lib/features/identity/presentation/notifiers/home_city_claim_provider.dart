import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was [homeCityClaimProvider] an die Diagnose meldet.
abstract final class HomeCityClaimEvents {
  /// Der Versuch ist gescheitert, der nächste folgt mit der Verbindung.
  static const String failed = 'identity.home_city.claim_failed';

  /// Die gewählte Stadt ist nicht mehr freigeschaltet.
  static const String cityUnavailable = 'identity.home_city.unavailable';
}

/// Trägt den Heimatort aus der Registrierung nach, sobald jemand angemeldet
/// ist (P12b). Die App-Wurzel hält den Provider wach (`lib/app/app.dart`).
///
/// Hängt an der Sitzung und nicht am Anmeldeknopf wie der Benutzername: nach
/// einer Registrierung mit sofortiger Sitzung folgt keine Anmeldung, die einen
/// gescheiterten Versuch nachholen könnte. Deshalb zählt auch ein Start mit
/// bestehender Sitzung.
///
/// Kein Ausgang berührt die Anmeldung.
final Provider<void> homeCityClaimProvider = Provider<void>((ref) {
  ref.listen<AuthSession>(authSessionProvider, (
    AuthSession? previous,
    AuthSession next,
  ) {
    if (next.userId != previous?.userId) {
      ref.read(loadRecoveryProvider).forget(homeCityClaimProvider);
    }
    if (next.isSignedIn && next.userId != previous?.userId) {
      unawaited(_claim(ref));
    }
  }, fireImmediately: true);
});

Future<void> _claim(Ref ref) async {
  // Vor dem `await` gelesen: danach kann der Provider entsorgt sein.
  final DiagnosticSink sink = ref.read(diagnosticSinkProvider);
  try {
    final HomeCityClaim claim = await ref
        .read(authRepositoryProvider)
        .claimPendingHomeCity();
    if (claim == HomeCityClaim.cityUnavailable) {
      sink.report(DiagnosticEvent(HomeCityClaimEvents.cityUnavailable));
    }
  } on Object catch (error, stackTrace) {
    if (ref.mounted && error is AuthBackendUnavailable) {
      ref
          .read(loadRecoveryProvider)
          .waitFor(homeCityClaimProvider, () => unawaited(_claim(ref)));
    }
    final String? code = error is AuthFailure ? error.code : null;
    sink.report(
      DiagnosticEvent(HomeCityClaimEvents.failed, <String, String>{
        'code': code ?? error.runtimeType.toString(),
      }, stackTrace),
    );
  }
}
