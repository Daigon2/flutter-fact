import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/session_claim.dart';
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
/// Hängt an der Sitzung, siehe [claimForEachSession].
final Provider<void> homeCityClaimProvider = Provider<void>((ref) {
  claimForEachSession(
    ref,
    token: homeCityClaimProvider,
    failedEvent: HomeCityClaimEvents.failed,
    claim: (_) async {
      // Vor dem `await` gelesen: danach kann der Provider entsorgt sein.
      final DiagnosticSink sink = ref.read(diagnosticSinkProvider);
      final HomeCityClaim claim = await ref
          .read(authRepositoryProvider)
          .claimPendingHomeCity();
      if (claim == HomeCityClaim.cityUnavailable) {
        sink.report(DiagnosticEvent(HomeCityClaimEvents.cityUnavailable));
      }
    },
  );
});
