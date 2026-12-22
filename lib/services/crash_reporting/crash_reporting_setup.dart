/// Ob dieser Bau Abstürze meldet, und wohin (P88, J77).
///
/// Die Adresse des Sentry-Projekts (DSN) kommt nur beim Bauen hinein,
/// `--dart-define=SENTRY_DSN=…`, nie ins Repository. Fehlt sie, ist alles aus:
/// das SDK wird nicht einmal gestartet.
///
/// **Nur die EU-Region.** Janek hat Speicherung in der EU entschieden. Die
/// Region steht im Host der DSN, `o<Org>.ingest.de.sentry.io`. Eine DSN der
/// US-Region sieht fast gleich aus und wäre ein Versehen beim Anlegen des
/// Projekts, das sonst niemand bemerkte. Deshalb lehnt die App sie ab, statt
/// in die falsche Region zu senden.
library;

/// Die DSN dieses Baus, leer ohne `--dart-define=SENTRY_DSN=…`.
const String crashReportingDsnFromEnvironment = String.fromEnvironment(
  'SENTRY_DSN',
);

/// Der Host der EU-Region. Davor steht die Organisation, etwa `o123.`.
const String _euIngestHost = 'ingest.de.sentry.io';

/// Ergebnis von [crashReportingSetupFor].
sealed class CrashReportingSetup {
  const CrashReportingSetup();
}

/// Es wird berichtet, an [dsn].
final class CrashReportingOn extends CrashReportingSetup {
  /// Erzeugt die Angabe.
  const CrashReportingOn(this.dsn);

  /// Die geprüfte DSN.
  final String dsn;
}

/// Es wird nicht berichtet, wegen [reason].
final class CrashReportingOff extends CrashReportingSetup {
  /// Erzeugt die Angabe.
  const CrashReportingOff(this.reason);

  /// Warum nicht.
  final CrashReportingOffReason reason;
}

/// Warum ein Bau keine Abstürze meldet.
enum CrashReportingOffReason {
  /// Keine DSN angegeben. Der Normalfall beim Entwickeln.
  notConfigured,

  /// Die Angabe ist keine brauchbare DSN.
  malformed,

  /// Eine DSN, aber nicht die der EU-Region.
  notEuRegion,
}

/// Prüft [rawDsn]. Wirft nie.
///
/// Verlangt genau die Form, die Sentry heute vergibt:
/// `https://<öffentlicher Schlüssel>@o<Org>.ingest.de.sentry.io/<Projekt>`.
/// Die alte Form mit einem zweiten, geheimen Schlüssel (`key:secret@`) wird
/// abgelehnt, ein Geheimnis gehört in keine App.
CrashReportingSetup crashReportingSetupFor(String rawDsn) {
  final String dsn = rawDsn.trim();
  if (dsn.isEmpty) {
    return const CrashReportingOff(CrashReportingOffReason.notConfigured);
  }
  final Uri? uri = Uri.tryParse(dsn);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.hasPort && uri.port != 443 ||
      uri.hasQuery ||
      uri.hasFragment ||
      !RegExp(r'^[0-9a-zA-Z]+$').hasMatch(uri.userInfo) ||
      !RegExp(r'^/\d+$').hasMatch(uri.path)) {
    return const CrashReportingOff(CrashReportingOffReason.malformed);
  }
  if (uri.host != _euIngestHost && !uri.host.endsWith('.$_euIngestHost')) {
    return const CrashReportingOff(CrashReportingOffReason.notEuRegion);
  }
  return CrashReportingOn(dsn);
}
