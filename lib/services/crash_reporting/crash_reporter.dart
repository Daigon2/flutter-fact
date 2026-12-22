/// Meldet Abstürze der App an einen Dienst (P88, J77).
///
/// **Das einzige Verzeichnis, in dem `sentry_flutter` vorkommen darf**,
/// Regel 30 in `docs/architecture/dependency-rules.md`. Der Vertrag kennt nur
/// den Start: danach hört der Dienst selbst auf `FlutterError.onError` und
/// `PlatformDispatcher.onError`. Einen Weg, von Hand etwas zu melden, gibt es
/// absichtlich nicht. Jeder solche Aufruf wäre eine Stelle, an der jemand
/// Daten anhängt.
///
/// Kein Riverpod-Provider wie bei den Nachbarn: gebraucht wird der Dienst nur
/// ein einziges Mal, vor dem ersten Provider.
library;

import 'dart:async';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/services/crash_reporting/crash_reporting_setup.dart';

/// Ein Dienst, der unbehandelte Fehler meldet.
abstract interface class CrashReporter {
  /// Beginnt zu berichten, an das Projekt hinter [dsn].
  Future<void> start(String dsn);
}

/// Startet [reporter], wenn [dsn] brauchbar ist, und kehrt **sofort** zurück.
///
/// Der App-Start wartet nicht auf den Dienst und scheitert nie an ihm, weder
/// an einer Ausnahme noch an einem Plattformkanal, der nie antwortet. Der
/// Preis: ein Fehler in den ersten Millisekunden, bevor das SDK seine Haken
/// gesetzt hat, wird nicht gemeldet.
///
/// Eine abgelehnte DSN meldet [sink] mit ihrem Grund, im Debug-Bau also auf
/// der Konsole. Die DSN selbst steht nie in der Meldung.
void startCrashReporting({
  required String dsn,
  required CrashReporter reporter,
  required DiagnosticSink sink,
}) {
  switch (crashReportingSetupFor(dsn)) {
    case CrashReportingOff(reason: CrashReportingOffReason.notConfigured):
      return;
    case CrashReportingOff(:final CrashReportingOffReason reason):
      sink.report(
        DiagnosticEvent('crash_reporting.refused', <String, String>{
          'reason': reason.name,
        }),
      );
    case CrashReportingOn(:final String dsn):
      unawaited(_start(reporter, dsn, sink));
  }
}

/// `async`, damit auch ein sofort geworfener Fehler im `catch` landet.
///
/// Nicht `reportDetached`: das meldet über `FlutterError`, und genau dort
/// hängt der Dienst, der gerade gescheitert ist.
Future<void> _start(
  CrashReporter reporter,
  String dsn,
  DiagnosticSink sink,
) async {
  try {
    await reporter.start(dsn);
  } on Object catch (error, stackTrace) {
    sink.report(
      DiagnosticEvent('crash_reporting.start_failed', <String, String>{
        'error': '${error.runtimeType}',
      }, stackTrace),
    );
  }
}
